# frozen_string_literal: true

# Bilder eines Artikels: Reihenfolge ändern, Bild aus einem anderen Artikel der Ausgabe übernehmen oder wieder
# herausnehmen (das Bild selbst bleibt in seinem Artikel erhalten).
class ArticleImagesController < ApplicationController
  load_and_authorize_resource :article, only: :create
  load_and_authorize_resource through: :article, only: :create
  load_and_authorize_resource only: %i[update destroy move]

  def create
    @article_image.image = Image.joins(:article).where(articles: { issue_id: @article.issue_id })
                                .find(params.dig(:article_image, :image_id))
    if @article_image.save
      redirect_to article_path(@article, anchor: 'bilder'), notice: t('.done')
    else
      redirect_to article_path(@article, anchor: 'bilder'), alert: @article_image.errors.full_messages.to_sentence
    end
  end

  # Position im Text, Platzierung, Größe und Fotonachweis für den Entwurf (Position leer = automatisch);
  # used allein schaltet nur „verwenden / nicht verwenden“ um
  def update
    attributes = params.fetch(:article_image, {})
    if attributes.key?(:used)
      @article_image.update!(used: ActiveModel::Type::Boolean.new.cast(attributes[:used]))
      return redirect_to article_path(@article_image.article, anchor: "bild-#{@article_image.id}"), notice: t('.done')
    end

    @article_image.update!(paragraph: attributes[:paragraph].presence,
                           placement: attributes[:placement].presence || @article_image.placement,
                           size: attributes[:size].presence || @article_image.size,
                           credit_style: attributes[:credit_style].presence || @article_image.credit_style)
    redirect_to article_path(@article_image.article, anchor: "bild-#{@article_image.id}"), notice: t('.done')
  end

  def destroy
    article = @article_image.article
    raise CanCan::AccessDenied unless @article_image.borrowed?

    @article_image.destroy!
    redirect_to article_path(article, anchor: 'bilder'), notice: t('.done')
  end

  def move
    authorize!(:update, @article_image)
    @article_image.move(params[:direction])
    redirect_to article_path(@article_image.article, anchor: 'bilder')
  end

  protected

  def article_image_params = {}
end
