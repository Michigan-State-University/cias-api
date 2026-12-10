# frozen_string_literal: true

class V1::AnswerSerializer < V1Serializer
  attributes :type, :decrypted_body, :question_id, :next_session_id

  attribute :participant_uploads, if: proc { |record| record.is_a?(Answer::FileUpload) } do |object|
    object.participant_uploads.map do |upload|
      { id: upload.id, scan_status: upload.scan_status,
        deletion_reason: (upload.deletion_reason if upload.removed_by_scanner?) }
    end
  end
end
