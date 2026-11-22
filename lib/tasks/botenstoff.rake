# frozen_string_literal: true

namespace :botenstoff do
  desc 'Hochgeladene Textfassungen ohne HTML (z. B. vor Einführung der Umwandlung) in HTML umwandeln'
  task convert_texts: :environment do
    ArticleFile.upload.where(content_html: nil, conversion_error: nil).find_each do |article_file|
      article_file.convert!
      puts "#{article_file.id}: #{article_file.conversion_error || 'ok'}"
    end
  end
end
