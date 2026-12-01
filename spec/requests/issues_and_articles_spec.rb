# frozen_string_literal: true

RSpec.describe 'Issues and articles' do
  let(:user) { create(:user) }

  before { sign_in(user) }

  it 'creates an issue and an article' do
    get root_path
    expect(response).to have_http_status(:ok)

    post issues_path, params: { issue: { title: 'Dorfbote 01/2027', published_on: '2027-01-15' } }
    issue = Issue.last
    expect(response).to redirect_to(issue_path(issue))

    get new_issue_article_path(issue)
    expect(response).to have_http_status(:ok)

    post issue_articles_path(issue), params: { article: { title: 'Laternenumzug' } }
    article = Article.last
    expect(article).to have_attributes(issue:, created_by: user, title: 'Laternenumzug')
    expect(response).to redirect_to(article_path(article))

    get issue_path(issue)
    expect(response.body).to include('Laternenumzug')
  end

  it 'deletes an article with its texts and images' do
    article = create(:article, title: 'Doppelt angelegt')
    create(:article_file, article:)
    image = create(:image, article:)
    borrowing = create(:article, issue: article.issue, title: 'Titelseite')
    borrowing.article_images.create!(image:)
    other_image = create(:image, article: borrowing)
    article.article_images.create!(image: other_image)

    get edit_article_path(article)
    expect(response.body).to include('Artikel löschen', 'verschwinden auch aus „Titelseite“')

    delete article_path(article)
    expect(response).to redirect_to(issue_path(article.issue))
    expect(Article.exists?(article.id)).to be(false)
    expect([ArticleFile.count, Image.count, ImageVersion.count]).to eq([0, 1, 1])
    expect(borrowing.reload.used_images).to eq([other_image])
  end

  it 'shows the draft pages next to an article' do
    article = create(:article, page_from: 3)
    create(:article_file, article:, content_html: '<h2>Ferienlaune</h2><p>Text</p>')

    get article_path(article)
    expect(response.body).to include('Seite im Entwurf', article_preview_path(article))

    get article_preview_path(article)
    expect(response.body).to include('Seite 3')
    version = ArticlePreview.new(article).version
    expect(response.body).to include(page_article_preview_path(article, page: 3, v: version))

    get page_article_preview_path(article, page: 3, v: version)
    expect(response.media_type).to eq('image/jpeg')
    expect(response.headers['Cache-Control']).to include('max-age=86400')

    get page_article_preview_path(article, page: 7)
    expect(response).to have_http_status(:not_found)

    post article_preview_path(article), params: { article_file: { content_html: '<p>Neu</p>' } }
    expect(response.body).to include('noch nicht gespeicherten', 'data:image/jpeg;base64,')
  end

  it 'explains the missing preview of unplanned articles' do
    article = create(:article)
    get article_preview_path(article)
    expect(response.body).to include('noch nicht im Seitenplan')
    get page_article_preview_path(article, page: 1)
    expect(response).to have_http_status(:not_found)
  end

  it 'shows errors for invalid issues' do
    post issues_path, params: { issue: { title: '' } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Name der Ausgabe muss ausgefüllt werden')
  end

  it 'moves an article to another issue' do
    article = create(:article)
    other = create(:issue)
    get edit_article_path(article)
    expect(response).to have_http_status(:ok)

    patch article_path(article), params: { article: { issue_id: other.id } }
    expect(article.reload.issue).to eq(other)
  end

  it 'sets the short name for files' do
    article = create(:article, title: 'Laternenumzug in Bargeshagen')
    get edit_article_path(article)
    expect(response.body).to include('Kurzname für Dateien', 'Leer lassen für den Vorschlag „Laternenumzug“')

    patch article_path(article), params: { article: { short_name: 'Laterne' } }
    expect(article.reload.file_short_name).to eq('Laterne')
    patch article_path(article), params: { article: { short_name: 'mit Leerzeichen' } }
    expect(response).to have_http_status(:unprocessable_content)
    patch article_path(article), params: { article: { short_name: '' } }
    expect(article.reload.file_short_name).to eq('Laternenumzug')
  end

  it 'shows an article with files and images' do
    article = create(:article)
    create(:article_file, article:, note: 'Erste Fassung')
    create(:article_file, article:, note: 'nach der Rechtschreibprüfung')
    create(:image, article:, photographer: nil, file_name: 'klein.jpg')

    get article_path(article)
    expect(response).to have_http_status(:ok)
    body = response.body
    expect(body).to include('Aktuelle Fassung', 'Fassung 2', 'nach der Rechtschreibprüfung', 'Ältere Fassungen')
    expect(body).to include('Fotograf fehlt', 'Bild ist zu klein')

    get issue_path(article.issue)
    expect(response.body).to include('1 Bild braucht Nacharbeit')
  end
end
