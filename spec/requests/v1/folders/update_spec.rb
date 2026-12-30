# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PATCH /v1/folders/:id', type: :request do
  let(:request) { patch v1_folder_path(folder.id), headers: headers, params: params }
  let(:headers) { user.create_new_auth_token }
  let(:params) { { folder: { name: 'Renamed' } } }

  context 'when auth' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }

    context 'is invalid' do
      let(:request) { patch v1_folder_path(folder.id), params: params }

      it_behaves_like 'unauthorized user'
    end

    context 'is valid' do
      it_behaves_like 'authorized user'
    end
  end

  context 'when user owns the folder' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user, name: 'Old name') }

    it 'renames the folder' do
      expect { request }.to change { folder.reload.name }.from('Old name').to('Renamed')
    end

    it 'returns the folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(json_response['data']['attributes']['name']).to eq('Renamed')
    end

    context 'when the new name is already taken in the same scope' do
      before { create(:folder, user: user, name: 'Renamed') }

      it 'returns unprocessable entity' do
        request

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  context 'when the folder belongs to another user' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, name: 'Old name') }

    it 'does not rename it' do
      expect { request }.to avoid_changing { folder.reload.name }
    end

    it 'returns not found' do
      request

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when an e_intervention_admin renames a folder of their organization' do
    let(:organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:folder) { create(:folder, :organization_folder, organization: organization, name: 'Old name') }

    it 'does not rename it' do
      expect { request }.to avoid_changing { folder.reload.name }
    end

    it 'returns forbidden' do
      request

      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when the folder belongs to another organization' do
    let(:organization) { create(:organization) }
    let(:other_organization) { create(:organization) }
    let(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:folder) { create(:folder, :organization_folder, organization: other_organization) }

    it 'returns not found' do
      request

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when the identifier is not a uuid' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }
    let(:request) { patch '/v1/folders/abc', headers: headers, params: params }

    it 'answers 422 and never leaks the query' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when parent_id is not a uuid' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }
    let(:params) { { folder: { parent_id: 'abc' } } }

    it 'answers 422' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when the folder payload is empty' do
    let(:user) { create(:user, :confirmed, :researcher) }
    let(:folder) { create(:folder, user: user) }
    let(:params) { { folder: {} } }

    it 'answers 422 instead of 400' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Nothing to update')
    end
  end
end
