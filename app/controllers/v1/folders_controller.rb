# frozen_string_literal: true

class V1::FoldersController < V1Controller
  include FolderErrorRendering
  include FolderIdentifierGuard

  rescue_from ActiveRecord::RecordNotUnique do
    render json: { message: I18n.t('activerecord.errors.models.folder.attributes.name.taken') },
           status: :unprocessable_content
  end

  def index
    authorize! :read, Folder

    return render_folder_error('folders.errors.malformed_id') if malformed_uuid?(organization_id_filter)

    folders = folders_scope.includes(:organization, :user).ordered
    folders = folders.where(organization_id: organization_id_filter) if organization_id_filter.present?

    render json: serialized_hash(folders, 'Folder', params: serializer_params(folders))
      .merge({ organizations: organizations_meta })
      .to_json
  end

  def create
    return render_folder_error('folders.errors.malformed_id') if malformed_identifiers?(create_identifiers)
    return render_folder_error('folders.errors.ambiguous_owner') if ambiguous_owner?

    authorize_parent!

    folder = Folder.new(name: folder_params[:name], parent: parent_folder, **owner_attributes)
    authorize! :create, folder

    Folder.transaction do
      Folder.lock_owner(folder.user_id, folder.organization_id)
      parent_folder&.reload
      folder.save!
    end

    render json: serialized_hash(folder, 'Folder', params: serializer_params([folder])).to_json, status: :created
  end

  def update
    return render_folder_error('folders.errors.malformed_id') if malformed_identifiers?(update_identifiers)
    return render_folder_error('folders.errors.nothing_to_update') if update_params.empty?

    authorize! :update, folder_load
    authorize_parent!

    folder_load.name = update_params[:name] if update_params.key?(:name)

    if update_params.key?(:parent_id)
      V1::Folders::MoveFolder.call(folder_load, parent_folder)
    else
      folder_load.save!
    end

    render json: serialized_hash(folder_load, 'Folder', params: serializer_params([folder_load])).to_json
  end

  def destroy
    return render_folder_error('folders.errors.malformed_id') if malformed_uuid?(params[:id])

    authorize! :destroy, folder_load

    Folder.transaction do
      Folder.lock_owner(folder_load.user_id, folder_load.organization_id)
      folder_load.destroy!
    end

    head :no_content
  end

  private

  def ambiguous_owner?
    folder_params[:organization_id].present? && folder_params[:user_id].present?
  end

  def create_identifiers
    folder_params.values_at(:parent_id, :organization_id, :user_id)
  end

  def update_identifiers
    [params[:id], update_params[:parent_id]]
  end

  def folders_scope
    @folders_scope ||= Folder.accessible_by(current_ability)
  end

  def folder_load
    @folder_load ||= folders_scope.find(params[:id])
  end

  def folder_params
    params.expect(folder: %i[name organization_id parent_id user_id])
  end

  def update_params
    return @update_params if defined?(@update_params)

    raw = params[:folder]
    @update_params = raw.is_a?(ActionController::Parameters) ? raw.permit(:name, :parent_id) : ActionController::Parameters.new.permit!
  end

  def owner_attributes
    return parent_folder.owner_attributes if parent_folder
    return { organization_id: folder_params[:organization_id] } if folder_params[:organization_id].present?

    { user_id: folder_params[:user_id].presence || current_v1_user.id }
  end

  def parent_id_param
    @parent_id_param ||= (action_name == 'create' ? folder_params : update_params)[:parent_id]
  end

  def parent_folder
    return @parent_folder if defined?(@parent_folder)

    @parent_folder = parent_id_param.presence && folders_scope.find(parent_id_param)
  end

  def authorize_parent!
    authorize! :update, parent_folder if parent_folder
  end

  def organization_id_filter
    params[:organization_id]
  end

  def serializer_params(folders)
    {
      manageable_folder_ids: folders.select { |folder| can?(:manage, folder) }.map(&:id),
      interventions_counts: interventions_counts(folders)
    }
  end

  def interventions_counts(folders)
    FolderIntervention.where(folder_id: folders.map(&:id))
                      .where(intervention_id: Intervention.accessible_by(current_ability).only_visible.select(:id))
                      .group(:folder_id).count
  end

  def organizations_meta
    Organization.accessible_by(current_ability).map do |organization|
      {
        id: organization.id,
        name: organization.name,
        can_create_folders: can?(:create, Folder.new(organization_id: organization.id))
      }
    end
  end
end
