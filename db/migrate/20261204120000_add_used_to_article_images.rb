# frozen_string_literal: true

class AddUsedToArticleImages < ActiveRecord::Migration[8.1]
  def change
    # false: Bild bleibt im Artikel, kommt aber nicht in Entwurf und Zulieferung an die Druckerei
    add_column :article_images, :used, :boolean, null: false, default: true
  end
end
