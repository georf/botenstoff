# frozen_string_literal: true

class ImagesController < ApplicationController
  include ArticlePage

  load_and_authorize_resource :article, only: :create
  load_and_authorize_resource through: :article, only: :create
  load_and_authorize_resource except: :create

  def show
    @image_versions = @image.image_versions.includes(:user, file_attachment: :blob)
    @image_version = @image.image_versions.new
  end

  # Neues Bild: Metadaten und erste Version in einem Formular
  def create
    @image.created_by = current_user
    version = @image.image_versions.new(file: params.dig(:image, :file).presence, user: current_user)
    if version.valid? & @image.valid?
      @image.save!
      redirect_to article_path(@article, anchor: 'bilder'), notice: t('.done')
    else
      @image.errors.delete(:image_versions)
      version.errors.each { |error| @image.errors.add(:file, error.message) }
      render_article_page(@article, image: @image)
    end
  end

  def update
    if @image.update(image_params)
      redirect_to @image, notice: t('.done')
    else
      @image_versions = @image.image_versions.includes(:user, file_attachment: :blob)
      @image_version = @image.image_versions.new
      render :show, status: :unprocessable_content
    end
  end

  # löscht das Bild mit allen Versionen, auch aus Artikeln, die es übernommen haben
  def destroy
    @image.destroy!
    redirect_to article_path(@image.article, anchor: 'bilder'), notice: t('.done')
  end

  protected

  def image_params
    params.expect(image: %i[photographer caption])
  end
end
