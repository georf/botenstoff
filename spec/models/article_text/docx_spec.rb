# frozen_string_literal: true

RSpec.describe ArticleText::Docx do
  let(:html) do
    '<h2>Laternenumzug</h2><p>Am <strong>Freitag</strong> zogen <em>alle</em> los &amp; sangen.<br>Neue Zeile</p>' \
      '<ul><li>Eins</li></ul><ol><li>Zwei</li></ol><p><em>Erika Mustermann</em></p>'
  end

  def document_xml(data)
    Zip::InputStream.open(StringIO.new(data)) do |zip|
      while (entry = zip.get_next_entry)
        return zip.read if entry.name == 'word/document.xml'
      end
    end
  end

  it 'builds paragraphs with heading, author and photo placeholders' do
    docx = described_class.new(html, photos: [{ filename: 'Seite03_Beitrag2_F1_Laterne.jpg', photographer: 'Max' },
                                              { filename: 'Seite03_Beitrag2_F2_Laterne.png', photographer: nil }])
    paragraphs = docx.paragraphs
    expect(paragraphs.map(&:align)).to eq(%w[center both left left right left left])
    expect(paragraphs.first.runs.first).to have_attributes(text: 'Laternenumzug', bold: true, italic: true)
    expect(paragraphs[1].runs.map { [it.text, it.bold, it.italic] }).to eq(
      [['Am ', false, false], ['Freitag', true, false], [' zogen ', false, false], ['alle', false, true],
       [' los & sangen.', false, false], ['', false, false], ['Neue Zeile', false, false]],
    )
    expect(paragraphs[2].runs.map(&:text).join).to eq('• Eins')
    expect(paragraphs[3].runs.map(&:text).join).to eq('1. Zwei')
    expect(paragraphs[5].runs.map(&:text).join).to eq(
      '[hier bitte folgendes Foto einfügen (Position siehe Entwurf):„Seite03_Beitrag2_F1_Laterne“ ' \
      'bitte auf dem Foto notieren: Foto: Max]',
    )
    expect(paragraphs[6].runs.map(&:text).join).to include('Foto: FOTOGRAF FEHLT')
  end

  it 'puts placeholders after the paragraph where the photo is in the draft' do
    photos = [{ filename: 'F1.jpg', photographer: 'Max', paragraph: 0 },
              { filename: 'F2.jpg', photographer: 'Max', paragraph: 2 },
              { filename: 'F3.jpg', photographer: 'Max', paragraph: 2 },
              { filename: 'F4.jpg', photographer: 'Max', paragraph: 9 }]
    texts = described_class.new(html, photos:).paragraphs.map { it.runs.map(&:text).join }
    expect(texts.map { it[/„(F\d)“/, 1] || it[0, 8] })
      .to eq(['Laternen', 'F1', 'Am Freit', '• Eins', 'F2', 'F3', '1. Zwei', 'Erika Mu', 'F4'])
  end

  it 'writes a docx that LibreOffice can read again' do
    xml = document_xml(described_class.new(html).to_s)
    expect(xml).to include('<w:jc w:val="center"/>', 'los &amp; sangen.', '<w:br/>')

    Tempfile.create(%w[test .docx]) do |file|
      file.binmode
      file.write(described_class.new(html).to_s)
      file.flush
      back = ArticleText.convert(file.path, extension: '.docx')
      expect(back).to start_with('<h2>Laternenumzug</h2>')
      expect(back).to include('<strong>Freitag</strong>', '<address>Erika Mustermann</address>')
    end
  end

  it 'writes green text in the heading color and LibreOffice reads it back as green' do
    docx = described_class.new('<p>Hallo <mark>grüne</mark> Welt</p>')
    expect(docx.paragraphs.first.runs.map { [it.text, it.color] })
      .to eq([['Hallo ', nil], ['grüne', '538135'], [' Welt', nil]])

    Tempfile.create(%w[test .docx]) do |file|
      file.binmode
      file.write(docx.to_s)
      file.flush
      expect(ArticleText.convert(file.path, extension: '.docx')).to include('Hallo <mark>grüne</mark> Welt')
    end
  end

  it 'asks for a dark background behind the photo credit' do
    photos = [{ filename: 'Seite16_Beitrag1_F1_Collage.jpg', photographer: 'Archiv', credit_dark: true }]
    expect(described_class.new('<p>Text</p>', photos:).paragraphs.last.runs.map(&:text).join)
      .to include('bitte auf dem Foto auf dunklem Hintergrund notieren: Foto: Archiv')
  end

  it 'aligns signatures with several lines or after a line break right' do
    paragraphs = described_class.new('<p>Text</p><p><em>Ihr Bürgermeister</em></p><p><em>Hans-Peter Stuhr</em></p>')
                                .paragraphs
    expect(paragraphs.map(&:align)).to eq(%w[both right right])

    paragraphs = described_class.new('<p>Text<br><br><em>Wolfgang Dalk</em></p>').paragraphs
    expect(paragraphs.map { |paragraph| [paragraph.runs.map(&:text).join, paragraph.align] })
      .to eq([%w[Text both], ['Wolfgang Dalk', 'right']])
  end

  it 'writes the paragraph formats' do
    paragraphs = described_class.new('<h3>Senioren</h3><h4>Januar</h4><p>Termin</p><address>Ilka</address>').paragraphs
    expect(paragraphs.map { |paragraph| [paragraph.runs.first.bold, paragraph.runs.first.italic, paragraph.align] })
      .to eq([[true, false, 'left'], [true, false, 'left'], [false, false, 'both'], [false, true, 'right']])
  end

  it 'does not treat long or upright last paragraphs as author' do
    expect(described_class.new('<p>Text</p><p>Normaler Schluss</p>').paragraphs.last.align).to eq('both')
  end
end
