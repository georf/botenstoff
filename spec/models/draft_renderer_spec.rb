# frozen_string_literal: true

RSpec.describe DraftRenderer do
  let(:issue) { create(:issue, title: 'Dorfbote 03/2026', published_on: Date.new(2026, 9, 22)) }
  # ca. 1,5 Seiten Text
  let(:long_text) do
    paragraph = "<p>#{'Ein langer Absatz über das Dorf und seine Menschen. ' * 12}</p>"
    "<h2>Liebe Bürger</h2>#{paragraph * 14}"
  end

  def article(title, page_from, html: nil, page_to: nil, **)
    create(:article, issue:, title:, page_from:, page_to:, **).tap do |article|
      create(:article_file, article:, content_html: html) if html
    end
  end

  def pdf_pages(pdf)
    Tempfile.create(%w[entwurf .pdf]) do |file|
      file.binmode
      file.write(pdf)
      file.flush
      `pdftotext -enc UTF-8 #{file.path} -`.split("\f")
    end
  end

  def ops(renderer, type) = renderer.layout.flat_map { it.result.ops }.grep(type)

  it 'renders 16 pages with masthead, headers, photos, empty pages and missing texts' do
    article('Leitartikel', 1, html: '<h2>An unsere Leser</h2><p>Hallo</p><p><em>Wolfgang Dalk</em></p>')
    buergermeister = article('Bürgermeister', 2, html: long_text, page_to: 3)
    article('Ferienspiele', 3, html: '<h2>Ferienlaune</h2><p>Text</p>')
    article('Ohne Text', 5, page_to: 6)
    create(:image, article: buergermeister, photographer: nil)

    result = described_class.new(issue).call
    expect(result.pdf).to start_with('%PDF')
    expect(result.warnings).to contain_exactly('„Ohne Text“ hat noch keinen Text.')
    text = pdf_pages(result.pdf)
    expect(text.size).to eq(16)
    expect(text[0]).to include('Unser Dorfbote', 'Dorfbote 03/2026 | September 2026', 'An unsere Leser',
                               'Wolfgang Dalk')
    expect(text[1]).to include('September 2026 · Seite 2', 'Liebe Bürger', 'Foto: FOTOGRAF FEHLT')
    expect(text[2]).to include('Ferienlaune')
    expect(text[3]).to include('Seite 4 – noch leer')
    expect(text[5]).to include('Fortsetzung „Ohne Text“ – Text fehlt noch')
  end

  it 'puts the photos of the title article into the narrower right column' do
    leitartikel = article('Leitartikel', 1, html: "<h2>An unsere Leser</h2>#{'<p>Text über das Dorf.</p>' * 20}",
                                            layout_style: 'photos_right')
    create_list(:image, 2, article: leitartikel, photographer: 'Uta')
    renderer = described_class.new(issue)
    images = ops(renderer, DraftLayout::Flow::ImageOp).reject { it.credit.nil? }
    texts = ops(renderer, DraftLayout::Flow::TextOp).select { it.size == DraftLayout::BODY_SIZE }
    expect(images.size).to eq(2)
    expect(images.map(&:x).min).to be > texts.map { it.x + it.width }.max
    expect(texts.map(&:x).uniq.size).to eq(2)
    expect(renderer.call.warnings).to be_empty
  end

  it 'interrupts the columns for photos over the whole page' do
    collage = article('Highlights', 1, html: '<h2>Highlights</h2><p>Vorher</p><p>Nachher</p>')
    create(:image, article: collage).article_images.sole.update!(size: :page, paragraph: 1, credit_style: :dark)
    renderer = described_class.new(issue)
    image = ops(renderer, DraftLayout::Flow::ImageOp).find(&:credit)
    texts = ops(renderer, DraftLayout::Flow::TextOp).select { it.size == DraftLayout::BODY_SIZE }
    expect(image.credit_style).to eq('dark')
    expect(image.width).to be > 150
    expect(texts.map { it.y < image.y }).to eq([true, false])
  end

  it 'draws calendar sections with a line and no heading for headless calendar articles' do
    article('Kalender', 1, html: '<h2>Veranstaltungskalender</h2><p><strong>Kulturverein</strong></p><p>Konzert</p>',
                           layout_style: 'sections')
    article('Kalender Feuerwehr', 1, html: '<p><strong>Freiwillige Feuerwehr</strong></p><p>Osterfeuer</p>',
                                     layout_style: 'sections')
    renderer = described_class.new(issue)
    labels = ops(renderer, DraftLayout::Flow::TextOp).select { it.font == 'Sans' && it.align == :left }
    expect(labels.map { DraftLayout::Text.plain(it.fragments) }).to eq(['Kulturverein', 'Freiwillige Feuerwehr'])
    expect(ops(renderer, DraftLayout::Composer::LineOp).count { (it.width - 0.3).abs < 0.01 }).to eq(2)
    text = pdf_pages(renderer.call.pdf).first
    expect(text).to include('Veranstaltungskalender')
    expect(text).not_to include('Kalender Feuerwehr')
  end

  it 'groups pages by page breaks' do
    article('Lang', 2, html: '<p>Text</p>', page_to: 3)
    article('Danach', 3, html: '<p>Text</p>')
    groups = described_class.new(issue).groups
    expect(groups.map { [it.first, it.last] }.first(4)).to eq([[1, 1], [2, 3], [4, 4], [5, 5]])
    expect(groups[1].planned_pages).to eq(2)
    expect(groups.first).to be_empty
    expect(groups[1].label).to eq('2–3')
  end

  it 'finds the largest photo scale with which a page group fits' do
    article('Passt knapp', 1, html: '<p>Text</p>')
    renderer = described_class.new(issue)
    group = renderer.groups.first
    composer = instance_double(DraftLayout::Composer)
    allow(composer).to receive(:group) do |_group, page, scale: 1.0|
      # passt erst ab Faktor 0,9 auf eine Seite
      DraftLayout::Composer::GroupResult.new(ops: [], first_page: page, last_page: scale <= 0.9 ? page : page + 1,
                                             holes: [], starts: {})
    end
    fitted = renderer.send(:fit, composer, group, 1)
    expect(fitted.failed).to be(false)
    expect(fitted.scale).to be_within(0.01).of(0.9)
    renderer.send(:check_fit, fitted)
    expect(renderer.instance_variable_get(:@warnings))
      .to eq(['Seite 1: Fotos auf 90 % verkleinert, damit alles auf die geplanten Seiten passt.'])
  end

  it 'reports holes when a page group does not fit even with smaller photos' do
    paragraph = "<p>#{'Ein Absatz über das Dorf und seine Menschen. ' * 6}</p>"
    long = article('Viel zu lang', 1, html: "<h2>Viel zu lang</h2>#{paragraph * 40}")
    create_list(:image, 3, article: long)
    renderer = described_class.new(issue)
    warnings = renderer.call.warnings
    expect(warnings).to include(a_string_matching(/\ASeite 1: Passt auch mit kleineren Fotos nicht, \d Seiten? zu/))
    expect(renderer.layout.first.scale).to eq(DraftLayout::MIN_PHOTO_SCALE)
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

  it 'reports missing fonts' do
    allow(Rails.configuration.x).to receive(:draft_fonts_dir).and_return('/nicht/vorhanden')
    expect { described_class.new(issue).call }.to raise_error(DraftRenderer::Error, /\ASchriften fehlen/)
  end
end
