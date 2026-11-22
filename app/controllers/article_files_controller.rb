# frozen_string_literal: true

class ArticleFilesController < ApplicationController
  include FileDelivery

  load_and_authorize_resource :article, only: %i[new create]
  load_and_authorize_resource through: :article, only: %i[new create]
  load_and_authorize_resource only: :show

  def show
    raise ActiveRecord::RecordNotFound unless @article_file.file.attached?

    deliver_blob(@article_file.file.blob)
  end

  # Text im Browser bearbeiten: Grundlage ist die neueste (oder eine gewählte) Fassung
  def new
    basis = @article.article_files.find_by(id: params[:basis]) || @article.latest_article_file
    @article_file.assign_attributes(source: :browser, content_html: basis&.content_html,
                                    note: t('.default_note'))
  end

  def create
    @article_file.user = current_user
    @article_file.source = :browser if params.dig(:article_file, :content_html)
    if @article_file.save
      redirect_to article_path(@article, anchor: 'texte'), notice: t(".done_#{@article_file.source}")
    elsif @article_file.browser?
      render :new, status: :unprocessable_content
    else
      render_article_with_errors
    end
  end

  protected

  def article_file_params
    params.expect(article_file: %i[note file content_html])
  end

  def render_article_with_errors
    @article_files = @article.article_files.where.not(id: nil).includes(:user, file_attachment: :blob)
    @images = @article.images.includes(image_versions: { file_attachment: :blob })
    @image = @article.images.new
    render 'articles/show', status: :unprocessable_content
  end
end
