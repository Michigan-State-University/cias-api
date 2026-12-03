# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PATCH /v1/interventions/:id changing the organization', type: :request do
  let(:user) { create(:user, :confirmed, :admin) }
  let(:headers) { user.create_new_auth_token }
  let(:organization) { create(:organization) }
  let(:intervention) { create(:intervention, organization: organization) }
  let(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
  let(:personal_folder) { create(:folder, user: user) }
  let(:params) { { intervention: { organization_id: nil } } }
  let(:request) { patch v1_intervention_path(intervention.id), headers: headers, params: params }

  before do
    create(:folder_intervention, folder: organization_folder, intervention: intervention)
    create(:folder_intervention, folder: personal_folder, intervention: intervention)
  end

  it 'drops the organization folder row' do
    request

    expect(response).to have_http_status(:ok)
    expect(intervention.folder_interventions.organizational.exists?).to be false
  end

  it 'keeps the personal folder row' do
    request

    expect(intervention.folder_interventions.personal_for(user).pluck(:folder_id)).to eq([personal_folder.id])
  end

  context 'when the intervention already survived an organization deletion' do
    before { intervention.update_column(:from_deleted_organization, true) }

    it 'still drops the organization folder row' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.organizational.exists?).to be false
    end
  end
end
