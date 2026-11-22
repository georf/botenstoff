# frozen_string_literal: true

class ArticleFilesController < ApplicationController
  include FileDelivery

  load_and_authorize_resource :article, only: :create
  load_and_authorize_resource through: :article, only: :create
  load_and_authorize_resource only: :show

  def show
    deliver_blob(@article_file.file.blob)
  end

  def create
    @article_file.user = current_user
    if @article_file.save
      redirect_to article_path(@article, anchor: 'texte'), notice: t('.done')
    else
      @article_files = @article.article_files.where.not(id: nil).includes(:user, file_attachment: :blob)
      @images = @article.images.includes(image_versions: { file_attachment: :blob })
      @image = @article.images.new
      render 'articles/show', status: :unprocessable_content
    end
  end

  protected

  def article_file_params
    params.expect(article_file: %i[note file])
  end
end
