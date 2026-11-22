# frozen_string_literal: true

# Seitenplan einer Ausgabe: welche Beiträge auf welcher Seite beginnen oder weiterlaufen, und ihre Beitrag-Nummer
# nach dem Schema der Druckerei. Ein Beitrag, der von einer früheren Seite weiterläuft, zählt auf der neuen Seite
# als Beitrag 1 mit; die dort beginnenden Beiträge zählen danach weiter (Seite03_Beitrag2, wenn Beitrag 1 eine
# Fortsetzung ist).
class PagePlan
  Page = Data.define(:number, :continued, :starting) do
    def empty? = continued.empty? && starting.empty?
  end

  attr_reader :issue, :articles

  def initialize(issue, articles: issue.articles.to_a)
    @issue = issue
    @articles = articles
  end

  def pages
    @pages ||= Issue::PAGES.map do |number|
      continued = planned.select { |article| article.continued_on?(number) }
      starting = planned.select { |article| article.page_from == number }
      Page.new(number:, continued:, starting:)
    end
  end

  def page(number) = pages[number - 1]

  # Beitrag-Nummer auf der Startseite
  def number_for(article)
    return unless article.planned?

    page = page(article.page_from)
    page.continued.size + page.starting.index(article).to_i + 1
  end

  def planned
    @planned ||= articles.select(&:planned?).sort_by do |article|
      [article.page_from, article.page_position.to_i, article.id]
    end
  end

  def unplanned = articles.reject(&:planned?).sort_by(&:title)

  def empty_pages = pages.select(&:empty?).map(&:number)

  # Artikel in der Reihenfolge des Heftes, nicht eingeplante am Ende
  def sorted_articles = planned + unplanned
end
