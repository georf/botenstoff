# frozen_string_literal: true

RSpec.describe DraftLayout::Flow do
  let(:pdf) { DraftLayout.document }
  let(:top) { DraftLayout::TOP_MARGIN }

  def paragraph(words, gap: DraftLayout::PARAGRAPH_GAP)
    described_class::Paragraph.new(fragments: [{ text: Array.new(words) { |index| "Wort#{index}" }.join(' ') }],
                                   align: :justify, size: DraftLayout::BODY_SIZE, font: 'Serif', gap:)
  end

  def photo(placement: 'here', aspect: 1.0)
    described_class::Photo.new(path: 'foto.jpg', aspect:, max_height: 62, credit: 'Foto: Uta', credit_style: 'white',
                               placement:)
  end

  def texts(result) = result.ops.grep(described_class::TextOp)

  def images(result) = result.ops.grep(described_class::ImageOp)

  it 'splits paragraphs over columns and pages and balances the end' do
    items = Array.new(40) { paragraph(60) }
    result = described_class.new(pdf, items, columns: 3).call(2, top)
    expect(result.page).to be > 2
    last = texts(result).select { it.page == result.page }
    expect(last.map(&:x).uniq.size).to eq(3)
    bottoms = last.group_by(&:x).values.map { |ops| ops.map { it.y + it.height }.max }
    expect(bottoms.max - bottoms.min).to be < 10
    expect(result.bottom).to be < DraftLayout::BOTTOM - 20
  end

  it 'keeps green text and soft hyphens in the part of a paragraph in the next column' do
    words = DraftLayout::Text.hyphenate(Array.new(1500) { 'Veranstaltung' }.join(' '))
    fragments = [{ text: words }, { text: 'Party mit DJ', styles: [:bold], color: DraftLayout::GREEN }, { text: '.' }]
    item = described_class::Paragraph.new(fragments:, align: :justify, size: DraftLayout::BODY_SIZE, font: 'Serif',
                                          gap: 0.0)
    ops = texts(described_class.new(pdf, [item], columns: 1).call(2, top, balance: false))
    expect(ops.size).to be > 1
    rest = ops.last.fragments
    expect(rest.last(2)).to eq([{ text: 'Party mit DJ', styles: [:bold], color: DraftLayout::GREEN }, { text: '.' }])
    expect(rest.first[:text]).to include(DraftLayout::Text::SOFT_HYPHEN)
  end

  it 'keeps a subheading with the start of the next paragraph' do
    heading = described_class::Paragraph.new(fragments: [{ text: 'Februar', styles: [:bold] }], align: :left,
                                             size: DraftLayout::BODY_SIZE, font: 'Serif',
                                             gap: DraftLayout::PARAGRAPH_GAP, keep_with_next: true)
    alone = (300..380).step(4).count do |words|
      items = [paragraph(words), heading, paragraph(80)]
      ops = texts(described_class.new(pdf, items, columns: 2).call(2, top, bottom_limit: top + 80, balance: false))
      index = ops.index { it.fragments.first[:text] == 'Februar' }
      expect(ops[index + 1].x).to eq(ops[index].x)
      ops[index].y > top && ops[index - 1].x == ops[index].x
    end
    # in einigen Fällen steht die Überschrift noch unter dem ersten Absatz, in anderen oben in der nächsten Spalte
    expect(alone).to be_between(1, 19)
  end

  it 'shrinks a photo to fill the rest of the column' do
    items = [paragraph(10), photo]
    result = described_class.new(pdf, items, columns: 1).call(2, top, bottom_limit: top + 65, balance: false)
    image = images(result).sole
    expect(image.y + image.height).to be_within(0.1).of(top + 65)
    expect(image.height).to be_between(58.3 * 0.8, 58.3)
    expect(result.holes).to be_empty
  end

  it 'moves a photo to the next column and reports the hole when it would get too small' do
    items = [paragraph(10), photo, paragraph(10)]
    result = described_class.new(pdf, items, columns: 2).call(2, top, bottom_limit: top + 50, balance: false)
    image = images(result).sole
    expect(image.y).to eq(top)
    expect(image.x).to be > DraftLayout.left_margin(2) + 50
    expect(result.holes.sole).to have_attributes(page: 2, column: 1)
    expect(result.holes.sole.height).to be > 30
  end

  it 'puts photos at the top or bottom of the column of their paragraph' do
    items = [paragraph(30), photo(placement: 'top'), paragraph(30), photo(placement: 'bottom'), paragraph(30)]
    result = described_class.new(pdf, items, columns: 1).call(2, top, bottom_limit: top + 200, balance: false)
    first, second = images(result)
    expect(first.y).to eq(top)
    expect(second.y + second.height).to be_within(0.1).of(top + 200)
    expect(texts(result).map(&:y).min).to be > first.y + first.height
  end

  it 'tightens a paragraph only when it saves a line and only up to the allowed amount' do
    flow = described_class.new(pdf, [], columns: 3)
    texts = (20..80).map { |words| paragraph(words).with(tightening: 0.04) }
    saving = texts.find { |item| flow.send(:spacing, item).negative? }
    expect(saving).to be_present
    spacing = flow.send(:spacing, saving)
    expect(flow.send(:lines, saving.fragments, saving, 10_000, spacing))
      .to eq(flow.send(:lines, saving.fragments, saving, 10_000, 0.0) - 1)
    expect(spacing).to be >= -0.04 * flow.send(:character_width, saving)

    normal = paragraph(40)
    expect(flow.send(:spacing, normal)).to eq(0.0)
    ops = described_class.new(pdf, [saving], columns: 3).call(2, top).ops
    expect(ops.map(&:character_spacing).uniq).to eq([spacing])
  end
end
