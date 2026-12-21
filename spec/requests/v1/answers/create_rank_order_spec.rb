# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /v1/user_sessions/:user_session_id/answers for a rank order question', type: :request do
  let(:researcher) { create(:user, :confirmed, :researcher) }
  let(:intervention) { create(:intervention, user_id: researcher.id) }
  let(:session) { create(:session, intervention_id: intervention.id) }
  let(:question_group) { create(:question_group, session: session) }
  let(:question) { create(:question_rank_order, question_group: question_group) }
  let(:user) { create(:user, :participant, :confirmed) }
  let(:user_session) { create(:user_session, user: user, session: session) }
  let(:data) do
    [
      { var: 'rank_food', value: '1' },
      { var: 'rank_sleep', value: '2' },
      { var: 'rank_exercise', value: '3' }
    ]
  end
  let(:skipped) { false }
  let(:params) do
    {
      answer: { type: 'Answer::RankOrder', body: { data: data } },
      question_id: question.id,
      skipped: skipped
    }
  end

  before do
    post v1_user_session_answers_path(user_session.id),
         params: params.to_json,
         headers: user.create_new_auth_token.merge('CONTENT_TYPE' => 'application/json')
  end

  context 'when the participant ranks every item' do
    it 'returns correct http status' do
      expect(response).to have_http_status(:created)
    end

    it 'returns correct answer type' do
      expect(json_response['data']['attributes']['type']).to eq 'Answer::RankOrder'
    end

    it 'stores the rank of every item' do
      expect(Answer.last.decrypted_body['data']).to eq(
        [
          { 'var' => 'rank_food', 'value' => '1' },
          { 'var' => 'rank_sleep', 'value' => '2' },
          { 'var' => 'rank_exercise', 'value' => '3' }
        ]
      )
    end
  end

  context 'when a rank is used twice' do
    let(:data) do
      [
        { var: 'rank_food', value: '1' },
        { var: 'rank_sleep', value: '1' },
        { var: 'rank_exercise', value: '3' }
      ]
    end

    it 'returns correct http status' do
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'saves no answer' do
      expect(Answer.count).to be(0)
    end
  end

  context 'when an item is missing' do
    let(:data) do
      [
        { var: 'rank_food', value: '1' },
        { var: 'rank_sleep', value: '2' }
      ]
    end

    it 'returns correct http status' do
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'saves no answer' do
      expect(Answer.count).to be(0)
    end
  end

  context 'when the participant skips the question' do
    let(:data) { [] }
    let(:skipped) { true }

    it 'returns correct http status' do
      expect(response).to have_http_status(:created)
    end

    it 'marks the answer as skipped' do
      expect(Answer.last.skipped).to be(true)
    end
  end

  context 'when the participant skips with the placeholder row cias-web sends' do
    let(:data) { [{ var: '', value: '' }] }
    let(:skipped) { true }

    it 'returns correct http status' do
      expect(response).to have_http_status(:created)
    end

    it 'marks the answer as skipped' do
      expect(Answer.last.skipped).to be(true)
    end
  end
end
