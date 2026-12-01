# frozen_string_literal: true

RSpec.describe ArticlePreview do
  include ActiveSupport::Testing::TimeHelpers

  let(:issue) { create(:issue) }
  let(:long_text) { "<h2>Liebe Bürger</h2>#{"<p>#{'Ein langer Absatz über das Dorf. ' * 12}</p>" * 14}" }

  def article(title, page_from, html: nil, page_to: nil)
    create(:article, issue:, title:, page_from:, page_to:).tap do |article|
      create(:article_file, article:, content_html: html) if html
    end
  end

  it 'renders only the pages of the article group as images' do
    article('Vorher', 2, html: long_text, page_to: 3)
    later = article('Ferienspiele', 3, html: '<h2>Ferienlaune</h2><p>Text</p>')
    article('Danach', 5, html: '<p>Anderes</p>')

    preview = described_class.new(later)
    expect(preview.pages.map(&:number)).to eq([2, 3])
    expect(preview.pages.first.jpeg).to start_with("\xFF\xD8".b)
    expect(preview.page(3)).to be_present
    expect(preview.page(5)).to be_nil
    expect(preview.warnings).to eq([])
  end

  it 'uses unsaved text and reports overfull pages' do
    planned = article('Kurz', 4, html: '<p>Kurz</p>')
    preview = described_class.new(planned, text: long_text * 2)
    expect(preview.pages.map(&:number)).to eq([4, 5, 6])
    expect(preview.warnings.first).to include('4')
    expect(described_class.new(planned).pages.map(&:number)).to eq([4])
  end

  it 'changes the version with every change in the issue' do
    planned = article('Kurz', 4, html: '<p>Kurz</p>')
    other = article('Anderer', 5)
    version = described_class.new(planned).version
    travel(1.minute) { create(:image, article: other) }
    expect(described_class.new(planned).version).not_to eq(version)
  end
end
