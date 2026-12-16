# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /v1/user_sessions/:user_session_id/answers in another participant user session', type: :request do
  let_it_be(:researcher) { create(:user, :confirmed, :researcher) }
  let_it_be(:owner) { create(:user, :confirmed, :participant) }
  let_it_be(:intruder) { create(:user, :confirmed, :participant) }

  let(:intervention) { create(:intervention, user_id: researcher.id, status: 'published') }
  let(:session) { create(:session, intervention_id: intervention.id) }
  let(:question_group) { create(:question_group, session: session) }
  let(:question) { create(:question_single, question_group: question_group) }
  let(:owner_session) { create(:user_session, user: owner, session: session) }

  let(:body) { { data: [{ var: 'single_var', value: '1' }] } }

  def post_answer(user, user_session)
    post v1_user_session_answers_path(user_session.id),
         params: { answer: { type: 'Answer::Single', body: body }, question_id: question.id }.to_json,
         headers: user.create_new_auth_token.merge('CONTENT_TYPE' => 'application/json')
  end

  it 'refuses a participant writing into a user session that is not theirs' do
    post_answer(intruder, owner_session)

    expect(response).to have_http_status(:forbidden)
  end

  it 'writes no answer into that user session' do
    expect { post_answer(intruder, owner_session) }.not_to change(owner_session.answers, :count)
  end

  it 'still accepts the owner of the user session' do
    post_answer(owner, owner_session)

    expect(response).to have_http_status(:created)
  end
end
