# frozen_string_literal: true

class V1::FolderSerializer < V1Serializer
  attributes :id, :name, :organization_id, :parent_id, :user_id, :created_at, :updated_at

  attribute :scope, &:scope_name

  attribute :organization_name do |object|
    object.organization&.name
  end

  attribute :owner_name do |object|
    object.user&.full_name
  end

  attribute :can_manage do |object, params|
    object.id.in?(params[:manageable_folder_ids])
  end

  attribute :interventions_count do |object, params|
    params[:interventions_counts].fetch(object.id, 0)
  end
end
