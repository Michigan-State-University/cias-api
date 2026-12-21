# frozen_string_literal: true

class V1::Interventions::FoldersController < V1Controller
  include FolderErrorRendering
  include FolderIdentifierGuard

  SCOPES = %w[personal organization].freeze

  def update
    return render_folder_error('folders.errors.malformed_id') if malformed_identifiers?(identifiers)

    authorize! :read, intervention_load

    return render_folder_error('folders.interventions.missing_folder_id') if folder_params[:folder_id].blank?

    authorize! :update, folder_load

    return render_folder_error('folders.interventions.invisible_to_owner') unless folder_owner_sees_intervention?

    V1::Folders::MoveIntervention.call(intervention_load, folder_load)

    render json: membership_response
  end

  def destroy
    return render_folder_error('folders.errors.malformed_id') if malformed_identifiers?(identifiers)

    authorize! :read, intervention_load

    if folder_params[:folder_id].blank? && SCOPES.exclude?(scope_param)
      return render json: { message: I18n.t('folders.interventions.unknown_scope', scopes: SCOPES.join(', ')) },
                    status: :unprocessable_content
    end

    authorize_scope!
    removed_rows.each { |row| authorize! :update, row.folder }
    FolderIntervention.transaction { removed_rows.each(&:destroy!) }

    render json: membership_response
  end

  private

  def authorize_scope!
    return if folder_params[:folder_id].present?
    return unless scope_param == 'organization'

    authorize! :update, Folder.new(organization_id: intervention_load.organization_id)
  end

  def identifiers
    [params[:intervention_id], params[:folder_id]]
  end

  def folder_owner_sees_intervention?
    return true unless folder_load.personal?
    return true if folder_load.user_id == current_v1_user.id

    Intervention.accessible_by(Ability.new(folder_load.user)).exists?(intervention_load.id)
  end

  def intervention_load
    @intervention_load ||= intervention_scope.find(params[:intervention_id])
  end

  def intervention_scope
    scope = Intervention.accessible_by(current_ability)

    action_name == 'destroy' ? scope : scope.only_visible
  end

  def folder_load
    @folder_load ||= Folder.accessible_by(current_ability).find(folder_params[:folder_id])
  end

  def folder_params
    params.permit(:folder_id)
  end

  def scope_param
    params.permit(:scope)[:scope]
  end

  def removed_rows
    @removed_rows ||= rows_to_remove.to_a
  end

  def rows_to_remove
    scope = intervention_load.folder_interventions

    return scope.where(folder_id: folder_load.id) if folder_params[:folder_id].present?

    scope_param == 'personal' ? scope.personal_for(current_v1_user) : scope.organizational
  end

  def membership_response
    { intervention_folders: V1::Folders::InterventionFoldersMap.call([intervention_load], current_v1_user, current_ability) }
  end
end
