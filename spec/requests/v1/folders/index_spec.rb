# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'GET /v1/folders', type: :request do
  let(:request) { get v1_folders_path, headers: headers, params: params }
  let(:headers) { user.create_new_auth_token }
  let(:params) { {} }

  context 'when auth' do
    let(:user) { create(:user, :confirmed, :researcher) }

    context 'is invalid' do
      let(:request) { get v1_folders_path }

      it_behaves_like 'unauthorized user'
    end

    context 'is valid' do
      it_behaves_like 'authorized user'
    end
  end

  context 'when user is a researcher' do
    let_it_be(:user) { create(:user, :confirmed, :researcher) }
    let_it_be(:own_folder) { create(:folder, user: user, name: 'Beta') }
    let_it_be(:second_folder) { create(:folder, user: user, name: 'alpha') }
    let_it_be(:other_user_folder) { create(:folder, name: 'Someone else') }

    before { request }

    it 'returns only own folders' do
      expect(json_response['data'].pluck('id')).to contain_exactly(own_folder.id, second_folder.id)
    end

    it 'orders folders by name, case insensitive' do
      expect(json_response['data'].pluck('id')).to eq([second_folder.id, own_folder.id])
    end

    it 'marks personal folders as manageable' do
      expect(json_response['data'].map { |folder| folder['attributes']['can_manage'] }).to all(be true)
    end

    it 'returns the personal scope' do
      expect(json_response['data'].map { |folder| folder['attributes']['scope'] }).to all(eq('personal'))
    end

    it 'names the owner of every personal folder' do
      expect(json_response['data'].map { |folder| folder['attributes']['owner_name'] }).to all(eq(user.full_name))
    end

    it 'returns no organizations to create folders in' do
      expect(json_response['organizations']).to eq([])
    end
  end

  context 'when counting interventions in a folder' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }
    let!(:visible_intervention) { create(:intervention, user: user) }
    let!(:hidden_intervention) { create(:intervention, user: user, is_hidden: true) }
    let!(:other_user_intervention) { create(:intervention) }

    before do
      create(:folder_intervention, folder: folder, intervention: visible_intervention)
      create(:folder_intervention, folder: folder, intervention: hidden_intervention)
      create(:folder_intervention, folder: folder, intervention: other_user_intervention)
      request
    end

    it 'counts only interventions the user can see' do
      expect(json_response['data'].first['attributes']['interventions_count']).to eq(1)
    end
  end

  context 'when filtering by own organization_id' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let!(:organization_folder) { create(:folder, :organization_folder, organization: organization, name: 'Study A') }
    let!(:personal_folder) { create(:folder, user: user, name: 'Mine') }
    let(:params) { { organization_id: organization.id } }

    before { request }

    it 'returns only folders of that organization' do
      expect(json_response['data'].pluck('id')).to contain_exactly(organization_folder.id)
    end

    it 'leaves out the personal folder' do
      expect(json_response['data'].pluck('id')).not_to include(personal_folder.id)
    end
  end

  context 'when user is an e_intervention_admin' do
    let(:organization) { create(:organization) }
    let(:other_organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let!(:organization_folder) { create(:folder, :organization_folder, organization: organization, name: 'Study A') }
    let!(:other_organization_folder) { create(:folder, :organization_folder, organization: other_organization, name: 'Study B') }

    before { request }

    it 'returns folders of own organization only' do
      expect(json_response['data'].pluck('id')).to contain_exactly(organization_folder.id)
    end

    it 'returns the organization name' do
      expect(json_response['data'].first['attributes']['organization_name']).to eq(organization.name)
    end

    it 'leaves the owner name empty for an organization folder' do
      expect(json_response['data'].first['attributes']['owner_name']).to be_nil
    end

    it 'returns the organization scope' do
      expect(json_response['data'].first['attributes']['scope']).to eq('organization')
    end

    it 'lists the organization without the right to create folders in it' do
      expect(json_response['organizations']).to include(
        hash_including('id' => organization.id, 'name' => organization.name, 'can_create_folders' => false)
      )
    end

    context 'when organization_id is malformed' do
      let(:params) { { organization_id: 'not-a-uuid' } }

      it 'refuses the request' do
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response['message']).to eq('Identifier must be a valid UUID')
      end
    end

    context 'when organization_id is sent as an array' do
      let(:params) { { organization_id: ['not-a-uuid'] } }

      it 'answers 422 instead of ignoring the filter' do
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response['message']).to eq('Identifier must be a valid UUID')
      end
    end

    context 'when filtering by organization_id' do
      let(:params) { { organization_id: other_organization.id } }

      it 'returns an empty collection instead of other organization folders' do
        expect(json_response['data']).to eq([])
      end
    end
  end

  context 'when user has no folder permissions' do
    %i[participant organization_admin].each do |role|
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
