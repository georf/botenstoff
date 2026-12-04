# frozen_string_literal: true

RSpec.describe 'Article images' do
  let(:article) { create(:article) }
  let(:title_page) { create(:article, issue: article.issue, title: 'Titelseite') }
  let!(:image) { create(:image, article:, caption: 'Laternen') }

  before { sign_in(create(:user)) }

  it 'uses an image in another article and removes it again' do
    get article_path(title_page)
    expect(response.body).to include('Bild aus einem anderen Artikel verwenden', 'Laternen')

    post article_article_images_path(title_page), params: { article_image: { image_id: image.id } }
    expect(response).to redirect_to(article_path(title_page, anchor: 'bilder'))
    usage = title_page.article_images.sole
    get article_path(title_page)
    expect(response.body).to include('Bild F1', 'Übernommen aus:', 'Aus diesem Artikel entfernen')

    delete article_image_path(usage)
    expect(title_page.article_images).to be_empty
    expect(image.reload.article).to eq(article)
  end

  it 'does not remove images from their own article' do
    delete article_image_path(article.article_images.sole)
    expect(response).to redirect_to(root_path)
    expect(article.article_images.count).to eq(1)
  end

  it 'does not use images of other issues' do
    other = create(:image)
    post article_article_images_path(title_page), params: { article_image: { image_id: other.id } }
    expect(response).to have_http_status(:not_found)
  end

  it 'sets the position in the text' do
    create(:article_file, article:, content_html: '<p>Erster Absatz</p><p>Zweiter Absatz</p>')
    get article_path(article)
    expect(response.body).to include('Position im Entwurf', 'nach Absatz 2: Zweiter Absatz')

    usage = article.article_images.sole
    patch article_image_path(usage), params: { article_image: { paragraph: '2' } }
    expect(response).to redirect_to(article_path(article, anchor: "bild-#{usage.id}"))
    expect(usage.reload.paragraph).to eq(2)
    patch article_image_path(usage), params: { article_image: { paragraph: '', size: 'large' } }
    expect(usage.reload).to have_attributes(paragraph: nil, size: 'large', credit_style: 'white')
    get article_path(article)
    expect(response.body).to include('Fotonachweis im Bild:', 'weiß auf dunklem Hintergrund (für helle Fotos)')
    patch article_image_path(usage), params: { article_image: { credit_style: 'dark' } }
    expect(usage.reload).to have_attributes(size: 'large', credit_style: 'dark')
  end

  it 'marks an image as unused and uses it again' do
    usage = article.article_images.sole
    patch article_image_path(usage), params: { article_image: { used: 'false' } }
    expect(response).to redirect_to(article_path(article, anchor: "bild-#{usage.id}"))
    expect(usage.reload.used).to be(false)
    get article_path(article)
    expect(response.body).to include('Nicht verwendet', 'Wieder verwenden')
    expect(response.body).not_to include('Bild F1')

    patch article_image_path(usage), params: { article_image: { used: 'true' } }
    expect(usage.reload.used).to be(true)
    get article_path(article)
    expect(response.body).to include('Bild F1', 'Nicht verwenden')
  end

  it 'changes the order' do
    second = create(:image, article:)
    patch move_article_image_path(article.article_images.last, direction: :up)
    expect(response).to redirect_to(article_path(article, anchor: 'bilder'))
    expect(article.reload.used_images).to eq([second, image])
  end

  it 'deletes an image with all versions, also where it was borrowed' do
    ArticleImage.create!(article: title_page, image:)
    get article_path(article)
    expect(response.body).to include('Bild löschen', 'Es verschwindet auch aus „Titelseite“.')

    delete image_path(image)
    expect(response).to redirect_to(article_path(article, anchor: 'bilder'))
    expect(Image.exists?(image.id)).to be(false)
    expect(ImageVersion.where(image_id: image.id)).to be_empty
    expect(title_page.article_images.reload).to be_empty
  end
end
