# frozen_string_literal: true

# Daten der Artikelseite (articles/show), auch für das erneute Anzeigen nach Fehlern beim Hochladen
module ArticlePage
  extend ActiveSupport::Concern

  protected

  def load_article_page(article, article_file: nil, image: nil)
    @article_files = article.article_files.where.not(id: nil).includes(:user, file_attachment: :blob)
    @article_images = article.article_images.where.not(id: nil)
                             .includes(image: [:article, { image_versions: { file_attachment: :blob } }])
    @article_file = article_file || article.article_files.new(note: "Version #{@article_files.size + 1}")
    @image = image || article.images.new
    # Auswahl „Position im Text“ für die Fotos im Entwurf
    @paragraph_options = ArticleText.body_blocks(article.latest_article_file&.content_html)
                                    .each_with_index.map { |node, index| [index + 1, node.text.squish.truncate(50)] }
    @borrowable_images = Image.joins(:article).where(articles: { issue_id: article.issue_id })
                              .where.not(id: article.article_images.select(:image_id))
                              .includes(:article).order('articles.title', :created_at)
  end

  def render_article_page(article, **)
    load_article_page(article, **)
    render 'articles/show', status: :unprocessable_content
  end
end
