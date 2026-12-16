# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rank order item images', type: :model do
  let(:question) { create(:question_rank_order) }

  before do
    question.body['data'].first['id'] = 'item-1'
    question.save!
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new('image-bytes'),
      filename: 'item.png',
      content_type: 'image/png',
      metadata: { answer_id: 'item-1' }
    )
    question.answer_images.attach(blob)
  end

  it 'gives every cloned item a fresh id and re-attaches its image' do
    clone = Clone::Question.new(question, { question_group_id: question.question_group_id, clean_formulas: true }).execute

    cloned_item = clone.body['data'].first
    expect(cloned_item['id']).not_to eq('item-1')
    expect(clone.answer_images.count).to eq(1)
    expect(cloned_item['image_id']).to eq(clone.answer_images.first.id)
  end
end
