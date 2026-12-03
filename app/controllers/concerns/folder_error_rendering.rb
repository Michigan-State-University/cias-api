# frozen_string_literal: true

module FolderErrorRendering
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::InvalidForeignKey do
      render json: { message: I18n.t('folders.errors.missing_record') }, status: :unprocessable_content
    end
  end
end
