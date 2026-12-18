# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /v1/folders', type: :request do
  let(:request) { post v1_folders_path, headers: headers, params: params }
  let(:headers) { user.create_new_auth_token }
  let(:params) { { folder: { name: 'Project X' } } }

  context 'when auth' do
    let(:user) { create(:user, :confirmed, :researcher) }

    context 'is invalid' do
      let(:request) { post v1_folders_path, params: params }

      it_behaves_like 'unauthorized user'
    end

    context 'is valid' do
      it_behaves_like 'authorized user'
    end
  end

  context 'when user is a researcher' do
    let(:user) { create(:user, :confirmed, :researcher) }

    it 'creates a personal folder' do
      expect { request }.to change(Folder, :count).by(1)
      expect(Folder.last).to have_attributes(name: 'Project X', user_id: user.id, organization_id: nil)
    end

    it 'returns the created folder' do
      request

      expect(response).to have_http_status(:created)
      expect(json_response['data']['attributes']).to include('name' => 'Project X', 'scope' => 'personal')
    end

    context 'when the name is already taken in the same scope' do
      before { create(:folder, user: user, name: 'project x') }

      it 'does not create a duplicate' do
        expect { request }.to avoid_changing(Folder, :count)
      end

      it 'returns unprocessable entity' do
        request

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'when the same name exists in another user scope' do
      before { create(:folder, name: 'Project X') }

      it 'creates the folder' do
        expect { request }.to change(Folder, :count).by(1)
      end
    end

    context 'when an organization folder is requested' do
      let(:organization) { create(:organization) }
      let(:params) { { folder: { name: 'Project X', organization_id: organization.id } } }

      it 'does not create the folder' do
        expect { request }.to avoid_changing(Folder, :count)
      end

      it 'returns forbidden' do
        request

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context 'when user is an e_intervention_admin' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:params) { { folder: { name: 'Project X', organization_id: organization.id } } }

    it 'does not create an organization folder' do
      expect { request }.to avoid_changing(Folder, :count)
    end

    it 'returns forbidden' do
      request

      expect(response).to have_http_status(:forbidden)
    end

    context 'when the organization is not theirs' do
      let(:other_organization) { create(:organization) }
      let(:params) { { folder: { name: 'Project X', organization_id: other_organization.id } } }

      it 'returns forbidden' do
        request

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context 'when user is an admin' do
    let(:user) { create(:user, :confirmed, :admin) }

    context 'when an organization folder is requested' do
      let(:organization) { create(:organization) }
      let(:params) { { folder: { name: 'Project X', organization_id: organization.id } } }

      it 'creates the organization folder' do
        expect { request }.to change(Folder, :count).by(1)
        expect(Folder.last).to have_attributes(name: 'Project X', user_id: nil, organization_id: organization.id)
      end
    end

    context 'when the organization does not exist' do
      let(:params) { { folder: { name: 'Project X', organization_id: SecureRandom.uuid } } }

      it 'returns unprocessable entity without the database error' do
        request

        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response['message']).to eq('Validation failed: Organization must exist')
      end
    end

    context 'when a user_id of somebody else is sent' do
      let(:other_user) { create(:user, :confirmed, :researcher) }
      let(:params) { { folder: { name: 'Project X', user_id: other_user.id } } }

      it 'creates the folder for that user' do
        request

        expect(response).to have_http_status(:created)
        expect(Folder.find(json_response['data']['id']).user_id).to eq(other_user.id)
      end
    end
  end

  context 'when a researcher sends a user_id of somebody else' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:other_user) { create(:user, :confirmed, :researcher) }
    let(:params) { { folder: { name: 'Project X', user_id: other_user.id } } }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when a team admin sends a user_id' do
    let(:team) { create(:team) }
    let(:user) { team.team_admin }
    let(:member) { create(:user, :confirmed, :researcher, team: team) }

    context 'when the user_id belongs to a team member' do
      let(:params) { { folder: { name: 'Project X', user_id: member.id } } }

      it 'creates the folder for that member' do
        request

        expect(response).to have_http_status(:created)
        expect(Folder.find(json_response['data']['id']).user_id).to eq(member.id)
      end
    end

    context 'when the user_id belongs to somebody outside the team' do
      let(:outsider) { create(:user, :confirmed, :researcher) }
      let(:params) { { folder: { name: 'Project X', user_id: outsider.id } } }

      it 'refuses the request' do
        request

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context 'when parent_id is not a uuid' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:params) { { folder: { name: 'Study', parent_id: 'abc' } } }

    it 'answers 422 and never leaks the query' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when both an organization and a user are given' do
    let(:user) { create(:user, :confirmed, :admin) }
    let(:organization) { create(:organization) }
    let(:other_user) { create(:user, :confirmed, :researcher) }
    let(:params) { { folder: { name: 'Both', organization_id: organization.id, user_id: other_user.id } } }

    it 'refuses instead of silently dropping the user' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('A folder belongs either to a user or to an organization, never to both')
    end

    it 'creates nothing' do
      expect { request }.not_to change(Folder, :count)
    end
  end

  context 'when the role has no folder permissions' do
    %i[participant organization_admin health_system_admin health_clinic_admin navigator third_party].each do |role|
      context "as #{role}" do
        let(:user) { create(:user, :confirmed, role) }

        it 'returns forbidden' do
          request

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
