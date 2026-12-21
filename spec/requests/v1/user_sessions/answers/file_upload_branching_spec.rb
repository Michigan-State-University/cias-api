# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'File Upload answer when branching skips the question', type: :request do
  let(:researcher) { create(:user, :confirmed, :researcher) }
  let(:participant) { create(:user, :confirmed, :participant) }
  let(:headers) { participant.create_new_auth_token }
  let(:intervention) { create(:intervention, :published, user: researcher, license_type: 'unlimited') }
  let(:session) { create(:session, intervention: intervention) }
  let(:question_group) { create(:question_group, session: session) }
  let!(:q0) do
    create(:question_single, question_group: question_group, position: 1,
                             body: { data: [{ payload: 'a', value: '1' }, { payload: 'b', value: '2' }], variable: { name: 'q0var' } })
  end
  let!(:q1) { create(:question_file_upload, question_group: question_group, position: 2) }
  let!(:q2) do
    create(:question_single, question_group: question_group, position: 3,
                             body: { data: [{ payload: 'a', value: '1' }], variable: { name: 'q2var' } })
  end
  let!(:q3) do
    create(:question_single, question_group: question_group, position: 4,
                             body: { data: [{ payload: 'a', value: '1' }], variable: { name: 'q3var' } })
  end
  let(:user_intervention) { create(:user_intervention, user: participant, intervention: intervention) }
  let(:user_session) { create(:user_session, user: participant, session: session, user_intervention: user_intervention) }

  before do
    target = { 'id' => q3.id, 'probability' => '100', 'type' => 'Question::Single' }
    q0.update!(formulas: [{ 'payload' => 'q0var', 'patterns' => [{ 'match' => '=2', 'target' => [target] }] }])
  end

  def post_answer(question, type, data)
    post v1_user_session_answers_path(user_session.id),
         headers: headers, as: :json,
         params: { question_id: question.id, answer: { type: type, body: { data: [data] } } }
    expect(response).to have_http_status(:created)
  end

  def post_single(question, var, value)
    post_answer(question, 'Answer::Single', { var: var, value: value })
  end

  it 'lets the participant continue after removing the file and branching around the question' do
    post_single(q0, 'q0var', '1')
    get v1_user_session_questions_path(user_session.id), headers: headers
    expect(json_response['data']['id']).to eq(q1.id)

    upload = create(:participant_upload, :clean, user_session: user_session, question: q1)
    post_answer(q1, 'Answer::FileUpload', { var: 'file_upload_var', value: [upload.id] })

    get v1_user_session_previous_question_path(user_session.id), headers: headers, params: { current_question_id: q2.id }
    expect(response).to have_http_status(:ok)
    expect(json_response['data']['id']).to eq(q1.id)

    delete v1_user_session_participant_upload_path(user_session.id, upload.id), headers: headers
    expect(response).to have_http_status(:no_content)

    get v1_user_session_previous_question_path(user_session.id), headers: headers, params: { current_question_id: q1.id }
    expect(response).to have_http_status(:ok)
    expect(json_response['data']['id']).to eq(q0.id)

    post_single(q0, 'q0var', '2')
    get v1_user_session_questions_path(user_session.id), headers: headers
    first = [response.status, response.body[0, 120]]
    get v1_user_session_questions_path(user_session.id), headers: headers
    expect([first, [response.status, response.body[0, 120]]].map(&:first)).to eq([200, 200]), "got #{first.inspect}, retry #{response.status}"
    expect(json_response['data']['id']).to eq(q3.id)
  end
end
