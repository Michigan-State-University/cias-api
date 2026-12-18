# frozen_string_literal: true

class V1::Folders::MoveIntervention
  def self.call(intervention, folder)
    new(intervention, folder).call
  end

  def initialize(intervention, folder)
    @intervention = intervention
    @folder = folder
  end

  def call
    Folder.transaction do
      Folder.lock_owner(folder.user_id, folder.organization_id)

      intervention.with_lock('FOR NO KEY UPDATE') do
        previous_rows.destroy_all

        FolderIntervention.create!(folder: folder, intervention: intervention)
      end
    end
  end

  private

  attr_reader :intervention, :folder

  def previous_rows
    scope = intervention.folder_interventions

    folder.personal? ? scope.personal_for(folder.user) : scope.organizational
  end
end
