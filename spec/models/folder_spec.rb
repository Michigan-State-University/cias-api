# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Folder, type: :model do
  let_it_be(:user) { create(:user, :confirmed, :researcher) }
  let_it_be(:organization) { create(:organization) }

  describe 'owner' do
    it 'refuses a folder without an owner' do
      folder = described_class.new(name: 'Nameless')

      expect(folder).not_to be_valid
      expect(folder.errors[:base]).to include('must belong either to a user or to an organization')
    end

    it 'refuses a folder owned by both a user and an organization' do
      folder = described_class.new(name: 'Both', user: user, organization: organization)

      expect(folder).not_to be_valid
    end

    it 'refuses an organization that does not exist' do
      folder = described_class.new(name: 'Orphan', organization_id: SecureRandom.uuid)

      expect(folder).not_to be_valid
      expect(folder.errors[:organization]).to include('must exist')
    end

    it 'refuses a user that does not exist' do
      folder = described_class.new(name: 'Orphan', user_id: SecureRandom.uuid)

      expect(folder).not_to be_valid
      expect(folder.errors[:user]).to include('must exist')
    end
  end

  describe 'name' do
    it 'refuses a name longer than 255 characters' do
      expect(described_class.new(name: 'a' * 256, user: user)).not_to be_valid
    end

    it 'allows a name of 255 characters' do
      expect(described_class.new(name: 'a' * 255, user: user)).to be_valid
    end

    it 'refuses a duplicate that differs only in case' do
      create(:folder, user: user, name: 'Study A')

      expect(described_class.new(name: 'study a', user: user)).not_to be_valid
    end

    it 'has a unique index that stops a duplicate the validation never saw' do
      create(:folder, user: user, name: 'Study A')
      duplicate = described_class.new(name: 'Study A', user: user)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it 'allows the same name in another user scope' do
      create(:folder, user: user, name: 'Study A')

      expect(described_class.new(name: 'Study A', user: create(:user, :confirmed, :researcher))).to be_valid
    end

    it 'allows the same name in an organization scope' do
      create(:folder, user: user, name: 'Study A')

      expect(described_class.new(name: 'Study A', organization: organization)).to be_valid
    end

    it 'stores the name as plain text, without HTML tags' do
      folder = create(:folder, user: user, name: '  R&D <b>notes</b> ')

      expect(folder.reload.name).to eq('R&D notes')
    end

    it 'keeps the quotes and the angle bracket the user typed' do
      folder = create(:folder, user: user, name: %(Kids' "a < b"))

      expect(folder.reload.name).to eq(%(Kids' "a < b"))
    end

    it 'refuses a name made only of a script' do
      expect(described_class.new(name: '<script>alert(1)</script>', user: user)).not_to be_valid
    end

    it 'keeps the name unchanged however many times the folder is saved' do
      folder = create(:folder, user: user, name: 'R&D')

      2.times { folder.update!(updated_at: Time.current) }

      expect(folder.reload.name).to eq('R&D')
    end

    it 'counts the limit on the name the user typed, not on the escaped one' do
      folder = described_class.new(name: "#{'a' * 250}&&", user: user)

      expect(folder).to be_valid
    end
  end

  describe '#scope_name' do
    it 'is personal for a user folder' do
      expect(described_class.new(user: user).scope_name).to eq('personal')
    end

    it 'is organization for an organization folder' do
      expect(described_class.new(organization: organization).scope_name).to eq('organization')
    end
  end
end
