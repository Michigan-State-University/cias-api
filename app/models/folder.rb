# frozen_string_literal: true

class Folder < ApplicationRecord
  include SanitizationHelper

  MAX_DEPTH = 5
  NAME_MAX_LENGTH = 255
  UUID_FORMAT = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  has_paper_trail

  belongs_to :user, optional: true, inverse_of: :folders
  belongs_to :organization, optional: true
  belongs_to :parent, class_name: 'Folder', optional: true, inverse_of: :children
  has_many :children, class_name: 'Folder', foreign_key: :parent_id, dependent: :destroy, inverse_of: :parent
  has_many :folder_interventions, dependent: :destroy

  before_validation :sanitize_and_escape_name, if: :will_save_change_to_name?

  validates :name, presence: true
  validates :user, presence: { message: :required }, if: :user_id?
  validates :organization, presence: { message: :required }, if: :organization_id?
  validate :name_within_limit
  validate :exactly_one_owner
  validate :parent_has_same_owner
  validate :parent_is_not_self_or_descendant
  validate :name_unique_in_scope
  validate :depth_within_limit, if: -> { new_record? || will_save_change_to_parent_id? }

  scope :ordered, -> { order(Arel.sql('lower(name) ASC')) }
  scope :roots, -> { where(parent_id: nil) }

  def self.lock_owner(user_id, organization_id)
    where(user_id: user_id, organization_id: organization_id).order(:id).lock('FOR NO KEY UPDATE').pluck(:id)
  end

  def personal?
    user_id.present?
  end

  def scope_name
    personal? ? 'personal' : 'organization'
  end

  def owner_attributes
    { user_id: user_id, organization_id: organization_id }
  end

  def ancestor_ids
    ids = []
    node = parent

    while node && ids.exclude?(node.id)
      ids << node.id
      node = node.parent
    end

    ids
  end

  def subtree_depth
    depth = 0
    ids = [id]
    frontier = [id]

    while frontier.any?
      frontier = self.class.where(parent_id: frontier).where.not(id: ids).pluck(:id)
      ids.concat(frontier)
      depth += 1 if frontier.any?
    end

    depth
  end

  private

  def sanitize_and_escape_name
    return if @escaped_name == name

    raw_name = name.to_s.strip
    @raw_name_length = raw_name.length
    self.name = sanitize_string(raw_name)
    @escaped_name = name
  end

  def name_within_limit
    return if @raw_name_length.nil? || @raw_name_length <= NAME_MAX_LENGTH

    errors.add(:name, :too_long, count: NAME_MAX_LENGTH)
  end

  def exactly_one_owner
    return if [user_id, organization_id].one?(&:present?)

    errors.add(:base, I18n.t('activerecord.errors.models.folder.attributes.base.exactly_one_owner'))
  end

  def parent_has_same_owner
    return if parent.nil?
    return if parent.owner_attributes == owner_attributes

    errors.add(:parent, I18n.t('activerecord.errors.models.folder.attributes.parent.different_owner'))
  end

  def parent_is_not_self_or_descendant
    return if parent.nil? || id.nil?
    return if parent_id != id && ancestor_ids.exclude?(id)

    errors.add(:parent, I18n.t('activerecord.errors.models.folder.attributes.parent.cycle'))
  end

  def depth_within_limit
    return if parent.nil?
    return if parent.ancestor_ids.size + 1 + (persisted? ? subtree_depth : 0) < MAX_DEPTH

    errors.add(:parent, I18n.t('activerecord.errors.models.folder.attributes.parent.too_deep', max_depth: MAX_DEPTH))
  end

  def name_unique_in_scope
    return if name.blank?
    return if [user_id, organization_id].count(&:present?) != 1

    duplicates = self.class.where(user_id: user_id, organization_id: organization_id, parent_id: parent_id)
                     .where('lower(name) = ?', name.downcase)
    duplicates = duplicates.where.not(id: id) if persisted?

    errors.add(:name, :taken) if duplicates.exists?
  end
end
