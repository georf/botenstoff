# frozen_string_literal: true

# Verwendung eines Bildes in einem Artikel mit Reihenfolge (F1, F2, …). Ein Bild gehört zu dem Artikel, in dem es
# hochgeladen wurde (Image#article), kann aber in weiteren Artikeln derselben Ausgabe verwendet werden.
class ArticleImage < ApplicationRecord
  # page: über alle Spalten, so groß wie die Seite unter der Überschrift (z. B. Collage auf der letzten Seite)
  enum :size, { small: 'small', medium: 'medium', large: 'large', page: 'page' }, prefix: :size, validate: true
  # Fotonachweis im Bild: weiße Schrift (Standard) oder weiß auf dunklem Hintergrund (für helle Stellen im Foto)
  enum :credit_style, { white: 'white', dark: 'dark' }, prefix: :credit, validate: true
  # Platzierung im Entwurf: genau nach dem Absatz (paragraph) oder am Anfang/Ende der Spalte, in der er steht
  enum :placement, { here: 'here', top: 'top', bottom: 'bottom' }, prefix: :placement, validate: true

  belongs_to :article, touch: true
  belongs_to :image

  # used: false = Bild bleibt im Artikel, kommt aber nicht in Entwurf, Vorschau und Zulieferung an die Druckerei
  scope :used, -> { where(used: true) }

  before_validation { self.position ||= (article&.article_images&.maximum(:position) || 0) + 1 }
  validate :same_issue
  validates :paragraph, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  schema_validations

  def borrowed? = image.article_id != article_id

  def move(direction)
    siblings = article.article_images.to_a
    index = siblings.index(self)
    target = direction.to_s == 'up' ? index - 1 : index + 1
    return if index.nil? || target.negative? || target >= siblings.size

    siblings[index], siblings[target] = siblings[target], siblings[index]
    transaction do
      siblings.each_with_index { |article_image, position| article_image.update_column(:position, position + 1) }
    end
  end

  private

  def same_issue
    return if article.nil? || image.nil? || image.article.issue_id == article.issue_id

    errors.add(:image, :other_issue)
  end
end
