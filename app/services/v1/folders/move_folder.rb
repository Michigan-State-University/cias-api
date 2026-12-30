# frozen_string_literal: true

class V1::Folders::MoveFolder
  def self.call(folder, parent)
    new(folder, parent).call
  end

  def initialize(folder, parent)
    @folder = folder
    @parent = parent
  end

  def call
    Folder.transaction do
      lock_owner_folders
      ensure_folder_not_moved_elsewhere!
      parent&.reload

      folder.parent = parent
      folder.save!
    end

    folder
  end

  private

  attr_reader :folder, :parent

  def ensure_folder_not_moved_elsewhere!
    return unless folder.persisted?

    current = Folder.where(id: folder.id).pick(:id, :parent_id)
    raise ConcurrentEditException if current.nil?
    return if current.last == folder.parent_id_in_database

    raise ConcurrentEditException
  end

  def lock_owner_folders
    Folder.lock_owner(folder.user_id, folder.organization_id)
  end
end
