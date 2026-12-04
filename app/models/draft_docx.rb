# frozen_string_literal: true

# Der Entwurf einer Ausgabe als Word-Datei (docx), aus denselben Daten wie das Entwurf-PDF (DraftRenderer#pages):
# Seitenumbrüche nach dem Seitenplan, je Beitrag die Überschrift über die ganze Breite und der Fließtext in Spalten
# (eigene Abschnitte), Fotos an ihrer Position, Unterschrift rechtsbündig, Kästen mit grünem Rahmen.
# Anders als im PDF ist alles in Word weiter bearbeitbar (Text, Spalten, Fotos verschieben oder skalieren).
#   DraftDocx.new(issue).to_s # => Binärdaten der docx
class DraftDocx
  GREEN = '007A38'
  TEXT_COLOR = '231F20'
  MISSING_COLOR = 'B35C00'
  HEADING_FONT = ArticleText::Docx::HEADING_FONT
  # A4 in Twips (1/20 pt)
  PAGE_WIDTH = 11_906
  PAGE_HEIGHT = 16_838
  # seitlich wie im Heft: 10 mm am Bund, 15 mm außen (gespiegelte Ränder, Seite 1 ist eine rechte Seite)
  MARGIN_INNER = 567
  MARGIN_OUTER = 850
  # Ränder oben/unten und Zeilenabstand zu 80 % an das gedruckte Heft angeglichen (wie im Entwurf-PDF):
  # 20,4 / 12,4 mm und 4,37 mm (Heft: 22,6 / 12,2 mm und 4,44 mm); Zeilenabstand als Mindestwert, damit Absätze
  # mit Fotos wachsen
  MARGIN_TOP = 1157
  MARGIN_BOTTOM = 703
  LINE_HEIGHT = 248
  TEXT_WIDTH = PAGE_WIDTH - MARGIN_INNER - MARGIN_OUTER
  COLUMN_GAP = 283 # 5 mm
  EMU_PER_TWIP = 635
  TWIPS_PER_MM = 1440 / 25.4
  # Absatzabstand: eine Leerzeile wie im Heft (wie im Entwurf-PDF)
  PARAGRAPH_GAP = (DraftLayout::PARAGRAPH_GAP * TWIPS_PER_MM).round
  EMU_PER_MM = 36_000
  # maximale Fotohöhe je Größe in mm (wie im PDF)
  MAX_HEIGHTS = DraftArticle::PHOTO_HEIGHTS
  NAMESPACES = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ' \
               'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" ' \
               'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" ' \
               'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" ' \
               'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"'

  # widths: Spaltenbreiten in Twips, wenn die Spalten nicht gleich breit sind (Seite 1, „Fotos rechts“)
  Section = Data.define(:paragraphs, :columns, :new_page, :widths) do
    def initialize(paragraphs:, columns:, new_page:, widths: nil) = super
  end
  Media = Data.define(:rel_id, :name, :path)

  attr_reader :issue, :renderer

  def initialize(issue, renderer: DraftRenderer.new(issue))
    @issue = issue
    @renderer = renderer
    @media = {}
    @drawing_id = 0
  end

  def to_s
    body = document_xml
    buffer = Zip::OutputStream.write_buffer do |zip|
      parts(body).each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    end
    buffer.string
  end

  def filename = "Entwurf_#{issue.title.gsub(/[^[:alnum:]]+/, '_').delete_suffix('_')}.docx"

  def sections
    @sections ||= balance_columns([masthead] + renderer.pages.flat_map { |page| page_sections(page) })
  end

  private

  def parts(body)
    files = {
      '[Content_Types].xml' => content_types_xml,
      '_rels/.rels' => rels_xml,
      'word/_rels/document.xml.rels' => document_rels_xml,
      'word/document.xml' => body,
      'word/styles.xml' => styles_xml,
      'word/settings.xml' => settings_xml,
      'word/header1.xml' => header_xml,
    }
    @media.each_value { |media| files["word/media/#{media.name}"] = File.binread(media.path) }
    files
  end

  def masthead
    paragraphs = [
      paragraph([text_run('Unser Dorfbote', bold: true, color: GREEN, size: 68)], spacing_after: 0),
      paragraph([text_run(I18n.t('draft.subtitle'), size: 18), tab_run,
                 text_run([issue.title, issue.month_label].compact.join(' | '), size: 18)],
                tabs: [TEXT_WIDTH], border_bottom: true, spacing_after: 200),
    ]
    Section.new(paragraphs:, columns: 1, new_page: false)
  end

  # Word verteilt Text gleichmäßig auf die Spalten nur vor einem fortlaufenden Abschnittswechsel, vor einem
  # Seitenwechsel (und am Dokumentende) füllt es sonst erst die erste Spalte. Daher dort ein leerer Abschnitt.
  def balance_columns(list)
    result = list.each_cons(2).flat_map do |section, following|
      following.new_page && section.columns > 1 ? [section, empty_section] : [section]
    end
    result.push(list.last)
    result.last.columns > 1 ? result.push(empty_section) : result
  end

  def empty_section = Section.new(paragraphs: [], columns: 1, new_page: false)

  def page_sections(page)
    if page[:empty]
      text = I18n.t('draft.empty_page', number: page[:number])
      empty = paragraph([text_run(text, italic: true, color: '9A9A9A', size: 28)], align: 'center')
      return [Section.new(paragraphs: [empty], columns: 1, new_page: page[:number] > 1)]
    end

    page[:articles].each_with_index.flat_map do |draft_article, index|
      new_page = index.zero? && !page[:continued] && page[:number] > 1
      article_sections(draft_article, new_page)
    end
  end

  def article_sections(draft_article, new_page)
    box = %w[box list].include?(draft_article.layout_style)
    border = draft_article.layout_style == 'box'
    widths = photos_right_widths(draft_article) if photos_right?(draft_article)
    columns = widths&.size || draft_article.columns
    sections = if full_width_items?(draft_article)
                 full_width_sections(draft_article, columns, box:, border:)
               else
                 body = body_paragraphs(draft_article, box:, border:)
                 [Section.new(paragraphs: body, columns:, new_page: false, widths:)]
               end
    if draft_article.heading
      sections.unshift(Section.new(paragraphs: [heading_paragraph(draft_article.heading, box:, border:)], columns: 1,
                                   new_page: false))
    end
    # ohne Überschrift (Kalender-Rubrik) beginnt der erste Textabschnitt die neue Seite
    sections[0] = sections.first.with(new_page:)
    sections
  end

  def full_width_items?(draft_article)
    draft_article.text? && !photos_right?(draft_article) && draft_article.items.any? { draft_article.full_width?(it) }
  end

  # Fotos über die ganze Seite und Kalender-Rubriken stehen in einem eigenen einspaltigen Abschnitt, der Text davor
  # und danach in Spalten
  def full_width_sections(draft_article, columns, box:, border:)
    draft_article.item_groups.map do |group|
      if draft_article.label?(group.first)
        Section.new(paragraphs: label_paragraphs(group.first.text), columns: 1, new_page: false)
      elsif draft_article.page_figure?(group.first)
        Section.new(paragraphs: figure_paragraphs(group.first, TEXT_WIDTH, border:), columns: 1, new_page: false)
      else
        Section.new(paragraphs: items_paragraphs(group, draft_article.columns, box:, border:), columns:,
                    new_page: false)
      end
    end
  end

  # Rubrik im Veranstaltungskalender: fett mit Strich darunter über die ganze Breite
  def label_paragraphs(text)
    [paragraph([text_run(text, bold: true, font: HEADING_FONT)], align: 'left', border_bottom: true,
                                                                 border_color: TEXT_COLOR, keep_next: true,
                                                                 spacing_after: 120)]
  end

  def heading_paragraph(text, box:, border:)
    if box
      paragraph([text_run(text, bold: true, size: 20, font: HEADING_FONT)], align: 'left', border:, keep_next: true)
    else
      paragraph([text_run(text, bold: true, italic: true, color: GREEN, size: 32, font: HEADING_FONT)],
                align: 'center', keep_next: true)
    end
  end

  def photos_right?(draft_article) = draft_article.photos_right? && draft_article.text?

  # Textspalten gleich breit, die Fotospalte bekommt den Rest (schmaler, siehe DraftArticle::PHOTO_COLUMN_RATIO)
  def photos_right_widths(draft_article)
    text = (draft_article.photos_right_widths.first * TWIPS_PER_MM).round
    count = draft_article.text_columns
    ([text] * count) + [TEXT_WIDTH - (count * (text + COLUMN_GAP))]
  end

  def body_paragraphs(draft_article, box:, border:)
    return missing_paragraphs(draft_article) unless draft_article.text?
    return photos_right_paragraphs(draft_article) if photos_right?(draft_article)

    items_paragraphs(draft_article.items, draft_article.columns, box:, border:)
  end

  def items_paragraphs(items, columns, box:, border:)
    items.flat_map do |item|
      if item.is_a?(DraftArticle::Figure)
        figure_paragraphs(item, column_width(columns), border:)
      else
        block_paragraphs(item, box:, border:)
      end
    end
  end

  # Leitartikel Seite 1: Text in den ersten Spalten, nach einem Spaltenumbruch die Fotos in der letzten
  def photos_right_paragraphs(draft_article)
    width = photos_right_widths(draft_article).last
    text = draft_article.blocks.flat_map { |block| block_paragraphs(block, box: false, border: false) }
    photos = draft_article.figures.each_with_index.flat_map do |figure, index|
      figure_paragraphs(figure, width, border: false, column_break: index.zero?)
    end
    text + photos
  end

  def missing_paragraphs(draft_article)
    missing = [paragraph([text_run(I18n.t('draft.text_missing'), italic: true, color: MISSING_COLOR)],
                         align: 'center')]
    article = draft_article.article
    missing + Array.new(article.last_page - article.page_from) do
      text = I18n.t('draft.text_missing_continued', title: draft_article.heading)
      paragraph([text_run(text, italic: true, color: MISSING_COLOR)], align: 'center', page_break_before: true)
    end
  end

  # ein Absatz oder eine Liste des Fließtextes; Formatierung wie in der Word-Datei für die Druckerei
  def block_paragraphs(block, box:, border:)
    docx = ArticleText::Docx.new(block.html)
    docx.paragraphs.map do |source|
      align = if block.author then 'right'
              elsif box || source.align == 'left' then 'left'
              else 'both'
              end
      runs = source.runs.map { |run| box ? run.with(size: 17) : run }
      runs_xml = runs.map { |run| docx.run_xml(run, heading: false) }.join
      paragraph_xml(runs_xml, align:, border:, spacing_after: box ? 0 : 100, keep_next: block.subheading?)
    end
  end

  # max_width: Breite der Spalte in Twips
  def figure_paragraphs(figure, max_width, border:, column_break: false)
    path = figure.path.delete_prefix('file://')
    width, height = image_size(path, max_width, figure.size)
    photographer = figure.photographer.presence || I18n.t('draft.photographer_missing')
    drawing = drawing_xml(media_for(path), width, height)
    drawing = "<w:r><w:br w:type=\"column\"/></w:r>#{drawing}" if column_break
    [
      paragraph_xml(drawing, align: 'center', keep_next: true, border:, spacing_after: 0),
      paragraph([text_run(I18n.t('draft.photo', photographer:), italic: true, size: 12, font: HEADING_FONT)],
                align: 'left', border:, spacing_after: 120),
    ]
  end

  # Breite und Höhe in EMU: höchstens Spaltenbreite und die maximale Höhe der Größe, Seitenverhältnis bleibt
  def image_size(path, max_width_twips, size)
    image = Vips::Image.new_from_file(path)
    max_width = max_width_twips * EMU_PER_TWIP
    max_height = MAX_HEIGHTS.fetch(size.to_s, MAX_HEIGHTS['medium']) * EMU_PER_MM
    scale = [max_width.to_f / image.width, max_height.to_f / image.height].min
    [(image.width * scale).round, (image.height * scale).round]
  end

  def column_width(columns) = (TEXT_WIDTH - ((columns - 1) * COLUMN_GAP)) / columns

  # dasselbe Foto (z. B. Titelfoto aus einem anderen Beitrag) wird nur einmal eingebettet
  def media_for(path)
    @media[path] ||= Media.new(rel_id: "rIdImage#{@media.size + 1}",
                               name: "bild#{@media.size + 1}#{File.extname(path).downcase.presence || '.jpg'}", path:)
  end

  def drawing_xml(media, width, height)
    @drawing_id += 1
    id = @drawing_id
    '<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">' \
      "<wp:extent cx=\"#{width}\" cy=\"#{height}\"/><wp:docPr id=\"#{id}\" name=\"Bild #{id}\"/>" \
      '<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>' \
      '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic>' \
      "<pic:nvPicPr><pic:cNvPr id=\"#{id}\" name=\"#{media.name}\"/><pic:cNvPicPr/></pic:nvPicPr>" \
      "<pic:blipFill><a:blip r:embed=\"#{media.rel_id}\"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>" \
      "<pic:spPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"#{width}\" cy=\"#{height}\"/></a:xfrm>" \
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>' \
      '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>'
  end

  def text_run(text, bold: false, italic: false, color: nil, size: nil, font: nil)
    properties = +''
    properties << %(<w:rFonts w:ascii="#{font}" w:hAnsi="#{font}" w:cs="#{font}"/>) if font
    properties << '<w:b/>' if bold
    properties << '<w:i/>' if italic
    properties << %(<w:color w:val="#{color}"/>) if color
    properties << %(<w:sz w:val="#{size}"/><w:szCs w:val="#{size}"/>) if size
    %(<w:r><w:rPr>#{properties}</w:rPr><w:t xml:space="preserve">#{text.encode(xml: :text)}</w:t></w:r>)
  end

  def tab_run = '<w:r><w:tab/></w:r>'

  def paragraph(runs, **) = paragraph_xml(runs.join, **)

  def paragraph_xml(runs_xml, align: 'both', border: false, border_bottom: false, border_color: GREEN,
                    keep_next: false, page_break_before: false, spacing_after: PARAGRAPH_GAP, tabs: [])
    properties = +''
    properties << '<w:keepNext/>' if keep_next
    properties << '<w:pageBreakBefore/>' if page_break_before
    properties << border_xml(all: border, color: border_color) if border || border_bottom
    properties << "<w:tabs>#{tabs.map { |pos| %(<w:tab w:val="right" w:pos="#{pos}"/>) }.join}</w:tabs>" if tabs.any?
    properties << %(<w:spacing w:after="#{spacing_after}"/>)
    properties << %(<w:jc w:val="#{align}"/>)
    "<w:p><w:pPr>#{properties}</w:pPr>#{runs_xml}</w:p>"
  end

  # Rahmen für Kästen (aufeinanderfolgende Absätze mit gleichem Rahmen fasst Word zu einem Kasten zusammen)
  def border_xml(all:, color: GREEN)
    sides = all ? %w[top left bottom right] : %w[bottom]
    lines = sides.map { |side| %(<w:#{side} w:val="single" w:sz="8" w:space="4" w:color="#{color}"/>) }
    "<w:pBdr>#{lines.join}</w:pBdr>"
  end

  # Ein Abschnitt endet mit einem leeren Absatz, der seine Eigenschaften trägt (Spalten, Beginn auf neuer Seite).
  # Die Eigenschaften des letzten Abschnitts stehen am Ende des Dokuments.
  def document_xml
    body = sections.each_with_index.map do |section, index|
      xml = section.paragraphs.join
      next xml if index == sections.size - 1

      break_xml = section_xml(section, index)
      %(#{xml}<w:p><w:pPr><w:spacing w:after="0" w:line="20" w:lineRule="exact"/>#{break_xml}</w:pPr></w:p>)
    end.join
    %(<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:document #{NAMESPACES}><w:body>#{body}) +
      "#{section_xml(sections.last, sections.size - 1)}</w:body></w:document>"
  end

  def section_xml(section, index)
    type = section.new_page ? 'nextPage' : 'continuous'
    header = index.zero? ? '<w:headerReference w:type="default" r:id="rIdHeader"/>' : ''
    title_page = index.zero? ? '<w:titlePg/>' : ''
    "<w:sectPr>#{header}<w:type w:val=\"#{type}\"/>" \
      "<w:pgSz w:w=\"#{PAGE_WIDTH}\" w:h=\"#{PAGE_HEIGHT}\"/>" \
      "<w:pgMar w:top=\"#{MARGIN_TOP}\" w:right=\"#{MARGIN_OUTER}\" w:bottom=\"#{MARGIN_BOTTOM}\" " \
      "w:left=\"#{MARGIN_INNER}\" " \
      'w:header="397" w:footer="397" w:gutter="0"/>' \
      "#{columns_xml(section)}#{title_page}</w:sectPr>"
  end

  def columns_xml(section)
    return %(<w:cols w:num="#{section.columns}" w:space="#{COLUMN_GAP}"/>) unless section.widths

    columns = section.widths.map { |width| %(<w:col w:w="#{width}" w:space="#{COLUMN_GAP}"/>) }
    %(<w:cols w:num="#{section.widths.size}" w:space="#{COLUMN_GAP}" w:equalWidth="0">#{columns.join}</w:cols>)
  end

  # Kopfzeile ab Seite 2 (Seite 1 hat den Titel): „Unser Dorfbote“ links, Monat und Seitenzahl rechts
  def header_xml
    right = "#{[issue.month_label, 'Seite'].compact.join(' · ')} "
    page_field = '<w:r><w:fldChar w:fldCharType="begin"/></w:r>' \
                 '<w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>' \
                 '<w:r><w:fldChar w:fldCharType="separate"/></w:r>' \
                 "#{header_run('1')}<w:r><w:fldChar w:fldCharType=\"end\"/></w:r>"
    paragraph = paragraph_xml("#{header_run('Unser Dorfbote')}#{tab_run}#{header_run(right)}#{page_field}",
                              align: 'left', tabs: [TEXT_WIDTH], spacing_after: 0)
    %(<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:hdr #{NAMESPACES}>#{paragraph}</w:hdr>)
  end

  def header_run(text) = text_run(text, italic: true, color: GREEN, size: 15, font: HEADING_FONT)

  def styles_xml
    font = ArticleText::Docx::BODY_FONT
    size = ArticleText::Docx::BODY_SIZE
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:docDefaults><w:rPrDefault><w:rPr>
      <w:rFonts w:ascii="#{font}" w:hAnsi="#{font}" w:cs="#{font}"/>
      <w:color w:val="231F20"/><w:sz w:val="#{size}"/><w:szCs w:val="#{size}"/><w:lang w:val="de-DE"/>
      </w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:widowControl/><w:spacing w:after="#{PARAGRAPH_GAP}" w:line="#{LINE_HEIGHT}"
       w:lineRule="atLeast"/></w:pPr></w:pPrDefault></w:docDefaults>
      <w:style w:type="paragraph" w:default="1" w:styleId="Standard"><w:name w:val="Normal"/></w:style>
      </w:styles>
    XML
  end

  # automatische Silbentrennung wie im PDF; Zeilen vor einem Zeilenumbruch im Blocksatz nicht auseinanderziehen;
  # Kompatibilitätsmodus Word 2013+ (sonst öffnet Word die Datei im „Kompatibilitätsmodus“)
  def settings_xml
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:mirrorMargins/><w:defaultTabStop w:val="708"/><w:autoHyphenation/><w:compat><w:doNotExpandShiftReturn/>
      <w:compatSetting w:name="compatibilityMode" w:uri="http://schemas.microsoft.com/office/word" w:val="15"/>
      </w:compat>
      </w:settings>
    XML
  end

  def content_types_xml
    extensions = @media.each_value.map { |media| File.extname(media.name).delete_prefix('.') }.uniq
    defaults = extensions.map do |extension|
      type = extension == 'png' ? 'image/png' : 'image/jpeg'
      %(<Default Extension="#{extension}" ContentType="#{type}"/>)
    end
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
      <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
      <Default Extension="xml" ContentType="application/xml"/>#{defaults.join}
      <Override PartName="/word/document.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
      <Override PartName="/word/styles.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
      <Override PartName="/word/settings.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>
      <Override PartName="/word/header1.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>
      </Types>
    XML
  end

  def document_rels_xml
    base = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    images = @media.each_value.map do |media|
      %(<Relationship Id="#{media.rel_id}" Type="#{base}/image" Target="media/#{media.name}"/>)
    end
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
      <Relationship Id="rIdStyles" Type="#{base}/styles" Target="styles.xml"/>
      <Relationship Id="rIdSettings" Type="#{base}/settings" Target="settings.xml"/>
      <Relationship Id="rIdHeader" Type="#{base}/header" Target="header1.xml"/>#{images.join}
      </Relationships>
    XML
  end

  def rels_xml
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
      <Relationship Id="rId1"
       Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument"
       Target="word/document.xml"/>
      </Relationships>
    XML
  end
end
