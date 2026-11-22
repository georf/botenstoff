# frozen_string_literal: true

RSpec.describe ArticleFile do
  def upload(name) = fixture_file_upload(name)

  %w[artikel.docx artikel.odt artikel.pdf].each do |name|
    it "accepts #{name}" do
      expect(build(:article_file, file: upload(name))).to be_valid
    end
  end

  it 'rejects other file types' do
    article_file = build(:article_file, file: upload('notiz.txt'))
    expect(article_file).not_to be_valid
    expect(article_file.errors[:file]).to include('hat einen nicht erlaubten Dateityp')
  end

  it 'rejects files larger than 20 MB' do
    article_file = build(:article_file)
    allow(article_file.file.blob).to receive(:byte_size).and_return(21.megabytes)
    expect(article_file).not_to be_valid
    expect(article_file.errors[:file]).to include('ist zu groß (höchstens 20 MB)')
  end

  it 'requires a file and a note' do
    article_file = build(:article_file, file: nil, note: ' ')
    expect(article_file).not_to be_valid
    expect(article_file.errors.attribute_names).to contain_exactly(:file, :note)
  end
end
