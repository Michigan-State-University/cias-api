# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'GET /v1/interventions with folder filters', type: :request do
  let_it_be(:user) { create(:user, :confirmed, :researcher) }
  let_it_be(:folder) { create(:folder, user: user) }
  let_it_be(:filed_intervention) { create(:intervention, user: user) }
  let_it_be(:unfiled_intervention) { create(:intervention, user: user) }

  let(:headers) { user.create_new_auth_token }
  let(:request) { get v1_interventions_path, headers: headers, params: params }

  before { create(:folder_intervention, folder: folder, intervention: filed_intervention) }

  context 'when folder_id is given' do
    let(:params) { { folder_id: folder.id } }

    it 'returns only interventions from that folder' do
      request

      expect(json_response['data'].pluck('id')).to eq([filed_intervention.id])
    end
  end

  context 'when unfiled is given' do
    let(:params) { { unfiled: true } }

    it 'returns only interventions outside every folder' do
      request

      expect(json_response['data'].pluck('id')).to eq([unfiled_intervention.id])
    end
  end

  context 'when no folder filter is given' do
    let(:params) { {} }

    it 'returns every intervention' do
      request

      expect(json_response['data'].pluck('id')).to contain_exactly(filed_intervention.id, unfiled_intervention.id)
    end

    it 'returns a folder map entry for every intervention on the page' do
      request

      expect(json_response['intervention_folders'].keys).to contain_exactly(filed_intervention.id, unfiled_intervention.id)
      expect(json_response['intervention_folders'][unfiled_intervention.id]).to eq('personal' => nil, 'organization' => nil)
    end
  end

  context 'when unfiled is false' do
    let(:params) { { unfiled: false } }

    it 'returns every intervention' do
      request

      expect(json_response['data'].pluck('id')).to contain_exactly(filed_intervention.id, unfiled_intervention.id)
    end

    context 'when folder_id is given as well' do
      let(:params) { { unfiled: false, folder_id: folder.id } }

      it 'filters by the folder instead of refusing the request' do
        request

        expect(response).to have_http_status(:ok)
        expect(json_response['data'].pluck('id')).to eq([filed_intervention.id])
      end
    end
  end

  context 'when both folder_id and unfiled are given' do
    let(:params) { { folder_id: folder.id, unfiled: true } }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context 'when an e-intervention admin filed the intervention' do
    let(:organization) { create(:organization) }
    let(:e_intervention_admin) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
    let!(:organization_intervention) { create(:intervention, user: user, organization: organization) }

    before { create(:folder_intervention, folder: organization_folder, intervention: organization_intervention) }

    context 'when the owner cannot see that folder' do
      let(:params) { { unfiled: true } }

      it 'still lists the intervention as unfiled' do
        request

        expect(json_response['data'].pluck('id')).to include(organization_intervention.id)
      end

      it 'hides the folder id from the map' do
        get v1_interventions_path, headers: headers

        expect(json_response['intervention_folders'][organization_intervention.id]).to eq('personal' => nil, 'organization' => nil)
      end
    end

    context 'when the user can see that folder' do
      let(:headers) { e_intervention_admin.create_new_auth_token }
      let(:params) { { unfiled: true } }

      it 'leaves the intervention out of the unfiled list' do
        request

        expect(json_response['data'].pluck('id')).not_to include(organization_intervention.id)
      end

      it 'returns the folder id in the map' do
        get v1_interventions_path, headers: headers

        expect(json_response['intervention_folders'][organization_intervention.id]).to eq(
          'personal' => nil, 'organization' => organization_folder.id
        )
      end
    end

    context 'when the user is an admin outside that organization' do
      let(:headers) { create(:user, :confirmed, :admin).create_new_auth_token }
      let(:params) { { unfiled: true } }

      it 'leaves the intervention out of the unfiled list' do
        request

        expect(json_response['data'].pluck('id')).to include(unfiled_intervention.id)
        expect(json_response['data'].pluck('id')).not_to include(organization_intervention.id)
      end
    end
  end

  context 'when another user filed the intervention in their own folder' do
    let(:other_user) { create(:user, :confirmed, :researcher) }
    let(:params) { { unfiled: true } }

    before { create(:folder_intervention, folder: create(:folder, user: other_user), intervention: unfiled_intervention) }

    it 'still lists the intervention as unfiled for its owner' do
      request

      expect(json_response['data'].pluck('id')).to include(unfiled_intervention.id)
    end
  end

  context 'when folder_id belongs to someone else' do
    let(:params) { { folder_id: create(:folder).id } }

    it 'returns an empty list without revealing the folder' do
      request

      expect(response).to have_http_status(:ok)
      expect(json_response['data']).to eq([])
    end
  end

  context 'when folder_id belongs to someone else and holds an intervention the user can see' do
    let(:collaborator) { create(:user, :confirmed, :researcher) }
    let(:collaborator_folder) { create(:folder, user: collaborator) }
    let(:params) { { folder_id: collaborator_folder.id } }

    before do
      create(:collaborator, user: collaborator, intervention: filed_intervention, view: true)
      create(:folder_intervention, folder: collaborator_folder, intervention: filed_intervention)
    end

    it 'returns an empty list without revealing what the folder holds' do
      request

      expect(response).to have_http_status(:ok)
      expect(json_response['data']).to eq([])
      expect(json_response['interventions_size']).to eq(0)
    end
  end

  context 'when folder_id is not a uuid' do
    let(:params) { { folder_id: 'not-a-uuid' } }

    it 'refuses the request' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when unfiled is sent as an array' do
    let(:params) { { unfiled: [true] } }

    it 'answers 422 instead of returning the full list' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end

  context 'when folder_id is sent as an array' do
    let(:params) { { folder_id: [folder.id] } }

    it 'answers 422 instead of ignoring the filter' do
      request

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['message']).to eq('Identifier must be a valid UUID')
    end
  end
end
