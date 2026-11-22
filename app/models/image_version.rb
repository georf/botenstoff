# frozen_string_literal: true

# Eine hochgeladene Datei (Version) eines Bildes. Breite und Höhe werden beim Speichern ausgelesen.
class ImageVersion < ApplicationRecord
  CONTENT_TYPES = %w[image/jpeg image/png image/tiff image/webp image/heic image/heif image/avif].freeze
  MAX_SIZE = 50.megabytes
  MIN_LONGEST_SIDE = 1000

  belongs_to :image, touch: true
  belongs_to :user
  has_one_attached :file do |attachable|
    attachable.variant :thumb, resize_to_limit: [400, 400], format: :jpeg, preprocessed: false
    attachable.variant :preview, resize_to_limit: [1600, 1600], format: :jpeg, preprocessed: false
    # für das Entwurf-PDF: reicht für eine Spalte, hält das PDF klein
    attachable.variant :draft, resize_to_limit: [1000, 1000], format: :jpeg, preprocessed: false
  end

  auto_strip_attributes :note

  validates :file, attached: { content_types: CONTENT_TYPES, max_size: MAX_SIZE }
  before_validation :read_dimensions
  validate { errors.add(:file, :not_an_image) if file.attached? && (width.nil? || height.nil?) }

  schema_validations exclude: %i[width height]

  def longest_side = [width.to_i, height.to_i].max

  def too_small? = longest_side < MIN_LONGEST_SIDE

  private

  # Liest die Maße direkt aus der hochgeladenen Datei, damit die Warnung „zu klein“ sofort feststeht
  # (die Analyse von Active Storage liefe erst später im Hintergrund).
  def read_dimensions
    change = attachment_changes['file']
    return unless change.respond_to?(:attachable)

    path = uploaded_path(change.attachable)
    return if path.blank?

    # liest nur den Dateikopf, das Bild wird dafür nicht dekodiert
    image = Vips::Image.new_from_file(path.to_s)
    self.width = image.width
    self.height = image.height
  rescue Vips::Error
    self.width = self.height = nil
  end

  def uploaded_path(attachable)
    case attachable
    when ActionDispatch::Http::UploadedFile, Rack::Test::UploadedFile then attachable.path
    when Hash then attachable[:io].try(:path)
    end
  end
end
