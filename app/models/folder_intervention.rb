# frozen_string_literal: true

class FolderIntervention < ApplicationRecord
  has_paper_trail

  belongs_to :folder
  belongs_to :intervention
  belongs_to :user, optional: true

  before_validation :copy_scope_from_folder

  validate :organization_folder_matches_intervention

  scope :personal_for, ->(user) { where(user_id: user.id) }
  scope :organizational, -> { where(user_id: nil) }

  private

  def copy_scope_from_folder
    self.user_id = folder&.user_id
  end

  def organization_folder_matches_intervention
    return if folder.nil? || intervention.nil?
    return if folder.personal?
    return if folder.organization_id == intervention.organization_id

    errors.add(:folder, I18n.t('activerecord.errors.models.folder_intervention.attributes.folder.organization_mismatch'))
  end
end
