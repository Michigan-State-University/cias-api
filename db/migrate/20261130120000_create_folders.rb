# frozen_string_literal: true

class CreateFolders < ActiveRecord::Migration[8.1]
  NIL_UUID = "'00000000-0000-0000-0000-000000000000'::uuid"

  def change
    create_table :folders, id: :uuid, default: 'uuid_generate_v4()' do |t|
      t.string :name, null: false
      t.references :user, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :organization, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :parent, type: :uuid, foreign_key: { to_table: :folders, on_delete: :cascade }, index: true
      t.timestamps
    end

    add_index :folders,
              "user_id, COALESCE(parent_id, #{NIL_UUID}), lower(name)",
              unique: true,
              where: 'user_id IS NOT NULL',
              name: 'index_folders_on_user_id_and_parent_and_lower_name'
    add_index :folders,
              "organization_id, COALESCE(parent_id, #{NIL_UUID}), lower(name)",
              unique: true,
              where: 'organization_id IS NOT NULL',
              name: 'index_folders_on_organization_id_and_parent_and_lower_name'

    add_check_constraint :folders, 'num_nonnulls(user_id, organization_id) = 1', name: 'folders_exactly_one_owner'
    add_check_constraint :folders, 'parent_id IS NULL OR parent_id <> id', name: 'folders_parent_is_not_self'
  end
end
