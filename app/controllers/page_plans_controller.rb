# frozen_string_literal: true

# Seitenplan einer Ausgabe: Beiträge Seiten zuordnen (Seite von/bis), Kurznamen für Dateinamen
class PagePlansController < ApplicationController
  before_action do
    @issue = Issue.find(params[:issue_id])
    authorize!(:update, @issue)
  end

  def show
    @page_plan = @issue.page_plan
  end

  def update
    articles = @issue.articles.index_by { |article| article.id.to_s }
    plan_params.each do |id, attributes|
      articles[id]&.assign_attributes(attributes)
    end
    @invalid = articles.values.reject(&:valid?)
    if @invalid.empty?
      Article.transaction { articles.each_value(&:save!) }
      redirect_to issue_page_plan_path(@issue), notice: t('.done')
    else
      @page_plan = PagePlan.new(@issue, articles: articles.values)
      render :show, status: :unprocessable_content
    end
  end

  protected

  def plan_params
    articles = params.fetch(:articles, {})
    articles.permit(articles.keys.index_with do
      %i[page_from page_to short_name columns layout_style tightening]
    end).to_h.transform_values do |attributes|
      attributes.transform_values(&:presence)
    end
  end
end
