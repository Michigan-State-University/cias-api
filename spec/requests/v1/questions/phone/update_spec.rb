# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PATCH /v1/question_groups/:question_group_id/questions/:id Question::Phone settings', type: :request do
  let(:user) { create(:user, :confirmed, :admin) }
  let(:intervention) { create(:intervention) }
  let(:session) { create(:session, intervention: intervention) }
  let(:question_group) { create(:question_group, session: session) }
  let(:question) { create(:question_phone, question_group: question_group) }
  let(:headers) { user.create_new_auth_token }
  let(:preferred_time) { false }
  let(:params) do
    {
      question: {
        type: question.type,
        settings: question.settings.merge('preferred_time' => preferred_time)
      }
    }
  end

  before do
    patch v1_question_group_question_path(question_group.id, question.id), params: params, headers: headers, as: :json
  end

  it 'persists the switch as a literal false' do
    expect(question.reload.settings['preferred_time']).to be false
  end
end
