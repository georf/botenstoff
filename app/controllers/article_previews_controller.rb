# frozen_string_literal: true

# Vorschau der Entwurfsseiten neben einem Artikel (Turbo-Frame „seitenvorschau“): show mit dem gespeicherten Stand,
# create mit dem noch nicht gespeicherten Text aus dem Editor, page liefert ein Seitenbild aus.
class ArticlePreviewsController < ApplicationController
  before_action do
    @article = Article.find(params[:article_id])
    authorize!(:read, @article)
  end

  def show
    @preview = ArticlePreview.new(@article)
    load_preview
  end

  # Text aus dem Editor, wird nicht gespeichert
  def create
    @preview = ArticlePreview.new(@article, text: params.dig(:article_file, :content_html).to_s)
    @inline = true
    load_preview
    render :show
  end

  def page
    page = ArticlePreview.new(@article).page(params[:page].to_i) if @article.planned?
    raise ActiveRecord::RecordNotFound if page.nil?

    expires_in 1.day if params[:v].present?
    send_data page.jpeg, type: 'image/jpeg', disposition: :inline, filename: "Seite#{page.number}.jpg"
  end

  private

  # Fehler beim Setzen (z. B. fehlende Schriften) als Hinweis im Rahmen statt als Fehlerseite
  def load_preview
    @preview.pages if @preview.available?
  rescue DraftRenderer::Error, ArticlePreview::Error => e
    @error = e.message
  end
end
