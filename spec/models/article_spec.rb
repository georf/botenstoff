# frozen_string_literal: true

RSpec.describe Article do
  let(:issue) { create(:issue) }

  it 'validates the pages' do
    expect(build(:article, page_from: 17)).not_to be_valid
    expect(build(:article, page_to: 3)).not_to be_valid
    article = build(:article, page_from: 4, page_to: 3)
    expect(article).not_to be_valid
    expect(article.errors[:page_to]).to include('darf nicht vor der ersten Seite liegen')
    expect(build(:article, page_from: 4, page_to: 5)).to be_valid
  end

  it 'validates the short name' do
    expect(build(:article, short_name: 'FF-Ferien')).to be_valid
    expect(build(:article, short_name: 'Bökerladen')).to be_valid
    expect(build(:article, short_name: 'mit Leerzeichen')).not_to be_valid
    expect(build(:article, short_name: 'a/b')).not_to be_valid
  end

  it 'suggests a short name from the title' do
    expect(build(:article, title: 'Unser Schlammbowle-Nachmittag am 17.06.2026').file_short_name).to eq('Schlammbowle')
    expect(build(:article, title: 'Ein Bökerladen für unsere Gemeinde').file_short_name).to eq('Bökerladen')
    expect(build(:article, title: 'Ferien', short_name: 'FF-Ferien').file_short_name).to eq('FF-Ferien')
  end

  it 'places articles at the end of their page and moves them' do
    first = create(:article, issue:, page_from: 3)
    second = create(:article, issue:, page_from: 3)
    other_page = create(:article, issue:, page_from: 4)
    expect([first, second, other_page].map(&:page_position)).to eq([1, 2, 1])

    second.move(:up)
    expect([first.reload, second.reload].map(&:page_position)).to eq([2, 1])
    second.move(:up)
    expect(second.reload.page_position).to eq(1)

    first.update!(page_from: nil)
    expect(first.page_position).to be_nil
  end
end
