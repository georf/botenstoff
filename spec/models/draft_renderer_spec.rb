# frozen_string_literal: true

RSpec.describe DraftRenderer do
  let(:issue) { create(:issue, title: 'Dorfbote 03/2026', published_on: Date.new(2026, 9, 22)) }
  # ca. 1,5 Seiten Text (12–16 Absätze ergeben Seite 2–3)
  let(:long_text) do
    paragraph = "<p>#{'Ein langer Absatz über das Dorf und seine Menschen. ' * 12}</p>"
    "<h2>Liebe Bürger</h2>#{paragraph * 14}"
  end

  def article(title, page_from, html: nil, page_to: nil)
    create(:article, issue:, title:, page_from:, page_to:).tap do |article|
      create(:article_file, article:, content_html: html) if html
    end
  end

  it 'renders 16 pages and checks the planned pages' do
    article('Leitartikel', 1, html: '<h2>An unsere Leser</h2><p>Hallo</p><p><em>Wolfgang Dalk</em></p>')
    buergermeister = article('Bürgermeister', 2, html: long_text, page_to: 3)
    article('Ferienspiele', 3, html: '<h2>Ferienlaune</h2><p>Text</p>')
    article('Ohne Text', 5, page_to: 6)
    create(:image, article: buergermeister, photographer: nil)

    result = described_class.new(issue).call
    expect(result.pdf).to start_with('%PDF')
    expect(result.warnings).to contain_exactly('„Ohne Text“ hat noch keinen Text.')

    Tempfile.create(%w[entwurf .pdf]) do |file|
      file.binmode
      file.write(result.pdf)
      file.flush
      text = `pdftotext -enc UTF-8 #{file.path} -`.split("\f")
      expect(text.size).to eq(16)
      expect(text[0]).to include('Unser Dorfbote', 'Dorfbote 03/2026 | September 2026', 'An unsere Leser')
      expect(text[1]).to include('September 2026 · Seite 2', 'Liebe Bürger', 'Foto: FOTOGRAF FEHLT')
      expect(text[3]).to include('Seite 4 – noch leer')
      expect(text[5]).to include('Fortsetzung „Ohne Text“ – Text fehlt noch')
    end
  end

  it 'puts the photos of the title article into the right column' do
    leitartikel = article('Leitartikel', 1, html: "<h2>An unsere Leser</h2>#{'<p>Text über das Dorf.</p>' * 20}")
    leitartikel.update!(layout_style: 'photos_right')
    create_list(:image, 2, article: leitartikel, photographer: 'Uta')
    renderer = described_class.new(issue)
    html = Nokogiri::HTML5(renderer.html)
    expect(html.css('.photos-right .photo-column figure').size).to eq(2)
    expect(html.at_css('.photos-right .body')['class']).to include('columns-2')
    expect(html.css('.photos-right .body figure')).to be_empty
    expect(renderer.call.warnings).to be_empty
  end

  it 'interrupts the columns for photos over the whole page' do
    collage = article('Highlights', 1, html: '<h2>Highlights</h2><p>Vorher</p><p>Nachher</p>')
    create(:image, article: collage).article_images.sole.update!(size: :page, paragraph: 1, credit_style: :dark)
    html = Nokogiri::HTML5(described_class.new(issue).html)
    expect(html.css('article .body').pluck('class')).to eq(['body columns-3', 'body columns-1', 'body columns-3'])
    expect(html.css('article .body')[1].at_css('figure')['class']).to eq('size-page credit-dark')
  end

  it 'draws calendar sections with a line and finds headless calendar articles' do
    article('Kalender', 1, html: '<h2>Veranstaltungskalender</h2><p><strong>Kulturverein</strong></p><p>Konzert</p>')
      .update!(layout_style: 'sections')
    article('Kalender Feuerwehr', 1, html: '<p><strong>Freiwillige Feuerwehr</strong></p><p>Osterfeuer</p>')
      .update!(layout_style: 'sections')
    renderer = described_class.new(issue)
    html = Nokogiri::HTML5(renderer.html)
    expect(html.css('.section-label').map(&:text)).to eq(['Kulturverein', 'Freiwillige Feuerwehr'])
    expect(html.css('article h2').map(&:text)).to eq(['Veranstaltungskalender'])
    expect(renderer.call.warnings).to be_empty
  end

  it 'groups pages by page breaks and maps fit values to photo size and paragraph gap' do
    article('Lang', 2, html: '<p>Text</p>', page_to: 3)
    article('Danach', 3, html: '<p>Text</p>')
    groups = described_class.new(issue).groups
    expect(groups.map { [it.first, it.last] }.first(4)).to eq([[1, 1], [2, 3], [4, 4], [5, 5]])
    expect(groups[1].planned_pages).to eq(2)
    expect(groups.first).to be_empty

    expect(described_class::Fit.for(0.0)).to have_attributes(photo_scale: 1.0, paragraph_gap: 4.2)
    expect(described_class::Fit.for(-1.0)).to have_attributes(photo_scale: 0.8, paragraph_gap: 1.0)
    expect(described_class::Fit.for(1.0)).to have_attributes(photo_scale: 1.0, paragraph_gap: 5.5)
    css = described_class.new(issue).html(2 => -0.5)
    expect(css).to include('#gruppe-2 .body figure.size-medium img { max-height: 55.8mm; }',
                           '#gruppe-2 article:not(.layout-box):not(.layout-list) .body p { margin-bottom: 2.6mm; }')
  end

  it 'shrinks photos and paragraphs until the page fits and reports holes when it does not' do
    paragraph = "<p>#{'Ein Absatz über das Dorf und seine Menschen. ' * 6}</p>"
    fits = article('Passt knapp', 1, html: "<h2>Passt knapp</h2>#{paragraph * 15}")
    create_list(:image, 3, article: fits)
    result = described_class.new(issue).call
    expect(result.warnings).to include(a_string_matching(/\ASeite 1: Fotos auf \d+ % verkleinert/))
    expect(result.warnings.grep(/Passt auch/)).to be_empty

    fits.article_files.first.update!(content_html: "<h2>Viel zu lang</h2>#{paragraph * 40}")
    warnings = described_class.new(issue).call.warnings
    expect(warnings).to include(a_string_matching(/\ASeite 1: Passt auch mit kleineren Fotos/))
  end

  it 'warns when articles do not start on the planned page' do
    article('Kurz', 2, html: '<p>Kurz</p>', page_to: 3)
    article('Rutscht nach vorn', 3, html: '<h2>Rutscht nach vorn</h2><p>Text</p>')
    warnings = described_class.new(issue).call.warnings
    expect(warnings).to include(
      '„Rutscht nach vorn“ beginnt im Entwurf schon auf Seite 2 statt auf Seite 3: Die Seiten davor sind nicht voll.',
      'Der Entwurf hat 15 statt 16 Seiten.',
    )
  end

  it 'summarizes articles shifted by an overfull page' do
    article('Zu lang', 1, html: long_text)
    article('Zweiter', 2, html: '<h2>Zweiter</h2><p>Text</p>')
    article('Dritter', 3, html: '<h2>Dritter</h2><p>Text</p>')
    warnings = described_class.new(issue).call.warnings
    expect(warnings).to include(a_string_starting_with('„Zweiter“ beginnt im Entwurf auf Seite 3 statt auf Seite 2: ' \
                                                       'Die Seiten davor sind zu voll'),
                                'Dadurch ebenfalls um 1 Seite verschoben: „Dritter“')
  end

  it 'reports a missing WeasyPrint' do
    allow(Rails.configuration.x).to receive(:weasyprint_path).and_return('/nicht/vorhanden/weasyprint')
    expect { described_class.new(issue).call }
      .to raise_error(DraftRenderer::Error, '/nicht/vorhanden/weasyprint ist nicht installiert.')
  end
end
