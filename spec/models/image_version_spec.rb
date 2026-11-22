# frozen_string_literal: true

RSpec.describe ImageVersion do
  it 'reads the dimensions while saving' do
    version = create(:image_version, file: fixture_file_upload('klein.jpg', 'image/jpeg'))
    expect(version).to have_attributes(width: 600, height: 400, too_small?: true)
  end

  it 'rejects files that are no images' do
    version = build(:image_version, file: fixture_file_upload('artikel.pdf'))
    expect(version).not_to be_valid
    expect(version.errors[:file]).to include('hat einen nicht erlaubten Dateityp')
  end

  it 'rejects broken images' do
    file = Rack::Test::UploadedFile.new(file_fixture('notiz.txt'), 'image/jpeg', original_filename: 'kaputt.jpg')
    version = build(:image_version, file:)
    expect(version).not_to be_valid
    expect(version.errors[:file]).to include('ist keine lesbare Bilddatei')
  end
end
