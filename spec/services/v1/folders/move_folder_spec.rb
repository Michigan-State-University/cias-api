# frozen_string_literal: true

require 'rails_helper'

RSpec.describe V1::Folders::MoveFolder do
  let_it_be(:user) { create(:user, :confirmed, :researcher) }
  let(:first) { create(:folder, user: user, name: 'First') }
  let(:second) { create(:folder, user: user, name: 'Second') }

  it 'moves the folder under the parent' do
    described_class.call(first, second)

    expect(first.reload.parent_id).to eq(second.id)
  end

  it 'moves the folder to the root' do
    described_class.call(first, second)

    described_class.call(first, nil)

    expect(first.reload.parent_id).to be_nil
  end

  context 'when the folder was deleted by someone else after it was loaded' do
    it 'refuses the move instead of saving nothing and reporting success' do
      stale_first = Folder.find(first.id)
      Folder.where(id: first.id).delete_all

      expect { described_class.call(stale_first, second) }.to raise_error(ConcurrentEditException)
    end
  end

  context 'when the parent was moved by someone else after it was loaded' do
    it 'refuses the move instead of building a cycle' do
      stale_second = Folder.find(second.id)
      Folder.find(second.id).update!(parent: first)

      expect { described_class.call(Folder.find(first.id), stale_second) }
        .to raise_error(ActiveRecord::RecordInvalid, /subfolders/)
    end

    it 'leaves both folders out of a loop' do
      stale_second = Folder.find(second.id)
      Folder.find(second.id).update!(parent: first)

      begin
        described_class.call(Folder.find(first.id), stale_second)
      rescue ActiveRecord::RecordInvalid
        nil
      end

      expect(first.reload.parent_id).to be_nil
      expect(second.reload.parent_id).to eq(first.id)
    end
  end

  context 'when the folder itself was moved by someone else after it was loaded' do
    let(:child) { create(:folder, user: user, name: 'Child', parent: first) }

    it 'refuses the move instead of reporting a parent the database does not have' do
      stale_child = Folder.find(child.id)
      Folder.find(child.id).update!(parent: second)

      expect { described_class.call(stale_child, Folder.find(first.id)) }
        .to raise_error(ConcurrentEditException)
      expect(child.reload.parent_id).to eq(second.id)
    end

    it 'keeps a pending rename when nobody else moved the folder' do
      fresh_child = Folder.find(child.id)
      fresh_child.name = 'Renamed'

      described_class.call(fresh_child, Folder.find(second.id))

      expect(child.reload.name).to eq('Renamed')
      expect(child.reload.parent_id).to eq(second.id)
    end
  end
end
