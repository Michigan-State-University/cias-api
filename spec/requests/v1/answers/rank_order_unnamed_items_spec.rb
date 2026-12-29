# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /v1/user_sessions/:user_session_id/answers for a rank order question without named items', type: :request do
  let_it_be(:researcher) { create(:user, :confirmed, :researcher) }
  let_it_be(:participant) { create(:user, :participant, :confirmed) }

  let(:intervention) { create(:intervention, user_id: researcher.id) }
  let(:session) { create(:session, intervention_id: intervention.id) }
  let(:question_group) { create(:question_group, session: session) }
  let(:user_session) { create(:user_session, user: participant, session: session) }
  let(:question) do
    create(:question_rank_order,
           question_group: question_group,
           settings: Question::RankOrder.assign_default_values('settings').merge('required' => false),
           body: { data: [{ id: 'a', payload: 'A', variable: { name: '' } },
                          { id: 'b', payload: 'B', variable: { name: '' } }] })
  end

  def post_answer(data, extra = {})
    post v1_user_session_answers_path(user_session.id),
         params: { answer: { type: 'Answer::RankOrder', body: { data: data } }, question_id: question.id }.merge(extra).to_json,
         headers: participant.create_new_auth_token.merge('CONTENT_TYPE' => 'application/json')
  end

  it 'accepts the placeholder row the web sends when nothing is rankable' do
    post_answer([{ var: '', value: '' }])

    expect(response).to have_http_status(:created)
  end

  it 'accepts the same placeholder row when the participant skips' do
    post_answer([{ var: '', value: '' }], skipped: true)

    expect(response).to have_http_status(:created)
  end

  it 'still rejects a ranking that misses a named item' do
    question.body['data'][0]['variable']['name'] = 'rank_a'
    question.save!

    post_answer([{ var: '', value: '' }])

    expect(response).to have_http_status(:unprocessable_content)
  end
end
