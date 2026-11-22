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
         params: { article_file: { note: 'Version 1', file: fixture_file_upload('notiz.txt') } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Datei hat einen nicht erlaubten Dateityp')
    expect(ArticleFile.count).to eq(0)
  end

  it 'does not deliver files without login' do
    article_file = create(:article_file)
    get article_file_path(article_file)
    expect(response).to redirect_to(new_session_path)
  end
end
