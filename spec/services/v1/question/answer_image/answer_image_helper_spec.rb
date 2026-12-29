# frozen_string_literal: true

require 'rails_helper'

RSpec.describe V1::Question::AnswerImage::AnswerImageHelper, type: :service do
  let_it_be(:researcher) { create(:user, :confirmed, :researcher) }

  let(:intervention) { create(:intervention, user_id: researcher.id, status: 'published') }
  let(:session) { create(:session, intervention_id: intervention.id) }
  let(:question_group) { create(:question_group, session: session) }
  let(:question) { create(:question_rank_order, question_group: question_group) }
  let(:answer_id) { question.body['data'].first['id'] }
  let(:file) { Rack::Test::UploadedFile.new(Rails.root.join('spec/factories/images/test_image_1.jpg'), 'image/jpeg') }

  it 'refuses to attach an image' do
    expect { V1::Question::AnswerImage::Create.call(question, answer_id, file) }
      .to raise_error(ActiveRecord::RecordNotSaved, I18n.t('question.error.published_intervention'))
  end

  it 'attaches nothing' do
    question

    expect do
      V1::Question::AnswerImage::Create.call(question, answer_id, file)
    rescue ActiveRecord::RecordNotSaved
      nil
    end.not_to change { question.reload.answer_images.count }
  end

  context 'with an image attached before publication' do
    let(:intervention) { create(:intervention, user_id: researcher.id, status: 'draft') }

    let(:published_question) { Question.find(question.id) }

    before do
      V1::Question::AnswerImage::Create.call(question, answer_id, file)
      intervention.update!(status: 'published')
    end

    it 'refuses to change the image description' do
      expect { V1::Question::AnswerImage::Update.call(published_question, answer_id, 'new alt') }
        .to raise_error(ActiveRecord::RecordNotSaved, I18n.t('question.error.published_intervention'))
    end

    it 'refuses to remove the image' do
      expect { V1::Question::AnswerImage::Destroy.call(published_question, answer_id) }
        .to raise_error(ActiveRecord::RecordNotSaved, I18n.t('question.error.published_intervention'))
    end

    it 'keeps the image attached' do
      expect do
        V1::Question::AnswerImage::Destroy.call(published_question, answer_id)
      rescue ActiveRecord::RecordNotSaved
        nil
      end.not_to change { question.reload.answer_images.count }
    end
  end

  context 'when the intervention is still a draft' do
    let(:intervention) { create(:intervention, user_id: researcher.id, status: 'draft') }

    it 'attaches the image' do
      expect { V1::Question::AnswerImage::Create.call(question, answer_id, file) }
        .to change { question.reload.answer_images.count }.by(1)
    end
  end
end
