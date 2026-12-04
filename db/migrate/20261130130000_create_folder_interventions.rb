# frozen_string_literal: true

class CreateFolderInterventions < ActiveRecord::Migration[8.1]
  def change
    create_table :folder_interventions, id: :uuid, default: 'uuid_generate_v4()' do |t|
      t.references :folder, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: true
      t.references :intervention, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: true
      t.references :user, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.timestamps
    end

    add_index :folder_interventions, %i[intervention_id user_id], unique: true, where: 'user_id IS NOT NULL',
                                                                  name: 'index_folder_interventions_one_personal_per_user'
    add_index :folder_interventions, %i[intervention_id], unique: true, where: 'user_id IS NULL',
                                                          name: 'index_folder_interventions_one_per_organization'
  end
end
