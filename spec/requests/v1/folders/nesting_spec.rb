# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Nested folders', type: :request do
  let(:user) { create(:user, :confirmed, :researcher) }
  let(:headers) { user.create_new_auth_token }
  let(:parent) { create(:folder, user: user, name: 'Parent') }

  describe 'POST /v1/folders' do
    let(:request) { post v1_folders_path, headers: headers, params: params }

    before { parent }

    context 'with a parent folder' do
      let(:params) { { folder: { name: 'Child', parent_id: parent.id } } }

      it 'creates a subfolder owned by the parent owner' do
        expect { request }.to change(Folder, :count).by(1)

        created = Folder.find(json_response['data']['id'])
        expect(created.parent_id).to eq(parent.id)
        expect(created.user_id).to eq(user.id)
      end

      it 'returns the parent in the payload' do
        request

        expect(response).to have_http_status(:created)
        expect(json_response['data']['attributes']['parent_id']).to eq(parent.id)
      end
    end

    context 'with a parent belonging to another user' do
      let(:foreign_parent) { create(:folder) }
      let(:params) { { folder: { name: 'Child', parent_id: foreign_parent.id } } }

      before { foreign_parent }

      it 'returns not found' do
        expect { request }.to avoid_changing(Folder, :count)
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with a name already used under the same parent' do
      before { create(:folder, user: user, name: 'Child', parent: parent) }

      let(:params) { { folder: { name: 'child', parent_id: parent.id } } }

      it 'returns unprocessable entity' do
        expect { request }.to avoid_changing(Folder, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'when the parent is moved deeper between the authorization and the lock' do
      let(:root) { create(:folder, user: user, name: 'Root') }
      let(:deep) do
        create(:folder, user: user, name: 'L4',
                        parent: create(:folder, user: user, name: 'L3',
                                                parent: create(:folder, user: user, name: 'L2', parent: root)))
      end
      let(:target) { create(:folder, user: user, name: 'Target') }
      let(:params) { { folder: { name: 'Child', parent_id: target.id } } }

      before do
        deep
        target
        moved = false
        allow(Folder).to receive(:lock_owner).and_wrap_original do |original, *args|
          unless moved
            moved = true
            V1::Folders::MoveFolder.call(target, deep)
          end

          original.call(*args)
        end
      end

      it 'never nests deeper than the limit' do
        expect { request }.to avoid_changing(Folder, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'with a name used by a root folder' do
      let(:params) { { folder: { name: 'Parent', parent_id: parent.id } } }

      it 'creates the subfolder' do
        expect { request }.to change(Folder, :count).by(1)
        expect(response).to have_http_status(:created)
      end
    end
  end

  describe 'PATCH /v1/folders/:id' do
    let(:folder) { create(:folder, user: user, name: 'Moved') }
    let(:request) { patch v1_folder_path(folder.id), headers: headers, params: params }

    context 'with a parent folder' do
      let(:params) { { folder: { parent_id: parent.id } } }

      it 'moves the folder' do
        expect { request }.to change { folder.reload.parent_id }.from(nil).to(parent.id)
      end

      it 'keeps the name' do
        expect { request }.to avoid_changing { folder.reload.name }
      end
    end

    context 'with a null parent' do
      let(:folder) { create(:folder, user: user, name: 'Moved', parent: parent) }
      let(:params) { { folder: { parent_id: nil } } }

      it 'moves the folder back to the root' do
        expect { request }.to change { folder.reload.parent_id }.from(parent.id).to(nil)
      end
    end

    context 'with a name only' do
      let(:folder) { create(:folder, user: user, name: 'Moved', parent: parent) }
      let(:params) { { folder: { name: 'Renamed' } } }

      it 'keeps the parent' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(folder.reload.name).to eq('Renamed')
      end
    end

    context 'with its own descendant as the parent' do
      let(:folder) { parent }
      let(:child) { create(:folder, user: user, name: 'Child', parent: parent) }
      let(:params) { { folder: { parent_id: create(:folder, user: user, name: 'Grandchild', parent: child).id } } }

      it 'returns unprocessable entity' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'with itself as the parent' do
      let(:params) { { folder: { parent_id: folder.id } } }

      it 'returns unprocessable entity' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'with a parent belonging to another user' do
      let(:foreign_parent) { create(:folder) }
      let(:params) { { folder: { parent_id: foreign_parent.id } } }

      it 'returns not found' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when a sibling already uses the name' do
      let(:folder) { create(:folder, user: user, name: 'Clash') }
      let(:params) { { folder: { parent_id: parent.id } } }

      before { create(:folder, user: user, name: 'Clash', parent: parent) }

      it 'returns unprocessable entity' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'when the folder belongs to an organization' do
      let(:user) { create(:user, :confirmed, :admin) }
      let(:organization) { create(:organization) }
      let(:parent) { create(:folder, organization: organization, user: nil, name: 'Org parent') }
      let(:folder) { create(:folder, organization: organization, user: nil, name: 'Org child') }
      let(:params) { { folder: { parent_id: parent.id } } }

      it 'moves the folder inside the same organization' do
        expect { request }.to change { folder.reload.parent_id }.from(nil).to(parent.id)
      end
    end

    context 'when the parent belongs to another organization' do
      let(:user) { create(:user, :confirmed, :admin) }
      let(:folder) { create(:folder, :organization_folder, name: 'Org child') }
      let(:params) { { folder: { parent_id: create(:folder, :organization_folder, name: 'Other org parent').id } } }

      it 'returns unprocessable entity' do
        expect { request }.to avoid_changing { folder.reload.parent_id }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe 'DELETE /v1/folders/:id' do
    let(:request) { delete v1_folder_path(parent.id), headers: headers }

    it 'deletes the whole subtree' do
      child = create(:folder, user: user, name: 'Child', parent: parent)
      create(:folder, user: user, name: 'Grandchild', parent: child)

      expect { request }.to change(Folder, :count).by(-3)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe 'GET /v1/folders' do
    let(:request) { get v1_folders_path, headers: headers }

    it 'returns the parent of every folder' do
      child = create(:folder, user: user, name: 'Child', parent: parent)

      request

      parents = json_response['data'].to_h { |folder| [folder['id'], folder['attributes']['parent_id']] }
      expect(parents).to eq({ parent.id => nil, child.id => parent.id })
    end
  end
end
