# frozen_string_literal: true

class V1::Folders::InterventionFoldersMap
  def self.call(interventions, user, ability)
    new(interventions, user, ability).call
  end

  def initialize(interventions, user, ability)
    @intervention_ids = interventions.map(&:id)
    @user = user
    @ability = ability
  end

  def call
    return {} if intervention_ids.empty?

    intervention_ids.index_with do |intervention_id|
      rows = rows_by_intervention[intervention_id].to_a

      {
        personal: personal_row(rows)&.folder_id,
        organization: rows.find { |row| row.user_id.nil? }&.folder_id
      }
    end
  end

  private

  attr_reader :intervention_ids, :user, :ability

  def personal_row(rows)
    rows.find { |row| row.user_id == user.id } || rows.find { |row| row.user_id.present? }
  end

  def rows_by_intervention
    @rows_by_intervention ||= FolderIntervention.where(intervention_id: intervention_ids)
                                                .where(folder_id: Folder.accessible_by(ability).select(:id))
                                                .order(:created_at, :id)
                                                .group_by(&:intervention_id)
  end
end
