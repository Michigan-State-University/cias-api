# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Answer::FileUpload reference guard', type: :request do
  let(:researcher) { create(:user, :confirmed, :researcher) }
  let(:participant) { create(:user, :confirmed, :participant) }
  let(:headers) { participant.create_new_auth_token }
  let(:intervention) { create(:intervention, :published, user: researcher, license_type: 'unlimited') }
  let(:session) { create(:session, intervention: intervention, position: 1) }
  let(:question_group) { create(:question_group, session: session) }
  let(:user_intervention) { create(:user_intervention, user: participant, intervention: intervention) }
  let(:user_session) { create(:user_session, user: participant, session: session, user_intervention: user_intervention) }

  def post_answer(question, type, data)
    post v1_user_session_answers_path(user_session.id),
         headers: headers, as: :json,
         params: { question_id: question.id, answer: { type: type, body: { data: [data] } } }
  end

  def post_upload_answer(question, value)
    post_answer(question, 'Answer::FileUpload', { var: 'file_upload_var', value: value })
  end

  def post_single(question, var, value)
    post_answer(question, 'Answer::Single', { var: var, value: value })
  end

  def stored_ids(question)
    Answer::FileUpload.find_by!(question: question, user_session: user_session).referenced_upload_ids
  end

  describe 'writing the body of an answer that already exists' do
    let!(:question) { create(:question_file_upload, question_group: question_group, position: 1) }
    let!(:upload) { create(:participant_upload, :clean, user_session: user_session, question: question) }

    before { post_upload_answer(question, [upload.id]) }

    it 'refuses an upload that belongs to another participant session' do
      foreign = create(:participant_upload, :clean, user_session: create(:user_session, session: session), question: question)

      post_upload_answer(question, [foreign.id])

      expect(response).to have_http_status(:unprocessable_content)
      expect(stored_ids(question)).to eq([upload.id])
    end

    it 'refuses an upload that was removed' do
      removed = create(:participant_upload, :clean, user_session: user_session, question: question)
      removed.destroy!

      post_upload_answer(question, [removed.id])

      expect(response).to have_http_status(:unprocessable_content)
      expect(stored_ids(question)).to eq([upload.id])
    end

    it 'refuses the same body again once its upload was removed' do
      upload.destroy!

      post_upload_answer(question, [upload.id])

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'continuing to the next session after the file was removed' do
    let!(:next_session) { create(:session, intervention: intervention, position: 2, schedule: 'immediately') }
    let!(:next_question) { create(:question_single, question_group: create(:question_group, session: next_session)) }

    context 'when the file upload question is the last one' do
      let!(:question) { create(:question_file_upload, question_group: question_group, position: 1) }

      it 'starts the next session' do
        upload = create(:participant_upload, :clean, user_session: user_session, question: question)
        post_upload_answer(question, [upload.id])
        delete v1_user_session_participant_upload_path(user_session.id, upload.id), headers: headers
        expect(response).to have_http_status(:no_content)

        get v1_user_session_questions_path(user_session.id), headers: headers

        expect(response).to have_http_status(:ok)
        expect(json_response['data']['id']).to eq(next_question.id)
      end
    end

    context 'when an earlier answer branches to the next session' do
      let!(:branching_question) do
        create(:question_single, question_group: question_group, position: 1,
                                 body: { data: [{ payload: 'a', value: '1' }, { payload: 'b', value: '2' }], variable: { name: 'q0var' } },
                                 formulas: [{ 'payload' => 'q0var',
                                              'patterns' => [{ 'match' => '=2',
                                                               'target' => [{ 'id' => next_session.id, 'probability' => '100', 'type' => 'Session' }] }] }])
      end
      let!(:question) { create(:question_file_upload, question_group: question_group, position: 2) }

      it 'starts the next session' do
        post_single(branching_question, 'q0var', '1')
        upload = create(:participant_upload, :clean, user_session: user_session, question: question)
        post_upload_answer(question, [upload.id])
        delete v1_user_session_participant_upload_path(user_session.id, upload.id), headers: headers
        post_single(branching_question, 'q0var', '2')
        expect(response).to have_http_status(:created)

        get v1_user_session_questions_path(user_session.id), headers: headers

        expect(response).to have_http_status(:ok)
        expect(json_response['data']['id']).to eq(next_question.id)
      end
    end
  end
end
