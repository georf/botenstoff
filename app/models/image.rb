# frozen_string_literal: true

# Ein Bild zu einem Artikel. Die eigentlichen Dateien sind die Versionen (ImageVersion).
class Image < ApplicationRecord
  belongs_to :article, touch: true
  belongs_to :created_by, class_name: 'User'
  has_many :image_versions, -> { order(created_at: :desc, id: :desc) }, dependent: :restrict_with_error,
                                                                        inverse_of: :image
  has_many :article_images, dependent: :restrict_with_error

  # nur für das Formular „Neues Bild“ (die Datei gehört zur ersten Version)
  attr_accessor :file

  auto_strip_attributes :photographer, :caption

  schema_validations

  # im eigenen Artikel als letztes Bild einreihen
  after_create { article.article_images.create!(image: self) }

  def latest_version = image_versions.first

  # Probleme verhindern das Speichern nicht, werden aber deutlich angezeigt.
  def problems
    list = []
    list.push(:photographer_missing) if photographer.blank?
    list.push(:too_small) if latest_version&.too_small?
    list
  end

  def problems? = problems.any?

  def to_s = caption.presence || latest_version&.file&.filename.to_s
end
