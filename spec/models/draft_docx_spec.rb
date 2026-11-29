# frozen_string_literal: true

RSpec.describe DraftDocx do
  let(:issue) { create(:issue, title: 'Dorfbote 03/2026', published_on: Date.new(2026, 9, 22)) }

  def article(title, page_from, html: nil, page_to: nil, **)
    create(:article, issue:, title:, page_from:, page_to:, **).tap do |article|
      create(:article_file, article:, content_html: html) if html
    end
  end

  def entries(data)
    Zip::InputStream.open(StringIO.new(data)) do |zip|
      result = {}
      while (entry = zip.get_next_entry)
        result[entry.name] = zip.read.force_encoding(Encoding::UTF_8)
      end
      result
    end
  end

  it 'builds sections with columns and page breaks, embeds photos once and LibreOffice can read it' do
    leitartikel = article('Leitartikel', 1, html: '<h2>An unsere Leser</h2><p>Hallo <mark>grün</mark></p>' \
                                                  '<p><em>Ihr Bürgermeister</em></p><p><em>H.-P. Stuhr</em></p>')
    image = create(:image, article: leitartikel, photographer: 'Uta')
    kalender = article('Kalender', 3, html: '<p>Termine</p>', columns: 2, layout_style: 'box')
    ArticleImage.create!(article: kalender, image:)
    article('Ohne Text', 5)

    docx = described_class.new(issue)
    data = docx.to_s
    expect(docx.filename).to eq('Entwurf_Dorfbote_03_2026.docx')
    # Kopf, je Beitrag Überschrift + Text, leere Seiten 2 und 4; vor Seitenwechseln ein leerer Abschnitt (Ausgleich)
    expect(docx.sections.map { [it.columns, it.new_page, it.paragraphs.size] }).to eq(
      [[1, false, 2], [1, false, 1], [3, false, 5], [1, false, 0], [1, true, 1], [1, true, 1], [2, false, 3],
       [1, false, 0], [1, true, 1], [1, true, 1], [3, false, 1], [1, false, 0], *(6..16).map { [1, true, 1] }],
    )

    files = entries(data)
    expect(files.keys.grep(%r{word/media/})).to eq(['word/media/bild1.jpg'])
    xml = files['word/document.xml']
    expect(xml.scan('r:embed="rIdImage1"').size).to eq(2)
    expect(xml).to include('<w:cols w:num="2"', '<w:type w:val="nextPage"/>', 'w:color="007A38"', 'Foto: Uta')
    expect(files['word/header1.xml']).to include('September 2026 · Seite', ' PAGE ')

    leitartikel.update!(layout_style: 'photos_right')
    xml = entries(described_class.new(issue).to_s)['word/document.xml']
    expect(xml).to include('<w:br w:type="column"/>', '<w:cols w:num="3" w:space="283" w:equalWidth="0">')
    widths = xml.scan(/<w:col w:w="(\d+)"/).flatten.map(&:to_i)
    expect(widths).to eq([3787, 3787, 2349])
    expect(widths.sum + (2 * 283)).to eq(DraftDocx::TEXT_WIDTH)

    image.article_images.find_by(article: leitartikel).update!(size: :page, paragraph: 1)
    leitartikel.update!(layout_style: 'normal')
    sections = described_class.new(issue.reload).sections
    expect(sections[1..4].map { [it.columns, it.paragraphs.size] }).to eq([[1, 1], [3, 1], [1, 2], [3, 2]])

    kalender.update!(layout_style: 'sections')
    kalender.article_files.first.update!(content_html: '<p><strong>Kulturverein</strong></p><p>Konzert</p>')
    xml = entries(described_class.new(issue.reload).to_s)['word/document.xml']
    expect(xml).to include('<w:bottom w:val="single" w:sz="8" w:space="4" w:color="231F20"/>')
    expect(xml).not_to include('>Kalender<')

    Tempfile.create(%w[entwurf .docx]) do |file|
      file.binmode
      file.write(data)
      file.flush
      html = ArticleText.convert(file.path, extension: '.docx')
      expect(html).to include('Hallo <mark>grün</mark>', 'Termine', 'Seite 2 – noch leer', 'Text fehlt noch')
    end
  end
end
