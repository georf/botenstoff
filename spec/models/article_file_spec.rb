# frozen_string_literal: true

RSpec.describe ArticleFile do
  def upload(name) = fixture_file_upload(name)

  %w[artikel.docx artikel.odt artikel.doc].each do |name|
    it "accepts #{name}" do
      expect(build(:article_file, file: upload(name))).to be_valid
    end
  end

  it 'rejects pdf and other file types' do
    %w[artikel.pdf notiz.txt].each do |name|
      article_file = build(:article_file, file: upload(name))
      expect(article_file).not_to be_valid
      expect(article_file.errors[:file]).to include('hat einen nicht erlaubten Dateityp')
    end
  end

  it 'rejects files with a wrong extension' do
    file = Rack::Test::UploadedFile.new(file_fixture('artikel.docx'), 'application/msword', original_filename: 'x.rtf')
    expect(build(:article_file, file:)).not_to be_valid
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

  describe 'conversion' do
    it 'converts uploads to html after saving' do
      article_file = create(:article_file)
      expect(ConvertArticleFileJob).to have_been_enqueued.with(article_file)
      expect(article_file).to be_conversion_pending

      perform_enqueued_jobs
      expect(article_file.reload.content_html).to start_with('<h2>Laternenumzug am Sportplatz</h2>')
      expect(article_file).not_to be_conversion_pending
    end

    it 'stores conversion errors' do
      article_file = create(:article_file)
      allow(ArticleText).to receive(:convert).and_raise(ArticleText::ConversionError, 'kaputt')
      article_file.convert!
      expect(article_file.reload).to have_attributes(conversion_error: 'kaputt', content_html: nil)
    end
  end

  describe 'browser versions' do
    it 'needs text but no file and sanitizes it' do
      article_file = build(:article_file, source: :browser, file: nil,
                                          content_html: '<div>Hallo <script>x</script><strong>Dorf</strong></div>')
      expect(article_file).to be_valid
      expect(article_file.content_html).to eq('<p>Hallo x<strong>Dorf</strong></p>')

      article_file.content_html = '<p> </p>'
      expect(article_file).not_to be_valid
      expect(article_file.errors[:content_html]).to be_present
    end

    it 'is not converted' do
      create(:article_file, source: :browser, file: nil, content_html: '<p>Text</p>')
      expect(ConvertArticleFileJob).not_to have_been_enqueued
    end
  end
end
