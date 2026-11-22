# frozen_string_literal: true

RSpec.describe Image do
  it 'has no problems with photographer and large image' do
    image = create(:image)
    expect(image.reload.problems).to be_empty
    expect(image.latest_version).to have_attributes(width: 1200, height: 800)
  end

  it 'can be saved without photographer but is marked' do
    image = create(:image, photographer: '  ')
    expect(image.reload.photographer).to be_nil
    expect(image.problems).to eq([:photographer_missing])
  end

  it 'is marked when the current version is too small' do
    image = create(:image, file_name: 'klein.jpg')
    expect(image.reload.problems).to eq([:too_small])

    create(:image_version, image:)
    expect(image.reload.problems).to be_empty
  end
end
