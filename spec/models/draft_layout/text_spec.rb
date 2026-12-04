# frozen_string_literal: true

RSpec.describe DraftLayout::Text do
  it 'sets labels and subheadings bold and signatures italic' do
    expect(described_class.paragraphs('<h3>Senioren</h3>')).to eq([[{ text: 'Senioren', styles: [:bold] }]])
    expect(described_class.paragraphs('<h4>Januar</h4>')).to eq([[{ text: 'Januar', styles: [:bold] }]])
    expect(described_class.paragraphs('<address>Ilka</address>')).to eq([[{ text: 'Ilka', styles: [:italic] }]])
  end

  it 'takes the end of fragments by visible characters' do
    soft = described_class::SOFT_HYPHEN
    green = { text: 'grün', color: DraftLayout::GREEN }
    fragments = [{ text: "Ver#{soft}an#{soft}stal#{soft}tung " }, green]
    expect(described_class.tail(fragments, 12)).to eq([{ text: "tal#{soft}tung " }, green])
    expect(described_class.tail(fragments, 100)).to be_nil
  end
end
