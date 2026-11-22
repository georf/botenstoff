# frozen_string_literal: true

class ImageVersionsController < ApplicationController
  include FileDelivery

  VARIANTS = %w[thumb preview].freeze

  load_and_authorize_resource :image, only: :create
  load_and_authorize_resource through: :image, only: :create
  load_and_authorize_resource only: :show

  # Original zum Herunterladen oder Vorschau (?variant=thumb|preview)
  def show
    variant = params[:variant].to_s
    if VARIANTS.include?(variant)
      expires_in 1.day, private: true
      deliver_variant(@image_version.file.variant(variant.to_sym))
    else
      deliver_blob(@image_version.file.blob)
    end
  end

  def create
    @image_version.user = current_user
    if @image_version.save
      redirect_to @image, notice: t('.done')
    else
      @image_versions = @image.image_versions.where.not(id: nil).includes(:user, file_attachment: :blob)
      render 'images/show', status: :unprocessable_content
    end
  end

  protected

  def image_version_params
    params.expect(image_version: %i[note file])
  end
end
