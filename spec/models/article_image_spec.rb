# frozen_string_literal: true

RSpec.describe ArticleImage do
  let(:article) { create(:article) }

  it 'adds uploaded images to their article in order' do
    images = create_list(:image, 3, article:)
    expect(article.article_images.map(&:image)).to eq(images)
    expect(article.article_images.map(&:position)).to eq([1, 2, 3])
    expect(article.article_images.first).not_to be_borrowed

    article.article_images.last.move(:up)
    expect(article.reload.used_images).to eq([images[0], images[2], images[1]])
    article.article_images.first.move(:up)
    expect(article.reload.used_images.first).to eq(images[0])
  end

  it 'uses images of other articles of the same issue' do
    title_page = create(:article, issue: article.issue)
    image = create(:image, article:)
    usage = title_page.article_images.create!(image:)
    expect(usage).to be_borrowed
    expect(title_page.used_images).to eq([image])

    other_issue = create(:article)
    expect(other_issue.article_images.build(image:)).not_to be_valid
  end
end
