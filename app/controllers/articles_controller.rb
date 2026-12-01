# frozen_string_literal: true

class ArticlesController < ApplicationController
  include ArticlePage

  load_and_authorize_resource :issue, only: %i[new create]
  load_and_authorize_resource through: :issue, only: %i[new create]
  load_and_authorize_resource except: %i[new create]

  def show
    load_article_page(@article)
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

  # Reihenfolge der auf einer Seite beginnenden Beiträge (Seitenplan)
  def move
    @article.move(params[:direction])
    redirect_to issue_page_plan_path(@article.issue, anchor: "seite-#{@article.page_from}")
  end

  def update
    if @article.update(article_params)
      redirect_to @article, notice: t('.done')
    else
      render :edit, status: :unprocessable_content
    end
  end

  # löscht den Artikel mit allen Textfassungen und Bildern
  def destroy
    @article.destroy!
    redirect_to issue_path(@article.issue), notice: t('.done', title: @article.title)
  end

  protected

  def article_params
    params.expect(article: %i[title short_name issue_id])
  end
end
