# frozen_string_literal: true

# Schreibt das HTML eines Artikeltextes (ArticleText) als Word-Datei (docx) im Stil der bisherigen Zulieferungen:
# Überschrift grün, fett, kursiv, zentriert; Fließtext Blocksatz, markierter Text (mark) grün; Rubrik und
# Zwischenüberschrift fett linksbündig; Unterschrift (siehe ArticleText.signature_size) kursiv rechtsbündig;
# Foto-Platzhalter für die Druckerei nach dem Absatz des Fließtextes, hinter dem das Foto im Entwurf steht
# (paragraph wie ArticleImage#paragraph: 0 = vor dem ersten Absatz, ohne Angabe am Ende).
#   photos = [{ filename: 'Seite03_Beitrag2_F1_Ferienspiele.jpg', photographer: 'Uta Facklam', credit_dark: false,
#               paragraph: 2 }]
#   ArticleText::Docx.new(html, photos:).to_s # => Binärdaten der docx
class ArticleText::Docx
  HEADING_COLOR = '538135'
  PLACEHOLDER_COLOR = 'FF0000'
  BODY_FONT = 'DejaVu Serif Condensed'
  HEADING_FONT = 'DejaVu Sans Condensed'
  BODY_SIZE = 19 # halbe Punkte: 9,5 pt
  HEADING_SIZE = 32
  PLACEHOLDER_SIZE = 20

  Run = Data.define(:text, :bold, :italic, :color, :size, :break) do
    def self.text(text, bold: false, italic: false, color: nil, size: nil)
      new(text:, bold:, italic:, color:, size:, break: false)
    end

    def self.line_break = new(text: '', bold: false, italic: false, color: nil, size: nil, break: true)
  end
  Paragraph = Data.define(:runs, :align, :heading)

  def initialize(html, photos: [])
    @fragment = Nokogiri::HTML5.fragment(html.to_s)
    ArticleText.separate_signature(@fragment)
    @photos = photos
  end

  def to_s
    buffer = Zip::OutputStream.write_buffer do |zip|
      {
        '[Content_Types].xml' => content_types_xml,
        '_rels/.rels' => rels_xml,
        'word/_rels/document.xml.rels' => document_rels_xml,
        'word/document.xml' => document_xml,
        'word/styles.xml' => styles_xml,
      }.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    end
    buffer.string
  end

  def paragraphs
    @paragraphs ||= begin
      list = text_paragraphs
      mark_signature(list)
      insert_placeholders(list)
    end
  end

  # XML eines Textstücks (auch für DraftDocx)
  def run_xml(run, heading:)
    return '<w:r><w:br/></w:r>' if run.break

    properties = +''
    font = heading ? HEADING_FONT : BODY_FONT
    properties << %(<w:rFonts w:ascii="#{font}" w:hAnsi="#{font}" w:cs="#{font}"/>)
    properties << '<w:b/>' if run.bold
    properties << '<w:i/>' if run.italic
    properties << %(<w:color w:val="#{run.color}"/>) if run.color
    size = run.size || BODY_SIZE
    properties << %(<w:sz w:val="#{size}"/><w:szCs w:val="#{size}"/>)
    text = run.text.encode(xml: :text)
    %(<w:r><w:rPr>#{properties}</w:rPr><w:t xml:space="preserve">#{text}</w:t></w:r>)
  end

  private

  def text_paragraphs
    @body_positions = []
    body_count = 0
    @fragment.children.flat_map do |node|
      next [] unless node.element?

      # Nummer des Absatzes im Fließtext wie in ArticleText.body_blocks (ohne Überschrift und leere Absätze)
      body_count += 1 if node.name != 'h2' && node.text.strip.present?
      node_paragraphs(node).reject { |paragraph| blank?(paragraph) }
                           .each { @body_positions.push(body_count) }
    end
  end

  def blank?(paragraph) = paragraph.runs.all? { |run| run.text.strip.empty? && !run.break }

  def node_paragraphs(node)
    case node.name
    when 'h2' then [Paragraph.new(runs: [heading_run(node.text.squish)], align: 'center', heading: true)]
    when ArticleText::LABEL_TAG, ArticleText::SUBHEADING_TAG
      [Paragraph.new(runs: runs_for(node, bold: true), align: 'left', heading: false)]
    when ArticleText::SIGNATURE_TAG
      [Paragraph.new(runs: runs_for(node, italic: true), align: 'right', heading: false)]
    when 'ul', 'ol' then list_paragraphs(node)
    else [Paragraph.new(runs: runs_for(node), align: 'both', heading: false)]
    end
  end

  def list_paragraphs(list)
    list.css('> li').each_with_index.map do |item, index|
      bullet = list.name == 'ol' ? "#{index + 1}. " : '• '
      Paragraph.new(runs: [Run.text(bullet), *runs_for(item)], align: 'left', heading: false)
    end
  end

  def runs_for(node, bold: false, italic: false, color: nil)
    node.children.flat_map do |child|
      if child.text?
        child.text.empty? ? [] : [Run.text(child.text.gsub(/\s+/, ' '), bold:, italic:, color:)]
      elsif child.name == 'br'
        [Run.line_break]
      elsif child.element?
        runs_for(child, bold: bold || %w[strong b].include?(child.name),
                        italic: italic || %w[em i].include?(child.name),
                        color: child.name == 'mark' ? HEADING_COLOR : color)
      else
        []
      end
    end
  end

  def heading_run(text) = Run.text(text, bold: true, italic: true, color: HEADING_COLOR, size: HEADING_SIZE)

  # Unterschrift am Ende rechtsbündig (leere Absätze sind in list schon aussortiert, wie in signature_size)
  def mark_signature(list)
    nodes = @fragment.children.select { |node| node.element? && node.text.strip.present? }
    count = ArticleText.signature_size(nodes)
    return if count.zero? || count > list.size

    ((list.size - count)...list.size).each { |index| list[index] = list[index].with(align: 'right') }
  end

  # Platzhalter vor den ersten Absatz, der nach der Position des Fotos kommt; ohne Position ans Ende
  def insert_placeholders(list)
    before = @photos.zip(placeholder_paragraphs).group_by do |photo, _placeholder|
      (photo[:paragraph] && @body_positions.index { |position| position > photo[:paragraph] }) || list.size
    end
    placeholders = ->(index) { before.fetch(index, []).map(&:last) }
    list.each_with_index.flat_map { |paragraph, index| [*placeholders[index], paragraph] } + placeholders[list.size]
  end

  def placeholder_paragraphs
    @photos.map do |photo|
      photographer = photo[:photographer].presence || 'FOTOGRAF FEHLT'
      # helle Fotos: Nachweis weiß auf dunklem Hintergrund (im Entwurf am Foto eingestellt)
      note = "bitte auf dem Foto #{'auf dunklem Hintergrund ' if photo[:credit_dark]}notieren: "
      runs = [
        Run.text('[hier bitte folgendes Foto einfügen (Position siehe Entwurf):', bold: true, size: PLACEHOLDER_SIZE),
        Run.line_break,
        Run.text("„#{File.basename(photo[:filename], '.*')}“ ", bold: true, size: PLACEHOLDER_SIZE),
        Run.text(note, bold: true, color: PLACEHOLDER_COLOR, size: PLACEHOLDER_SIZE),
        Run.text("Foto: #{photographer}", bold: true, italic: true, color: PLACEHOLDER_COLOR, size: PLACEHOLDER_SIZE),
        Run.text(']', bold: true, size: PLACEHOLDER_SIZE),
      ]
      Paragraph.new(runs:, align: 'left', heading: false)
    end
  end

  def document_xml
    body = paragraphs.map { |paragraph| paragraph_xml(paragraph) }.join
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>#{body}
      <w:sectPr><w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="708" w:footer="708" w:gutter="0"/>
      </w:sectPr></w:body></w:document>
    XML
  end

  def paragraph_xml(paragraph)
    runs = paragraph.runs.map { |run| run_xml(run, heading: paragraph.heading) }.join
    "<w:p><w:pPr><w:jc w:val=\"#{paragraph.align}\"/></w:pPr>#{runs}</w:p>"
  end

  def styles_xml
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:docDefaults><w:rPrDefault><w:rPr>
      <w:rFonts w:ascii="#{BODY_FONT}" w:hAnsi="#{BODY_FONT}" w:cs="#{BODY_FONT}"/>
      <w:sz w:val="#{BODY_SIZE}"/><w:szCs w:val="#{BODY_SIZE}"/><w:lang w:val="de-DE"/>
      </w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="160" w:line="259" w:lineRule="auto"/>
      </w:pPr></w:pPrDefault></w:docDefaults>
      <w:style w:type="paragraph" w:default="1" w:styleId="Standard"><w:name w:val="Normal"/></w:style>
      </w:styles>
    XML
  end

  def content_types_xml
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
      <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
      <Default Extension="xml" ContentType="application/xml"/>
      <Override PartName="/word/document.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
      <Override PartName="/word/styles.xml"
       ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
      </Types>
    XML
  end

  def document_rels_xml
    <<~XML.delete("\n")
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles"
       Target="styles.xml"/>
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
