# frozen_string_literal: true

class IssuesController < ApplicationController
  load_and_authorize_resource

  def index
    @issues = @issues.sorted.includes(:articles)
  end

  def show
    @page_plan = PagePlan.new(@issue, articles: @issue.articles.includes(:article_files, used_images: :image_versions))
    @articles = @page_plan.sorted_articles
  end

  def new; end

  def edit; end

  def create
    if @issue.save
      redirect_to @issue, notice: t('.done')
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @issue.update(issue_params)
      redirect_to @issue, notice: t('.done')
    else
      render :edit, status: :unprocessable_content
    end
  end

  protected

  def issue_params
    params.expect(issue: %i[title published_on])
  end
end
