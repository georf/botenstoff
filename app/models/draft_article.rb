# frozen_string_literal: true

# Ein Artikel, aufbereitet für den Entwurf: Überschrift, Fließtext-Blöcke und Fotos an ihrer Position.
# Fotos ohne festgelegte Position (ArticleImage#paragraph) werden gleichmäßig im Text verteilt.
class DraftArticle
  Figure = Data.define(:path, :photographer, :size, :credit_style, :placement) do
    # über alle Spalten und so groß wie die Seite
    def page? = size == 'page'
  end
  # label: Rubrik („Kulturverein“), steht über alle Spalten mit Strich darunter
  Block = Data.define(:html, :author, :label) do
    def initialize(html:, author:, label: false) = super

    def text = Nokogiri::HTML5.fragment(html).text.squish

    # Zwischenüberschrift: bleibt im Entwurf beim nächsten Absatz
    def subheading? = html.start_with?("<#{ArticleText::SUBHEADING_TAG}>")
  end
  # Satzbreite des Entwurfs wie im Heft (A4, 10 mm am Bund, 15 mm außen) und Spaltenabstand in mm
  TEXT_WIDTH_MM = 185
  COLUMN_GAP_MM = 5
  # maximale Fotohöhe je Größe in mm (Entwurf-PDF und Word-Datei)
  PHOTO_HEIGHTS = { 'small' => 40, 'medium' => 62, 'large' => 95, 'page' => 242 }.freeze
  # Fotospalte auf Seite 1 schmaler als die Textspalten: in allen Ausgaben 2024–2026 ca. 42 mm zu 67 mm
  PHOTO_COLUMN_RATIO = 0.62

  attr_reader :article

  # image_paths: { image_id => lokaler Pfad der Bilddatei für den Entwurf }
  # html: noch nicht gespeicherter Text (Vorschau beim Bearbeiten) statt der aktuellen Fassung
  def initialize(article, image_paths: {}, html: nil)
    @article = article
    @image_paths = image_paths
    @html = html
  end

  def html = @html || article.latest_article_file&.content_html

  # Überschrift aus dem Text, sonst der Titel des Artikels. Im Kalender ohne eigene Überschrift keine (der Artikel
  # ist dann nur eine weitere Rubrik unter der Überschrift des Kalenders).
  def heading
    ArticleText.heading(html) || (article.title unless sections? && text?)
  end

  # Text, an dem der Beitrag im fertigen PDF wiedergefunden wird (Seitenprüfung)
  def anchor_text = heading || text_blocks.first&.text || article.title

  def sections? = article.layout_sections?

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
    usages.map { |usage| figure(usage) }
  end

  # items in Gruppen für die Spalten: Fotos über die ganze Seite und Rubriken stehen allein, der Text davor und
  # danach läuft jeweils in eigenen Spalten
  def item_groups
    items.slice_when { |before, after| full_width?(before) || full_width?(after) }.to_a
  end

  def page_figure?(item) = item.is_a?(Figure) && item.page?

  def label?(item) = item.is_a?(Block) && item.label

  def full_width?(item) = page_figure?(item) || label?(item)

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

  # Absatznummer im Fließtext (0 = vor dem ersten Absatz), nach dem das Foto im Entwurf steht, je übergebener
  # Verwendung (ArticleImage) in gleicher Reihenfolge – für die Foto-Platzhalter in der Zulieferung
  def photo_positions(article_images)
    blocks = text_blocks
    positions(article_images, blocks.size, blocks.count { !it.author })
  end

  private

  # verwendete Fotos mit Datei in Reihenfolge (article_images ist vorgeladen, deshalb in Ruby gefiltert)
  def usages = article.article_images.select { |usage| usage.used? && @image_paths.key?(usage.image_id) }

  def text_blocks
    nodes = ArticleText.body_blocks(html)
    first_author = nodes.size - ArticleText.signature_size(nodes)
    # ältere Kalendertexte ohne Absatzformate: Rubriken raten
    guess_labels = sections? && !ArticleText.heading_formats?(nodes)
    nodes.each_with_index.map do |node, index|
      label = node.name == ArticleText::LABEL_TAG || (guess_labels && ArticleText.label_candidate?(node))
      Block.new(html: node.to_html, author: index >= first_author, label:)
    end
  end

  # { Absatznummer (0 = vor dem ersten Absatz) => [Figure, …] }
  # automatisch verteilte Fotos nur im Fließtext, nicht hinter der Autorzeile
  def figures_after_paragraph(paragraph_count, text_count)
    result = Hash.new { |hash, key| hash[key] = [] }
    usages.zip(positions(usages, paragraph_count, text_count)) do |usage, position|
      result[position].push(figure(usage))
    end
    result
  end

  # Absatznummer je Foto (0 = vor dem ersten Absatz), in Reihenfolge von article_images
  def positions(article_images, paragraph_count, text_count)
    automatic = article_images.reject(&:paragraph)
    article_images.map do |usage|
      position = usage.paragraph || automatic_position(automatic.index(usage), automatic.size, text_count)
      position.clamp(0, paragraph_count)
    end
  end

  # gleichmäßig verteilt, nie vor dem ersten Absatz
  def automatic_position(index, count, paragraph_count)
    return 0 if paragraph_count.zero?

    [((index + 1) * paragraph_count.to_f / (count + 1)).floor, 1].max
  end

  def figure(usage)
    Figure.new(path: @image_paths.fetch(usage.image_id), photographer: usage.image.photographer, size: usage.size,
               credit_style: usage.credit_style, placement: usage.placement)
  end
end
