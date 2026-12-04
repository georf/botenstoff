# frozen_string_literal: true

RSpec.describe DraftLayout::Text do
  it 'sets labels and subheadings bold and signatures italic' do
    expect(described_class.paragraphs('<h3>Senioren</h3>')).to eq([[{ text: 'Senioren', styles: [:bold] }]])
    expect(described_class.paragraphs('<h4>Januar</h4>')).to eq([[{ text: 'Januar', styles: [:bold] }]])
    expect(described_class.paragraphs('<address>Ilka</address>')).to eq([[{ text: 'Ilka', styles: [:italic] }]])
  end
end
