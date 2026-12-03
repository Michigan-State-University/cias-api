# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Folder, type: :model do
  let_it_be(:user) { create(:user, :confirmed, :researcher) }
  let_it_be(:other_user) { create(:user, :confirmed, :researcher) }
  let_it_be(:organization) { create(:organization) }
  let(:parent) { create(:folder, user: user, name: 'Parent') }

  describe 'parent' do
    it 'accepts a parent owned by the same user' do
      expect(described_class.new(name: 'Child', user: user, parent: parent)).to be_valid
    end

    it 'refuses a parent owned by another user' do
      folder = described_class.new(name: 'Child', user: other_user, parent: parent)

      expect(folder).not_to be_valid
      expect(folder.errors[:parent]).to include('must belong to the same user or organization as the folder')
    end

    it 'refuses a personal parent for an organization folder' do
      folder = described_class.new(name: 'Child', organization: organization, parent: parent)

      expect(folder).not_to be_valid
    end

    it 'refuses a parent from another organization' do
      organization_parent = create(:folder, :organization_folder, name: 'Org parent')
      folder = described_class.new(name: 'Child', organization: organization, parent: organization_parent)

      expect(folder).not_to be_valid
    end

    it 'refuses itself as a parent' do
      parent.parent = parent

      expect(parent).not_to be_valid
      expect(parent.errors[:parent]).to include('cannot be the folder itself or one of its subfolders')
    end

    it 'refuses its own descendant as a parent' do
      child = create(:folder, user: user, name: 'Child', parent: parent)
      grandchild = create(:folder, user: user, name: 'Grandchild', parent: child)

      parent.parent = grandchild

      expect(parent).not_to be_valid
    end

    it 'refuses a parent at the database level when it is the folder itself' do
      expect { parent.update_column(:parent_id, parent.id) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe 'name uniqueness' do
    it 'allows the same name under two different parents' do
      second_parent = create(:folder, user: user, name: 'Second parent')
      create(:folder, user: user, name: 'Shared', parent: parent)

      expect(described_class.new(name: 'Shared', user: user, parent: second_parent)).to be_valid
    end

    it 'refuses the same name under the same parent' do
      create(:folder, user: user, name: 'Shared', parent: parent)

      expect(described_class.new(name: 'shared', user: user, parent: parent)).not_to be_valid
    end

    it 'allows a subfolder named like a root folder' do
      expect(described_class.new(name: 'Parent', user: user, parent: parent)).to be_valid
    end

    it 'refuses two root folders with the same name at the database level' do
      parent

      expect { described_class.new(name: 'parent', user: user).save(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe 'depth' do
    def chain(levels)
      node = nil
      levels.times { |i| node = create(:folder, user: user, name: "L#{i}", parent: node) }
      node
    end

    it 'accepts a chain up to MAX_DEPTH levels' do
      deepest = chain(described_class::MAX_DEPTH)

      expect(deepest.ancestor_ids.size).to eq(described_class::MAX_DEPTH - 1)
    end

    it 'refuses a folder below the last allowed level' do
      folder = described_class.new(name: 'Too deep', user: user, parent: chain(described_class::MAX_DEPTH))

      expect(folder).not_to be_valid
      expect(folder.errors[:parent]).to include("cannot nest folders deeper than #{described_class::MAX_DEPTH} levels")
    end

    it 'refuses a move that pushes an existing subtree below the limit' do
      child = create(:folder, user: user, name: 'Sub child', parent: parent)
      create(:folder, user: user, name: 'Sub grandchild', parent: child)
      parent.parent = chain(described_class::MAX_DEPTH - 1)

      expect(parent).not_to be_valid
      expect(parent.errors[:parent]).to include("cannot nest folders deeper than #{described_class::MAX_DEPTH} levels")
    end

    it 'destroys the deepest allowed chain without a stack overflow' do
      root = described_class.find(chain(described_class::MAX_DEPTH).ancestor_ids.last)

      expect { root.destroy! }.to change(described_class, :count).by(-described_class::MAX_DEPTH)
    end
  end

  describe 'destroying' do
    it 'destroys the whole subtree' do
      child = create(:folder, user: user, name: 'Child', parent: parent)
      create(:folder, user: user, name: 'Grandchild', parent: child)

      expect { parent.destroy! }.to change(described_class, :count).by(-3)
    end

    it 'destroys the subtree of a user with nested folders' do
      child = create(:folder, user: user, name: 'Child', parent: parent)
      create(:folder, user: user, name: 'Grandchild', parent: child)

      expect { user.destroy! }.to change(described_class, :count).by(-3)
    end

    it 'destroys the subtree of an organization with nested folders' do
      organization_parent = create(:folder, organization: organization, name: 'Org parent', user: nil)
      create(:folder, organization: organization, name: 'Org child', user: nil, parent: organization_parent)

      expect { organization.destroy! }.to change(described_class, :count).by(-2)
    end
  end
end
