# frozen_string_literal: true

class ArticleFilesController < ApplicationController
  include FileDelivery
  include ArticlePage

  load_and_authorize_resource :article, only: %i[new create]
  load_and_authorize_resource through: :article, only: %i[new create]
  load_and_authorize_resource only: %i[show destroy]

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
      render_article_page(@article, article_file: @article_file)
    end
  end

  def destroy
    @article_file.destroy!
    redirect_to article_path(@article_file.article, anchor: 'texte'), notice: t('.done')
  end

  protected

  def article_file_params
    params.expect(article_file: %i[note file content_html])
  end
end
