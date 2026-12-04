# frozen_string_literal: true

RSpec.describe PrintDelivery do
  let(:issue) { create(:issue, title: 'Dorfbote 03/2026') }
  let(:buergermeister) do
    create(:article, issue:, title: 'Liebe Bürger', page_from: 2, page_to: 3, short_name: 'Bürgermeister')
  end
  let(:ferien) { create(:article, issue:, title: 'Ferienlaune', page_from: 3) }
  let(:delivery) { described_class.new(issue) }

  before do
    create(:article_file, article: buergermeister, content_html: '<h2>Liebe Bürger</h2><p>Text</p>')
    create(:article_file, article: ferien, content_html: '<p>Ferien</p>')
    create(:image, article: ferien, photographer: 'Uta Facklam')
    create(:image, article: ferien, photographer: nil, file_name: 'klein.jpg')
    create(:article, issue:, title: 'Noch offen')
  end

  it 'names files like the printing house' do
    expect(delivery.entries.map(&:prefix)).to eq(%w[Seite02_Beitrag1 Seite03_Beitrag2])
    expect(delivery.entries.map(&:text_filename))
      .to eq(%w[Seite02_Beitrag1_T1_Bürgermeister.docx Seite03_Beitrag2_T1_Ferienlaune.docx])
    expect(delivery.entries.last.photos.map(&:filename))
      .to eq(%w[Seite03_Beitrag2_F1_Ferienlaune.jpg Seite03_Beitrag2_F2_Ferienlaune.jpg])
    expect(delivery.folder_name).to eq('Dorfbote_03_2026')
  end

  it 'leaves out unused images and numbers only the used ones' do
    ferien.article_images.first.update!(used: false)
    photos = described_class.new(issue).entries.last.photos
    expect(photos.map(&:filename)).to eq(%w[Seite03_Beitrag2_F1_Ferienlaune.jpg])
    expect(photos.map { it.version.file.filename.to_s }).to eq(%w[klein.jpg])
    expect(ferien.reload.used_images.size).to eq(1)
  end

  it 'puts the photo placeholders where the photos are in the draft' do
    ferien.latest_article_file.update!(content_html: '<p>Eins</p><p>Zwei</p><p>Drei</p><p><em>Uta</em></p>')
    ferien.article_images.first.update!(paragraph: 2)
    entry = described_class.new(issue).entries.last
    xml = nil
    Zip::File.open_buffer(StringIO.new(delivery.docx_for(entry))) { xml = it.read('word/document.xml') }
    texts = Nokogiri::XML(xml.force_encoding('UTF-8')).remove_namespaces!.xpath('//p')
    texts = texts.map { it.text[/„(\S+)“/, 1] || it.text }
    # F1 nach dem 2. Absatz, F2 automatisch verteilt (Mitte des Fließtextes, nicht hinter der Unterschrift)
    expect(texts).to eq(%w[Eins Seite03_Beitrag2_F2_Ferienlaune Zwei Seite03_Beitrag2_F1_Ferienlaune
                           Drei Uta])
  end

  it 'collects warnings' do
    expect(delivery.warnings).to include('Noch leere Seiten: 1, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 und 16',
                                         '„Noch offen“ ist nicht im Seitenplan und wird nicht mitgeliefert.')
    expect(delivery.entries.last.warnings).to eq(
      ['Seite03_Beitrag2_F2_Ferienlaune.jpg: Fotograf fehlt',
       'Seite03_Beitrag2_F2_Ferienlaune.jpg: Bild ist zu klein (längste Seite unter 1000 Pixel)'],
    )
    expect(delivery.warnings_count).to eq(4)
  end

  it 'warns about missing and unconverted texts' do
    create(:article, issue:, title: 'Ohne Text', page_from: 4)
    pending = create(:article, issue:, title: 'Nicht umgewandelt', page_from: 5)
    create(:article_file, article: pending)
    entries = delivery.entries.index_by { it.article.title }
    expect(entries['Ohne Text'].warnings).to eq(['Es wurde noch kein Text hochgeladen.'])
    expect(entries['Ohne Text'].text_filename).to be_nil
    expect(entries['Nicht umgewandelt'].warnings)
      .to eq(['Der Text der neuesten Fassung konnte nicht übernommen werden.'])
  end

  it 'writes the zip with texts, photos and checklist' do
    Tempfile.create(%w[delivery .zip]) do |file|
      delivery.write_zip(file.path)
      names = Zip::File.open(file.path) { |zip| zip.entries.map { it.name.dup.force_encoding('UTF-8') } }
      expect(names).to eq(%w[
                            Dorfbote_03_2026/Seite02_Beitrag1_T1_Bürgermeister.docx
                            Dorfbote_03_2026/Seite03_Beitrag2_T1_Ferienlaune.docx
                            Dorfbote_03_2026/Seite03_Beitrag2_F1_Ferienlaune.jpg
                            Dorfbote_03_2026/Seite03_Beitrag2_F2_Ferienlaune.jpg
                            Dorfbote_03_2026/Checkliste.txt
                          ])
      Zip::File.open(file.path) do |zip|
        expect(zip.read('Dorfbote_03_2026/Seite03_Beitrag2_F1_Ferienlaune.jpg').b)
          .to eq(file_fixture('gross.jpg').binread.b)
        checklist = zip.read('Dorfbote_03_2026/Checkliste.txt').force_encoding('UTF-8')
        expect(checklist).to include('Seite 3', 'Fortsetzung: Liebe Bürger (von Seite 2)', 'Beitrag 2: Ferienlaune',
                                     'Seite03_Beitrag2_F1_Ferienlaune.jpg (Foto: Uta Facklam, 1200 × 800 px)',
                                     'Foto: FOTOGRAF FEHLT')
      end
    end
  end
end
