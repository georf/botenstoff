# frozen_string_literal: true

class ArticlesController < ApplicationController
  load_and_authorize_resource :issue, only: %i[new create]
  load_and_authorize_resource through: :issue, only: %i[new create]
  load_and_authorize_resource except: %i[new create]

  def show
    @article_files = @article.article_files.includes(:user, file_attachment: :blob)
    @images = @article.images.includes(image_versions: { file_attachment: :blob })
    @article_file = @article.article_files.new(note: "Version #{@article_files.size + 1}")
    @image = @article.images.new
  end

  def new; end

  def edit; end

  def create
    @article.created_by = current_user
    if @article.save
      redirect_to @article, notice: t('.done')
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @article.update(article_params)
      redirect_to @article, notice: t('.done')
    else
      render :edit, status: :unprocessable_content
    end
  end

  protected

  def article_params
    params.expect(article: %i[title issue_id])
  end
end
