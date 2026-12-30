# frozen_string_literal: true

require 'metainspector'

class V1::ExternalLinksController < V1Controller
  INSPECTOR_OPTIONS = {
    connection_timeout: 3,
    read_timeout: 10,
    retries: 0,
    inline_image_data: true,
    max_html_bytes: 10_000_000,
    max_image_downloads: 5
  }.freeze

  def show_website_metadata
    head :expectation_failed and return unless url

    begin
      metadata =
        {
          url: page.url,
          title: page.title,
          description: page.description,
          image: best_image,
          images: page.images,
          hash_metadata: page.to_hash
        }
    rescue MetaInspector::Error => e
      Rails.logger.warn("show_website_metadata failed with #{e.class} for host #{requested_host}")
      head :unprocessable_content
    else
      render json: metadata
    end
  end

  private

  def url
    params[:url]
  end

  def page
    @page ||= MetaInspector.new(url, **INSPECTOR_OPTIONS)
  end

  def best_image
    page.images.best
  rescue MetaInspector::Error
    nil
  end

  def requested_host
    URI.parse(url.to_s).host
  rescue URI::Error
    nil
  end
end
