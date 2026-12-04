# frozen_string_literal: true

RSpec.describe DraftArticle do
  let(:article) { create(:article, title: 'Titel aus dem Seitenplan') }
  let(:html) do
    '<h2>Überschrift im Text</h2><p>Eins</p><p><strong>[hier bitte folgendes Foto einfügen: „X“ Foto: Y]</strong></p>' \
      '<p>Zwei</p><p>Drei</p><p>Vier</p><p><em>Erika Mustermann</em></p>'
  end
  let(:images) { create_list(:image, 2, article:) }
  let(:paths) { images.to_h { [it.id, "file:///bild-#{it.id}.jpg"] } }

  before { create(:article_file, article:, content_html: html) }

  def item_labels(draft)
    draft.items.map { it.is_a?(DraftArticle::Figure) ? it.path[/bild-\d+/] : Nokogiri::HTML5.fragment(it.html).text }
  end

  it 'uses the heading of the text and marks the author' do
    draft = described_class.new(article.reload, image_paths: {})
    expect(draft.heading).to eq('Überschrift im Text')
    expect(draft.items.map(&:author)).to eq([false, false, false, false, true])
    expect(item_labels(draft)).to eq(['Eins', 'Zwei', 'Drei', 'Vier', 'Erika Mustermann'])
  end

  it 'distributes images automatically' do
    draft = described_class.new(article.reload, image_paths: paths)
    expect(item_labels(draft)).to eq(['Eins', "bild-#{images[0].id}", 'Zwei', "bild-#{images[1].id}", 'Drei', 'Vier',
                                      'Erika Mustermann'])
  end

  it 'leaves out unused images' do
    article.article_images.find_by(image: images[0]).update!(used: false)
    draft = described_class.new(article.reload, image_paths: paths)
    expect(item_labels(draft)).to eq(['Eins', 'Zwei', "bild-#{images[1].id}", 'Drei', 'Vier', 'Erika Mustermann'])
    expect(draft.figures.map { it.path[/bild-\d+/] }).to eq(["bild-#{images[1].id}"])
  end

  it 'places images after the chosen paragraph' do
    article.article_images.find_by(image: images[1]).update!(paragraph: 0)
    article.article_images.find_by(image: images[0]).update!(paragraph: 99)
    draft = described_class.new(article.reload, image_paths: paths)
    expect(item_labels(draft)).to eq(["bild-#{images[1].id}", 'Eins', 'Zwei', 'Drei', 'Vier', 'Erika Mustermann',
                                      "bild-#{images[0].id}"])
  end

  it 'passes size and photographer of the images' do
    article.article_images.find_by(image: images[0]).update!(size: :small)
    figures = described_class.new(article.reload, image_paths: paths).items.grep(DraftArticle::Figure)
    expect(figures.map(&:size)).to eq(%w[small medium])
    expect(figures.map(&:credit_style)).to eq(%w[white white])
    expect(figures.map(&:photographer)).to eq(['Erika Mustermann'] * 2)
  end

  it 'groups the items around photos over the whole page' do
    article.article_images.find_by(image: images[0]).update!(size: :page, paragraph: 2)
    groups = described_class.new(article.reload, image_paths: paths).item_groups
    expect(groups.map { |group| item_labels_of(group) }).to eq(
      [%w[Eins Zwei], ["bild-#{images[0].id}"], ["bild-#{images[1].id}", 'Drei', 'Vier', 'Erika Mustermann']],
    )
  end

  def item_labels_of(items)
    items.map { it.is_a?(DraftArticle::Figure) ? it.path[/bild-\d+/] : Nokogiri::HTML5.fragment(it.html).text }
  end

  it 'separates text and photos for photos in the right column' do
    article.update!(layout_style: 'photos_right')
    draft = described_class.new(article.reload, image_paths: paths)
    expect(draft).to be_photos_right
    expect(draft.text_columns).to eq(2)
    text, photo = draft.photos_right_widths
    expect([text.round(1), photo.round(1)]).to eq([66.8, 41.4])
    expect((2 * text) + photo + 10).to be_within(0.001).of(185)
    expect(draft.blocks.map { Nokogiri::HTML5.fragment(it.html).text }).to eq(%w[Eins Zwei Drei Vier] +
                                                                               ['Erika Mustermann'])
    expect(draft.figures.map { it.path[/bild-\d+/] }).to eq(images.map { "bild-#{it.id}" })
    article.update!(columns: 1)
    expect(described_class.new(article.reload).text_columns).to eq(1)
  end

  it 'finds the sections of a calendar and has no heading without one in the text' do
    calendar = create(:article, title: 'Kalender Feuerwehr', layout_style: 'sections')
    html = '<p><strong>Freiwillige Feuerwehr</strong></p>' \
           '<p><strong>Samstag, 09.01.2027<br><mark>Winterfeuer</mark></strong></p>' \
           '<p><strong>Sonntag, 27.12.2026</strong></p><p>Text</p><p><strong>Dorfleben 2.0</strong></p><p>Mehr</p>'
    create(:article_file, article: calendar, content_html: html)
    draft = described_class.new(calendar.reload)
    expect(draft.heading).to be_nil
    expect(draft.anchor_text).to eq('Freiwillige Feuerwehr')
    expect(draft.items.select(&:label).map(&:text)).to eq(['Freiwillige Feuerwehr', 'Dorfleben 2.0'])
    expect(draft.item_groups.map(&:size)).to eq([1, 3, 1, 1])

    calendar.update!(layout_style: 'normal')
    draft = described_class.new(calendar.reload)
    expect(draft.heading).to eq('Kalender Feuerwehr')
    expect(draft.items.select(&:label)).to be_empty
  end

  it 'uses the paragraph formats of the text instead of guessing the sections' do
    calendar = create(:article, title: 'Seniorenkalender', layout_style: 'sections')
    html = '<h3>Senioren</h3><h4>Januar</h4><p>Termin</p><p><strong>Februar</strong></p><p>Termin</p>' \
           '<address>Ilka</address>'
    create(:article_file, article: calendar, content_html: html)
    draft = described_class.new(calendar.reload)
    expect(draft.items.select(&:label).map(&:text)).to eq(['Senioren'])
    expect(draft.items.select(&:author).map(&:text)).to eq(['Ilka'])
    expect(draft.item_groups.map(&:size)).to eq([1, 5])

    # Rubriken auch in anderen Artikeln
    calendar.update!(layout_style: 'normal')
    expect(described_class.new(calendar.reload).items.select(&:label).map(&:text)).to eq(['Senioren'])
  end

  it 'falls back to the title without text' do
    other = create(:article, title: 'Ohne Text')
    draft = described_class.new(other, image_paths: {})
    expect(draft.heading).to eq('Ohne Text')
    expect(draft).not_to be_text
    expect(draft.items).to eq([])
  end
end
