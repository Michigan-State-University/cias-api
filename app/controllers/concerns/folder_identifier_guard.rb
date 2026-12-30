# frozen_string_literal: true

module FolderIdentifierGuard
  extend ActiveSupport::Concern

  private

  def malformed_uuid?(value)
    return false if value.blank?

    !value.is_a?(String) || uuid_type.cast(value).nil?
  end

  def uuid_type
    @uuid_type ||= ActiveRecord::Type.lookup(:uuid, adapter: :postgresql)
  end

  def malformed_identifiers?(values)
    values.any? { |value| malformed_uuid?(value) }
  end

  def malformed_flag?(value)
    return false if value.nil?

    !value.is_a?(String)
  end

  def render_folder_error(key)
    render json: { message: I18n.t(key) }, status: :unprocessable_content
  end

  def folder_id_filter
    params[:folder_id]
  end

  def unfiled_param
    params[:unfiled]
  end

  def unfiled_filter
    ActiveModel::Type::Boolean.new.cast(unfiled_param)
  end

  def filter_by_folder_scope(collection)
    return collection.unfiled_for(current_ability) if unfiled_filter
    return collection if folder_id_filter.blank?

    folder = Folder.accessible_by(current_ability).find_by(id: folder_id_filter)
    return collection.none if folder.nil?

    collection.filter_by_folder(folder)
  end
end
