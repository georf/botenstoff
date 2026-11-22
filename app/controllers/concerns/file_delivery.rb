# frozen_string_literal: true

# Liefert Dateien aus Active Storage nur an angemeldete und berechtigte Benutzer aus
# (die öffentlichen Active-Storage-Routen sind abgeschaltet, siehe config/application.rb).
module FileDelivery
  extend ActiveSupport::Concern

  protected

  def deliver_blob(blob, disposition: :attachment)
    send_file ActiveStorage::Blob.service.path_for(blob.key),
              filename: blob.filename.to_s, type: blob.content_type, disposition:
  end

  def deliver_variant(variant)
    variant = variant.processed
    send_file ActiveStorage::Blob.service.path_for(variant.key),
              filename: "#{variant.blob.filename.base}.jpg", type: 'image/jpeg', disposition: :inline
  end
end
