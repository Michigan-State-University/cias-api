# frozen_string_literal: true

require 'rails_helper'
require 'webmock'

RSpec.describe 'GET /v1/show_website_metadata through the real MetaInspector', type: :request do
  include WebMock::API

  let_it_be(:user) { create(:user, :confirmed, :participant) }

  let(:url) { 'http://preview.example.com/' }
  let(:headers) { user.create_new_auth_token }

  def fetch_metadata
    get v1_show_website_metadata_path, params: { url: url }, headers: headers
  end

  def html_page(body)
    "<html><head><title>Preview</title><meta name=\"description\" content=\"About\"></head><body>#{body}</body></html>"
  end

  def webmock_active?
    adapter = WebMock::HttpLibAdapters::NetHttpAdapter
    adapter.const_defined?(:OriginalNetHTTP) && Net::HTTP != adapter::OriginalNetHTTP
  end

  around do |example|
    net_connect_allowed = WebMock.net_connect_allowed?
    webmock_active = webmock_active?
    WebMock.enable!
    WebMock.disable_net_connect!
    example.run
  ensure
    WebMock.reset!
    net_connect_allowed ? WebMock.allow_net_connect! : WebMock.disable_net_connect!
    WebMock.disable! unless webmock_active
  end

  def stub_page(body, status: 200, content_type: 'text/html')
    stub_request(:get, url).to_return(status: status, body: body, headers: { 'Content-Type' => content_type })
  end

  context 'when the page responds' do
    before do
      stub_page(html_page('<img src="/small.png" width="10" height="10"><img src="/big.png" width="20" height="20">'))
      fetch_metadata
    end

    it 'returns the parsed metadata' do
      expect(response).to have_http_status(:ok)
      expect(json_response).to include(
        'url' => url,
        'title' => 'Preview',
        'description' => 'About',
        'image' => "#{url}big.png",
        'images' => ["#{url}small.png", "#{url}big.png"]
      )
    end
  end

  context 'when an image has no dimensions in the markup' do
    let(:png) { Rails.root.join('spec/fixtures/images/logo.png').binread }

    before do
      stub_page(html_page('<img src="/pic.png">'))
      stub_request(:get, "#{url}pic.png").to_return(status: 200, body: png, headers: { 'Content-Type' => 'image/png' })
      fetch_metadata
    end

    it 'downloads the image to size it and still returns the preview' do
      expect(response).to have_http_status(:ok)
      expect(json_response).to include('image' => "#{url}pic.png", 'images' => ["#{url}pic.png"])
      assert_requested(:get, "#{url}pic.png")
    end
  end

  context 'when a page has many images without dimensions' do
    before do
      stub_page(html_page((1..7).map { |n| "<img src=\"/#{n}.png\">" }.join))
      stub_request(:get, /\.png\z/).to_return(status: 404)
      fetch_metadata
    end

    it 'sizes only the first five and still lists them all' do
      expect(json_response['images'].size).to eq(7)
      assert_requested(:get, /\.png\z/, times: 5)
    end
  end

  context 'when an image redirects to a non-HTTP scheme' do
    before do
      stub_page(html_page('<img src="/a.png">'))
      stub_request(:get, "#{url}a.png").to_return(status: 302, headers: { 'Location' => 'ftp://example.com/a.png' })
      fetch_metadata
    end

    it 'keeps the preview and reports no best image' do
      expect(response).to have_http_status(:ok)
      expect(json_response).to include('title' => 'Preview', 'image' => nil, 'images' => ["#{url}a.png"])
    end
  end

  context 'when the only image is a data URI' do
    let(:data_uri) { 'data:image/gif;base64,R0lGODlhAQABAAAAACw=' }

    before do
      stub_page(html_page("<img src=\"#{data_uri}\" width=\"10\" height=\"10\">"))
      fetch_metadata
    end

    it 'returns the inline image unchanged' do
      expect(response).to have_http_status(:ok)
      expect(json_response).to include('image' => data_uri, 'images' => [data_uri])
    end
  end

  context 'when the page redirects' do
    let(:final_url) { 'http://preview.example.com/final' }

    before do
      stub_request(:get, url).to_return(status: 302, headers: { 'Location' => final_url })
      stub_request(:get, final_url).to_return(status: 200, body: html_page(''), headers: { 'Content-Type' => 'text/html' })
      fetch_metadata
    end

    it 'reports the final url' do
      expect(response).to have_http_status(:ok)
      expect(json_response['url']).to eq(final_url)
    end
  end

  context 'when the response is not HTML' do
    before do
      stub_page('{"a":1}', content_type: 'application/json')
      fetch_metadata
    end

    it 'returns 422' do
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context 'when the remote page is missing' do
    before do
      stub_page('', status: 404)
      fetch_metadata
    end

    it 'returns the empty preview instead of an error' do
      expect(response).to have_http_status(:ok)
      expect(json_response).to include('title' => nil, 'image' => nil)
    end
  end

  {
    'the connection times out' => Net::OpenTimeout,
    'the response times out' => Net::ReadTimeout,
    'the connection is refused' => Errno::ECONNREFUSED
  }.each do |description, error|
    context "when #{description}" do
      before do
        stub_request(:get, url).to_raise(error)
        fetch_metadata
      end

      it 'returns 422 after a single attempt' do
        expect(response).to have_http_status(:unprocessable_content)
        assert_requested(:get, url, times: 1)
      end
    end
  end

  context 'when the fetch fails' do
    let(:url) { 'http://preview.example.com/secret/path?token=abc' }

    before { stub_page('{"a":1}', content_type: 'application/json') }

    it 'logs the failure without the path or the query' do
      allow(Rails.logger).to receive(:warn)

      fetch_metadata

      expect(Rails.logger).to have_received(:warn) do |message|
        expect(message).to include('MetaInspector::NonHtmlError', 'preview.example.com')
        expect(message).not_to include('secret/path', 'token', 'abc')
      end
    end
  end

  describe 'inspector options' do
    it 'builds the inspector with the configured timeouts' do
      stub_page(html_page(''))

      expect(MetaInspector).to receive(:new).with(
        url,
        connection_timeout: 3,
        read_timeout: 10,
        retries: 0,
        inline_image_data: true,
        max_html_bytes: 10_000_000,
        max_image_downloads: 5
      ).and_call_original

      fetch_metadata
    end
  end
end
