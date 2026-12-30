# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'DELETE /v1/interventions/:intervention_id/folder', type: :request do
  let(:user) { create(:user, :confirmed, :researcher) }
  let(:headers) { user.create_new_auth_token }
  let(:intervention) { create(:intervention, user: user) }
  let(:folder) { create(:folder, user: user) }
  let(:params) { { scope: 'personal' } }
  let(:request) { delete v1_intervention_folder_path(intervention_id: intervention.id), headers: headers, params: params }

  before { create(:folder_intervention, folder: folder, intervention: intervention) }

  context 'when auth is invalid' do
    let(:request) { delete v1_intervention_folder_path(intervention_id: intervention.id) }

    it_behaves_like 'unauthorized user'
  end

  it 'takes the intervention out of the folder' do
    request

    expect(response).to have_http_status(:ok)
    expect(intervention.folder_interventions.exists?).to be false
  end

  it 'returns empty scopes' do
    request

    expect(json_response['intervention_folders'][intervention.id]).to eq('personal' => nil, 'organization' => nil)
  end

  it 'never deletes the intervention' do
    request

    expect(Intervention.exists?(intervention.id)).to be true
  end

  context 'when scope is organization' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :admin) }
    let(:intervention) { create(:intervention, organization: organization) }
    let(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
    let(:params) { { scope: 'organization' } }

    before { create(:folder_intervention, folder: organization_folder, intervention: intervention) }

    it 'keeps the personal folder' do
      request

      expect(intervention.folder_interventions.personal_for(user).exists?).to be true
    end

    it 'removes the organization row' do
      request

      expect(intervention.folder_interventions.organizational.exists?).to be false
    end
  end

  context 'when scope is missing' do
    let(:params) { {} }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'says which scopes exist' do
      request

      expect(json_response['message']).to eq('Scope must be one of: personal, organization')
    end

    it 'leaves every folder untouched' do
      request

      expect(intervention.folder_interventions.exists?).to be true
    end
  end

  context 'when scope is unknown' do
    let(:params) { { scope: 'everything' } }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context 'when folder_id points at a folder of a team member' do
    let(:team) { create(:team) }
    let(:user) { team.team_admin }
    let(:team_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let(:intervention) { create(:intervention, user: team_member) }
    let(:folder) { create(:folder, user: team_member) }
    let(:params) { { folder_id: folder.id } }

    it 'removes the row of the team member' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.personal_for(team_member).exists?).to be false
    end

    it 'keeps the row of another owner' do
      other_user = create(:user, :confirmed, :researcher)
      other_row = create(:folder_intervention, folder: create(:folder, user: other_user), intervention: intervention)

      request

      expect(FolderIntervention.exists?(other_row.id)).to be true
    end

    it 'refuses a folder the caller cannot manage' do
      stranger_folder = create(:folder, user: create(:user, :confirmed, :researcher))
      create(:folder_intervention, folder: stranger_folder, intervention: intervention)

      delete v1_intervention_folder_path(intervention_id: intervention.id),
             headers: headers, params: { folder_id: stranger_folder.id }

      expect(response).to have_http_status(:not_found)
      expect(intervention.folder_interventions.personal_for(stranger_folder.user).exists?).to be true
    end
  end

  context 'when scope is personal and another user filed the same intervention' do
    let(:other_user) { create(:user, :confirmed, :researcher) }

    before { create(:folder_intervention, folder: create(:folder, user: other_user), intervention: intervention) }

    it 'removes only the row of the caller' do
      request

      expect(intervention.folder_interventions.personal_for(user).exists?).to be false
      expect(intervention.folder_interventions.personal_for(other_user).exists?).to be true
    end
  end

  context 'when an e_intervention_admin targets the organization folder' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:intervention) { create(:intervention, organization: organization) }
    let(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
    let(:params) { { scope: 'organization' } }

    before { create(:folder_intervention, folder: organization_folder, intervention: intervention) }

    it 'refuses to unfile from a folder it can only read' do
      request

      expect(response).to have_http_status(:forbidden)
      expect(intervention.folder_interventions.organizational.exists?).to be true
    end

    context 'with the folder_id of that folder' do
      let(:params) { { scope: 'organization', folder_id: organization_folder.id } }

      it 'refuses to unfile from a folder it can only read' do
        request

        expect(response).to have_http_status(:forbidden)
        expect(intervention.folder_interventions.organizational.exists?).to be true
      end
    end
  end

  context 'when a view-only collaborator targets the organization folder' do
    let(:organization) { create(:organization) }
    let(:owner) { create(:user, :confirmed, :researcher) }
    let(:intervention) { create(:intervention, user: owner, organization: organization) }
    let(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
    let(:params) { { scope: 'organization' } }

    before do
      create(:collaborator, user: user, intervention: intervention, view: true)
      create(:folder_intervention, folder: organization_folder, intervention: intervention)
    end

    it 'refuses to unfile from a folder it cannot manage' do
      request

      expect(response).to have_http_status(:forbidden)
      expect(intervention.folder_interventions.organizational.exists?).to be true
    end
  end

  context 'when the caller cannot manage organization folders' do
    let(:params) { { scope: 'organization' } }

    it 'answers forbidden whether or not an organization row exists' do
      request

      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when folder_id is sent as an array' do
    let(:other_folder) { create(:folder, user: user, name: 'Other') }
    let(:params) { { folder_id: [other_folder.id], scope: 'personal' } }

    it 'answers 422 and never deletes the row it did not address' do
      expect { request }.to avoid_changing(FolderIntervention, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
      expect(intervention.folder_interventions.exists?).to be true
    end
  end

  context 'when the intervention is hidden' do
    before { intervention.update!(is_hidden: true) }

    it 'still takes it out of the folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.exists?).to be false
    end
  end
end
