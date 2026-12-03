# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FolderIntervention, type: :model do
  let_it_be(:user) { create(:user, :confirmed, :researcher) }
  let(:intervention) { create(:intervention, user: user) }

  describe 'scope denormalization' do
    it 'copies user_id from a personal folder' do
      folder = create(:folder, user: user)

      row = described_class.create!(folder: folder, intervention: intervention)

      expect(row.user_id).to eq(user.id)
    end

    it 'leaves user_id empty for an organization folder' do
      organization = create(:organization)
      intervention.update!(organization: organization)
      folder = create(:folder, :organization_folder, organization: organization)

      row = described_class.create!(folder: folder, intervention: intervention)

      expect(row.user_id).to be_nil
    end
  end

  describe 'one folder per scope' do
    it 'refuses a second personal folder for the same user' do
      create(:folder_intervention, folder: create(:folder, user: user), intervention: intervention)

      expect do
        described_class.create!(folder: create(:folder, user: user), intervention: intervention)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it 'allows a personal folder of another user' do
      create(:folder_intervention, folder: create(:folder, user: user), intervention: intervention)
      other_user = create(:user, :confirmed, :researcher)

      expect do
        described_class.create!(folder: create(:folder, user: other_user), intervention: intervention)
      end.not_to raise_error
    end
  end

  describe 'organization match' do
    it 'refuses an organization folder of a different organization' do
      intervention.update!(organization: create(:organization))
      folder = create(:folder, :organization_folder, organization: create(:organization))

      row = described_class.new(folder: folder, intervention: intervention)

      expect(row).not_to be_valid
    end
  end

  describe 'cleanup' do
    it 'drops the organization row when the intervention leaves the organization' do
      organization = create(:organization)
      intervention.update!(organization: organization)
      create(:folder_intervention, folder: create(:folder, :organization_folder, organization: organization), intervention: intervention)

      intervention.update!(organization: nil)

      expect(intervention.folder_interventions.organizational.exists?).to be false
    end

    it 'keeps the intervention when its folder is deleted' do
      folder = create(:folder, user: user)
      create(:folder_intervention, folder: folder, intervention: intervention)

      folder.destroy!

      expect(Intervention.exists?(intervention.id)).to be true
    end
  end
end
