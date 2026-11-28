# frozen_string_literal: true

# Ein Artikel, aufbereitet für den Entwurf: Überschrift, Fließtext-Blöcke und Fotos an ihrer Position.
# Fotos ohne festgelegte Position (ArticleImage#paragraph) werden gleichmäßig im Text verteilt.
class DraftArticle
  Figure = Data.define(:path, :photographer, :size) do
    # über alle Spalten und so groß wie die Seite
    def page? = size == 'page'
  end
  Block = Data.define(:html, :author)
  # Satzspiegel des Entwurfs (A4, 14 mm Ränder) und Spaltenabstand in mm
  TEXT_WIDTH_MM = 182
  COLUMN_GAP_MM = 5
  # Fotospalte auf Seite 1 schmaler als die Textspalten: in allen Ausgaben 2024–2026 ca. 42 mm zu 67 mm
  PHOTO_COLUMN_RATIO = 0.62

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

  def photos_right? = article.layout_photos_right?

  # Spalten für den Fließtext; bei „Fotos rechts“ ist die letzte Spalte für die Fotos (mindestens 1 Textspalte)
  def text_columns = photos_right? ? [columns - 1, 1].max : columns

  # Breiten in mm bei „Fotos rechts“: [Textspalte, Fotospalte]
  def photos_right_widths
    text = (TEXT_WIDTH_MM - (text_columns * COLUMN_GAP_MM)) / (text_columns + PHOTO_COLUMN_RATIO)
    [text, text * PHOTO_COLUMN_RATIO]
  end

  # Fließtext ohne Fotos (für „Fotos rechts“)
  def blocks = text_blocks

  # alle Fotos in Reihenfolge F1, F2, … (für „Fotos rechts“)
  def figures
    article.article_images.select { |usage| @image_paths.key?(usage.image_id) }.map { |usage| figure(usage) }
  end

  # items in Gruppen für die Spalten: Fotos über die ganze Seite stehen allein, der Text davor und danach läuft
  # jeweils in eigenen Spalten
  def item_groups
    items.slice_when { |before, after| page_figure?(before) || page_figure?(after) }.to_a
  end

  def page_figure?(item) = item.is_a?(Figure) && item.page?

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
    first_author = nodes.size - ArticleText.signature_size(nodes)
    nodes.each_with_index.map do |node, index|
      Block.new(html: node.to_html, author: index >= first_author)
    end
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
