# frozen_string_literal: true

# Verwendung eines Bildes in einem Artikel mit Reihenfolge (F1, F2, …). Ein Bild gehört zu dem Artikel, in dem es
# hochgeladen wurde (Image#article), kann aber in weiteren Artikeln derselben Ausgabe verwendet werden.
class ArticleImage < ApplicationRecord
  belongs_to :article, touch: true
  belongs_to :image

  before_validation { self.position ||= (article&.article_images&.maximum(:position) || 0) + 1 }
  validate :same_issue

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
