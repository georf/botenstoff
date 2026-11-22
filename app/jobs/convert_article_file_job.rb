# frozen_string_literal: true

# Wandelt eine hochgeladene Textfassung per LibreOffice in HTML um (dauert einige Sekunden).
class ConvertArticleFileJob < ApplicationJob
  limits_concurrency to: 1, key: 'libreoffice', duration: 5.minutes

  def perform(article_file)
    article_file.convert!
  end
end
