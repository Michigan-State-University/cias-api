# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PATCH /v1/interventions/:intervention_id/folder', type: :request do
  let(:user) { create(:user, :confirmed, :researcher) }
  let(:headers) { user.create_new_auth_token }
  let(:intervention) { create(:intervention, user: user) }
  let(:folder) { create(:folder, user: user) }
  let(:params) { { folder_id: folder.id } }
  let(:request) { patch v1_intervention_folder_path(intervention_id: intervention.id), headers: headers, params: params }

  context 'when auth is invalid' do
    let(:request) { patch v1_intervention_folder_path(intervention_id: intervention.id) }

    it_behaves_like 'unauthorized user'
  end

  context 'when the folder is personal' do
    it 'puts the intervention into the folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(FolderIntervention.exists?(intervention_id: intervention.id, folder_id: folder.id)).to be true
    end

    it 'returns both scopes of the intervention' do
      request

      expect(json_response['intervention_folders'][intervention.id]).to eq('personal' => folder.id, 'organization' => nil)
    end

    it 'replaces the previous personal folder of the same user' do
      previous = create(:folder, user: user)
      create(:folder_intervention, folder: previous, intervention: intervention)

      request

      expect(intervention.folder_interventions.personal_for(user).pluck(:folder_id)).to eq([folder.id])
    end

    it 'keeps the personal folder of another user untouched' do
      other_user = create(:user, :confirmed, :researcher)
      other_folder = create(:folder, user: other_user)
      other_row = create(:folder_intervention, folder: other_folder, intervention: intervention)

      request

      expect(FolderIntervention.exists?(other_row.id)).to be true
    end
  end

  context 'when the folder belongs to someone else' do
    let(:folder) { create(:folder) }

    it 'does not reveal the folder' do
      request

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when the user is a view-only collaborator' do
    let(:owner) { create(:user, :confirmed, :researcher) }
    let(:intervention) { create(:intervention, user: owner) }

    before { create(:collaborator, user: user, intervention: intervention, view: true) }

    it 'allows filing someone else intervention in an own folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.personal_for(user).exists?).to be true
    end
  end

  context 'when user is an admin' do
    let(:user) { create(:user, :confirmed, :admin) }
    let(:organization) { create(:organization) }
    let(:intervention) { create(:intervention, organization: organization) }
    let(:folder) { create(:folder, :organization_folder, organization: organization) }

    it 'files the intervention in the organization folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.organizational.pluck(:folder_id)).to eq([folder.id])
    end

    context 'when the folder belongs to another organization' do
      let(:folder) { create(:folder, :organization_folder, organization: create(:organization)) }

      it 'refuses the request' do
        request

        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'files nothing' do
        request

        expect(intervention.folder_interventions.exists?).to be false
      end
    end

    context 'when a previous organization row exists' do
      let(:previous_folder) { create(:folder, :organization_folder, organization: organization) }
      let(:folder) { create(:folder, :organization_folder, organization: create(:organization)) }

      before { create(:folder_intervention, folder: previous_folder, intervention: intervention) }

      it 'keeps the previous row when the new folder is refused' do
        request

        expect(intervention.folder_interventions.organizational.pluck(:folder_id)).to eq([previous_folder.id])
      end
    end
  end

  context 'when user is a team admin' do
    let(:team) { create(:team) }
    let(:user) { team.team_admin }
    let(:team_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let(:intervention) { create(:intervention, user: team_member) }
    let(:folder) { create(:folder, user: user) }

    it 'files a team member intervention in an own folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(intervention.folder_interventions.personal_for(user).pluck(:folder_id)).to eq([folder.id])
    end

    context 'when the target folder belongs to the team member' do
      let(:folder) { create(:folder, user: team_member) }

      before { create(:folder_intervention, folder: create(:folder, user: team_member), intervention: intervention) }

      it 'replaces the row of the team member' do
        request

        expect(response).to have_http_status(:ok)
        expect(intervention.folder_interventions.personal_for(team_member).pluck(:folder_id)).to eq([folder.id])
      end

      it 'answers with the folder of the team member' do
        request

        expect(json_response['intervention_folders'][intervention.id]).to eq('personal' => folder.id, 'organization' => nil)
      end
    end
  end

  context 'when an e_intervention_admin targets the organization folder' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:intervention) { create(:intervention, organization: organization) }
    let(:folder) { create(:folder, :organization_folder, organization: organization) }

    it 'refuses to file into a folder it can only read' do
      request

      expect(response).to have_http_status(:forbidden)
      expect(intervention.folder_interventions.exists?).to be false
    end

    it 'does not reach an intervention of another organization' do
      intervention.update!(organization: create(:organization))

      request

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when the identifiers are not uuids' do
    let(:request) { patch '/v1/interventions/abc/folder', headers: headers, params: { folder_id: 'abc' } }

    it 'answers 422 and never leaks the query' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when the folder owner has no access to the intervention' do
    let(:team) { create(:team) }
    let(:user) { team.team_admin }
    let(:team_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let(:other_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let(:intervention) { create(:intervention, user: team_member) }
    let(:folder) { create(:folder, user: other_member) }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('The owner of this folder has no access to this intervention')
    end

    it 'files nothing' do
      request

      expect(intervention.folder_interventions.exists?).to be false
    end
  end
end
