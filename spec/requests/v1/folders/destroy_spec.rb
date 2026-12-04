# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'DELETE /v1/folders/:id', type: :request do
  let(:request) { delete v1_folder_path(folder.id), headers: headers }
  let(:headers) { user.create_new_auth_token }

  context 'when auth' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }

    context 'is invalid' do
      let(:request) { delete v1_folder_path(folder.id) }

      it_behaves_like 'unauthorized user'
    end

    context 'is valid' do
      it_behaves_like 'authorized user'
    end
  end

  context 'when user owns the folder' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let!(:folder) { create(:folder, user: user) }

    it 'deletes the folder' do
      expect { request }.to change(Folder, :count).by(-1)
    end

    it 'returns no content' do
      request

      expect(response).to have_http_status(:no_content)
    end
  end

  context 'when the folder belongs to another user' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let!(:folder) { create(:folder) }

    it 'keeps the folder' do
      expect { request }.to avoid_changing(Folder, :count)
    end

    it 'returns not found' do
      request

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when user is an e_intervention_admin of the organization' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let!(:folder) { create(:folder, :organization_folder, organization: organization) }

    it 'keeps the organization folder' do
      expect { request }.to avoid_changing(Folder, :count)
    end

    it 'returns forbidden' do
      request

      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when user is an admin' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :admin) }
    let!(:folder) { create(:folder, :organization_folder, organization: organization) }

    it 'deletes the organization folder' do
      expect { request }.to change(Folder, :count).by(-1)
    end
  end

  context 'when user is a team admin' do
    let(:team) { create(:team) }
    let(:user) { team.team_admin }
    let(:team_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let!(:folder) { create(:folder, user: team_member) }

    it 'deletes the team member folder' do
      expect { request }.to change(Folder, :count).by(-1)
    end
  end

  context 'when the identifier is not a uuid' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }
    let(:request) { delete '/v1/folders/abc', headers: headers }

    it 'answers 422 and never leaks the query' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end
end
