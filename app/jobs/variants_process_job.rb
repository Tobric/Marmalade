# Processes Active Storage image variants off the request (Solid Queue in production).
class VariantsProcessJob < ApplicationJob
  queue_as :default

  def perform(blob_id:)
    blob = ActiveStorage::Blob.find_by(id: blob_id)
    return unless blob

    Images::Variants.process!(blob)
  end
end
