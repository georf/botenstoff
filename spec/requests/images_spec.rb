# frozen_string_literal: true

RSpec.describe 'Images' do
  let(:user) { create(:user) }
  let(:article) { create(:article) }

  before { sign_in(user) }

  def upload_image(name = 'gross.jpg', **attributes)
    post article_images_path(article),
         params: { image: { file: fixture_file_upload(name, 'image/jpeg'), **attributes } }
  end

  it 'uploads an image with its first version' do
    upload_image(photographer: 'Max Muster', caption: 'Der Bürgermeister')
    expect(response).to redirect_to(article_path(article, anchor: 'bilder'))
    image = Image.last
    expect(image).to have_attributes(photographer: 'Max Muster', caption: 'Der Bürgermeister', created_by: user)
    expect(image.image_versions.sole).to have_attributes(user:, width: 1200, height: 800)
  end

  it 'saves images without photographer and too small images' do
    upload_image('klein.jpg', photographer: '')
    expect(Image.last.problems).to contain_exactly(:photographer_missing, :too_small)
  end

  it 'rejects missing and broken files' do
    post article_images_path(article), params: { image: { photographer: 'Max' } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Bilddatei muss ausgefüllt werden')

    upload_image('artikel.pdf', photographer: 'Max')
    expect(response).to have_http_status(:unprocessable_content)
    expect(Image.count).to eq(0)
  end

  it 'shows an image, updates the details and adds a version' do
    image = create(:image, file_name: 'klein.jpg', photographer: nil)
    get image_path(image)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Fotograf fehlt', 'zu klein')

    patch image_path(image), params: { image: { photographer: 'Erika', caption: 'Neu' } }
    expect(response).to redirect_to(image_path(image))
    expect(image.reload).to have_attributes(photographer: 'Erika', caption: 'Neu')

    post image_image_versions_path(image),
         params: { image_version: { note: 'größer', file: fixture_file_upload('gross.jpg', 'image/jpeg') } }
    expect(response).to redirect_to(image_path(image))
    expect(image.reload.image_versions.count).to eq(2)
    expect(image.problems).to be_empty
  end

  it 'rejects invalid versions' do
    image = create(:image)
    post image_image_versions_path(image), params: { image_version: { note: 'x' } }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'delivers originals and previews' do
    version = create(:image).latest_version

    get image_version_path(version)
    expect(response).to have_http_status(:ok)
    expect(response.headers['Content-Disposition']).to include('attachment', 'gross.jpg')

    get image_version_path(version, variant: :thumb)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('image/jpeg')
    thumb = Vips::Image.new_from_buffer(response.body, '')
    expect([thumb.width, thumb.height]).to eq([400, 267])
  end
end
