# frozen_string_literal: true

RSpec.describe 'Article files' do
  let(:user) { create(:user) }
  let(:article) { create(:article) }

  it 'uploads and downloads a text version' do
    sign_in(user)
    post article_article_files_path(article),
         params: { article_file: { note: 'Version 1', file: fixture_file_upload('artikel.odt') } }
    article_file = ArticleFile.last
    expect(response).to redirect_to(article_path(article, anchor: 'texte'))
    expect(article_file).to have_attributes(user:, note: 'Version 1')

    get article_file_path(article_file)
    expect(response).to have_http_status(:ok)
    expect(response.headers['Content-Disposition']).to include('attachment', 'artikel.odt')
    expect(response.body).to eq(file_fixture('artikel.odt').binread)
  end

  it 'rejects invalid files' do
    sign_in(user)
    post article_article_files_path(article),
         params: { article_file: { note: 'Version 1', file: fixture_file_upload('artikel.pdf') } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Datei hat einen nicht erlaubten Dateityp')
    expect(ArticleFile.count).to eq(0)
  end

  it 'shows the converted text, pending conversions and errors' do
    sign_in(user)
    pending = create(:article_file, article:)
    get article_path(article)
    expect(response.body).to include('Der Text wird gerade aus der Datei übernommen')

    pending.update!(conversion_error: 'LibreOffice ist nicht installiert.')
    get article_path(article)
    expect(response.body).to include('LibreOffice ist nicht installiert.')

    pending.update!(content_html: '<h2>Titel</h2><p>Erster <strong>Absatz</strong></p>', conversion_error: nil)
    get article_path(article)
    expect(response.body).to include('<h2>Titel</h2><p>Erster <strong>Absatz</strong></p>',
                                     'Text im Browser bearbeiten')
  end

  it 'edits the text in the browser as a new version' do
    sign_in(user)
    old = create(:article_file, article:, content_html: '<p>Alte Fassung</p>')
    create(:article_file, article:, content_html: '<p>Neueste Fassung</p>')

    get new_article_article_file_path(article)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('trix-editor', '&lt;p&gt;Neueste Fassung&lt;/p&gt;', 'im Browser bearbeitet')

    get new_article_article_file_path(article, basis: old.id)
    expect(response.body).to include('&lt;p&gt;Alte Fassung&lt;/p&gt;')

    post article_article_files_path(article),
         params: { article_file: { note: 'Tippfehler', content_html: '<p>Korrigiert<script>x</script></p>' } }
    expect(response).to redirect_to(article_path(article, anchor: 'texte'))
    version = article.reload.latest_article_file
    expect(version).to have_attributes(source: 'browser', note: 'Tippfehler', content_html: '<p>Korrigiertx</p>', user:)
    expect(version.file).not_to be_attached
    expect(article.article_files.count).to eq(3)

    get article_path(article)
    expect(response.body).to include('Fassung 3', 'im Browser bearbeitet', 'Text dieser Fassung anzeigen')
    expect(response.body).to include('Änderungen gegenüber Fassung 2 anzeigen',
                                     '<del>Neueste Fassung</del><ins>Korrigiertx</ins>',
                                     'Änderungen gegenüber Fassung 1 anzeigen')
  end

  it 'rejects empty browser versions' do
    sign_in(user)
    post article_article_files_path(article), params: { article_file: { note: 'leer', content_html: '<p></p>' } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Text muss ausgefüllt werden')
  end

  it 'does not deliver files without login' do
    article_file = create(:article_file)
    get article_file_path(article_file)
    expect(response).to redirect_to(new_session_path)
  end

  it 'deletes a text version' do
    sign_in(user)
    first = create(:article_file, article:, content_html: '<p>Erste Fassung</p>')
    create(:article_file, article:, content_html: '<p>Zweite Fassung</p>')
    get article_path(article)
    expect(response.body).to include('Fassung 2 löschen', 'Fassung 1 löschen')

    delete article_file_path(first)
    expect(response).to redirect_to(article_path(article, anchor: 'texte'))
    expect(article.article_files.reload.map(&:content_html)).to eq(['<p>Zweite Fassung</p>'])
  end
end
