# frozen_string_literal: true

# Ein Artikel, aufbereitet für den Entwurf: Überschrift, Fließtext-Blöcke und Fotos an ihrer Position.
# Fotos ohne festgelegte Position (ArticleImage#paragraph) werden gleichmäßig im Text verteilt.
class DraftArticle
  Figure = Data.define(:path, :photographer, :size)
  Block = Data.define(:html, :author)
  MAX_AUTHOR_LENGTH = 80

  attr_reader :article

  # image_paths: { image_id => lokaler Pfad der Bilddatei für den Entwurf }
  def initialize(article, image_paths: {})
    @article = article
    @image_paths = image_paths
  end

  def html = article.latest_article_file&.content_html

  def heading = ArticleText.heading(html) || article.title

  delegate :columns, :layout_style, to: :article

  def text? = html.present?

  # Fließtext und Fotos in Reihenfolge: Block oder Figure
  def items
    blocks = text_blocks
    figures_by_position = figures_after_paragraph(blocks.size, blocks.count { !it.author })
    items = figures_by_position.fetch(0, [])
    blocks.each_with_index do |block, index|
      items += [block, *figures_by_position.fetch(index + 1, [])]
    end
    items
  end

  private

  def text_blocks
    nodes = ArticleText.body_blocks(html)
    nodes.each_with_index.map do |node, index|
      Block.new(html: node.to_html, author: index == nodes.size - 1 && author?(node))
    end
  end

  # letzter Absatz ist die Autorzeile, wenn er kurz und ganz kursiv ist
  def author?(node)
    text = node.text.squish
    italic = node.css('em, i').map { |em| em.text.squish }.join(' ').squish
    node.name == 'p' && text.present? && text.length <= MAX_AUTHOR_LENGTH && text == italic
  end

  # { Absatznummer (0 = vor dem ersten Absatz) => [Figure, …] }
  # automatisch verteilte Fotos nur im Fließtext, nicht hinter der Autorzeile
  def figures_after_paragraph(paragraph_count, text_count)
    usages = article.article_images.select { |usage| @image_paths.key?(usage.image_id) }
    automatic = usages.reject(&:paragraph)
    result = Hash.new { |hash, key| hash[key] = [] }
    usages.each do |usage|
      position = usage.paragraph || automatic_position(automatic.index(usage), automatic.size, text_count)
      result[position.clamp(0, paragraph_count)].push(figure(usage))
    end
    result
  end

  # gleichmäßig verteilt, nie vor dem ersten Absatz
  def automatic_position(index, count, paragraph_count)
    return 0 if paragraph_count.zero?

    [((index + 1) * paragraph_count.to_f / (count + 1)).floor, 1].max
  end

  def figure(usage)
    Figure.new(path: @image_paths.fetch(usage.image_id), photographer: usage.image.photographer, size: usage.size)
  end
end
