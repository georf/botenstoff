# frozen_string_literal: true

# Satz des Entwurf-PDFs mit Prawn (statt HTML + WeasyPrint), damit Fotos genau dort stehen, wo die Redaktion sie
# haben will, und Spalten gut gefüllt sind:
#
# - DraftLayout::Text      Absatz-HTML → Prawn-Textstücke (fett, kursiv, grün, Zeilenumbruch, Silbentrennung)
# - DraftLayout::Flow      füllt Spalten mit Absätzen und Fotos, teilt Absätze, gleicht das Ende aus
# - DraftLayout::Composer  setzt Seitengruppen und Beiträge zu Seiten zusammen (Darstellungen, Fotos, Lücken)
# - DraftLayout::Painter   zeichnet die gesetzten Seiten
#
# Gerechnet wird in mm von oben links; erst beim Zeichnen wird in Prawn-Punkte von unten links umgerechnet.
module DraftLayout
  MM = 72 / 25.4
  PAGE_WIDTH = 210.0
  PAGE_HEIGHT = 297.0
  # wie im Heft: 10 mm am Bund, 15 mm außen, Satzbreite 185 mm; oben/unten zu 80 % ans Heft angeglichen
  INNER_MARGIN = 10.0
  OUTER_MARGIN = 15.0
  TOP_MARGIN = 20.4
  FIRST_TOP_MARGIN = 12.4
  BOTTOM_MARGIN = 12.4
  TEXT_WIDTH = PAGE_WIDTH - INNER_MARGIN - OUTER_MARGIN
  BOTTOM = PAGE_HEIGHT - BOTTOM_MARGIN
  COLUMN_GAP = 5.0
  # Fließtext 9,5 pt, Zeilenabstand 4,37 mm, Absatzabstand eine Leerzeile wie im Heft
  BODY_SIZE = 9.5
  LINE_PITCH = 4.37
  PARAGRAPH_GAP = 4.2
  SMALL_SIZE = 8.5
  ARTICLE_GAP = 6.0
  GREEN = '007A38'
  TEXT_COLOR = '231F20'
  MISSING_COLOR = 'B35C00'
  # Fotos: verkleinern bis auf diesen Faktor, um eine Spalte zu füllen oder eine Seitengruppe passend zu machen
  MIN_PHOTO_SCALE = 0.8
  PHOTO_SPACE_ABOVE = 1.0
  PHOTO_SPACE_BELOW = 3.0
  # freier Platz unten in einer Spalte, der als Lücke gemeldet wird
  MIN_HOLE = 20.0

  FONT_FILES = {
    'Serif' => { normal: 'DejaVuSerifCondensed.ttf', bold: 'DejaVuSerifCondensed-Bold.ttf',
                 italic: 'DejaVuSerifCondensed-Italic.ttf', bold_italic: 'DejaVuSerifCondensed-BoldItalic.ttf' },
    'Sans' => { normal: 'DejaVuSansCondensed.ttf', bold: 'DejaVuSansCondensed-Bold.ttf',
                italic: 'DejaVuSansCondensed-Oblique.ttf', bold_italic: 'DejaVuSansCondensed-BoldOblique.ttf' },
    'Title' => { normal: 'DejaVuSerif-Bold.ttf', bold: 'DejaVuSerif-Bold.ttf' },
  }.freeze

  class Error < StandardError; end

  def self.mm(value) = value * MM

  # neues Prawn-Dokument (A4, ohne Ränder: alle Positionen absolut) mit den DejaVu-Schriften
  def self.document
    pdf = Prawn::Document.new(page_size: 'A4', margin: 0, info: { Creator: 'Botenstoff', Producer: 'Botenstoff' })
    dir = Rails.configuration.x.draft_fonts_dir.presence || '/usr/share/fonts/truetype/dejavu'
    FONT_FILES.each do |family, styles|
      files = styles.transform_values { |file| File.join(dir, file) }
      missing = files.values.reject { |file| File.exist?(file) }
      raise Error, I18n.t('draft.fonts_missing', files: missing.join(', ')) if missing.any?

      pdf.font_families.update(family => files)
    end
    pdf.font('Serif', size: BODY_SIZE)
    pdf
  end

  # linker Rand der Seite: ungerade Seiten sind rechte Seiten (Bund links)
  def self.left_margin(page) = page.odd? ? INNER_MARGIN : OUTER_MARGIN

  def self.top_margin(page) = page == 1 ? FIRST_TOP_MARGIN : TOP_MARGIN

  def self.column_width(columns, width = TEXT_WIDTH) = (width - ((columns - 1) * COLUMN_GAP)) / columns

  # Zeilenabstand in mm: 4,37 mm bei 9,5 pt, andere Größen entsprechend
  def self.pitch(size) = LINE_PITCH * size / BODY_SIZE

  # Prawn-Durchschuss (pt) für den Zeilenabstand pitch(size) in dieser Schrift
  def self.leading(pdf, font, size)
    height = nil
    pdf.font(font, size:) { height = pdf.font.height }
    mm(pitch(size)) - height
  end
end
