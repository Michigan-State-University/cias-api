# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Import::V3::QuestionService do
  subject(:imported) { described_class.call(question_group.id, question_hash) }

  let(:question_group) { create(:question_group, session: create(:session)) }
  let(:first_id) { SecureRandom.uuid }
  let(:last_id) { SecureRandom.uuid }
  let(:image_path) { Rails.root.join('spec/factories/images/test_image_1.jpg') }
  let(:file) { Base64.encode64(image_path.binread) }
  let(:image_owner_id) { last_id }

  let(:question_hash) do
    {
      type: 'Question::RankOrder',
      settings: { image: false, title: true, video: false, required: true, subtitle: true, narrator_skippable: false },
      position: 1,
      title: 'Rank Order',
      subtitle: 'Order these',
      narrator: { blocks: [], settings: { voice: true, animation: true, character: 'peedy' } },
      video_url: nil,
      formulas: [],
      body: {
        data: [
          { id: first_id, payload: 'Sleep', variable: { name: 'rank_sleep' } },
          { id: last_id, payload: 'Food', variable: { name: 'rank_food' } }
        ]
      },
      original_text: { title: '', subtitle: '', image_description: '' },
      version: '3',
      answer_images: [
        { file: file, extension: 'jpg', content_type: 'image/jpeg', compressed: false,
          description: 'A bed', metadata: { answer_id: image_owner_id, identified: true } }
      ]
    }
  end

  it 'keeps every item, its order and its variable' do
    expect(imported.body['data'].pluck('payload')).to eq(%w[Sleep Food])
    expect(imported.question_variables).to eq(%w[rank_sleep rank_food])
  end

  it 'keeps item ids' do
    expect(imported.body['data'].pluck('id')).to eq([first_id, last_id])
  end

  it 're-attaches the item image to the item it belonged to' do
    expect(imported.answer_images.count).to eq(1)
    expect(imported.reload.body['data'].last['image_id']).to eq(imported.answer_images.first.id)
    expect(imported.reload.body['data'].first['image_id']).to be_nil
  end

  context 'when the image answer_id matches no item' do
    let(:image_owner_id) { SecureRandom.uuid }

    it 'ignores an image whose answer_id matches no item' do
      expect(imported.answer_images.count).to eq(1)
      expect(imported.reload.body['data'].pluck('image_id')).to all(be_nil)
    end
  end

  context 'with the hash produced by the real export serializer' do
    let(:source) do
      create(:question_rank_order, question_group: create(:question_group, session: create(:session)),
                                   body: { data: [
                                     { id: first_id, payload: 'Sleep', variable: { name: 'rank_sleep' } },
                                     { id: last_id, payload: 'Food', variable: { name: 'rank_food' } }
                                   ] }).tap do |question|
        question.answer_images.attach(
          io: File.open(image_path), filename: 'item.jpg', content_type: 'image/jpeg',
          metadata: { answer_id: last_id, identified: true }
        )
      end
    end
    let(:exported) { V1::Export::QuestionSerializer.new(source).as_json.deep_symbolize_keys }
    let(:round_tripped) { described_class.call(create(:question_group, session: create(:session)).id, exported) }

    it 'round trips through the real export serializer' do
      expect(exported[:version]).to eq('3')
      expect(round_tripped.reload.body['data'].pluck('id')).to eq([first_id, last_id])
      expect(round_tripped.reload.body['data'].last['image_id']).to eq(round_tripped.answer_images.first.id)
      expect(round_tripped.reload.body['data'].first['image_id']).to be_nil
    end
  end
end
