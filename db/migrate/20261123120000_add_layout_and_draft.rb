# frozen_string_literal: true

class AddLayoutAndDraft < ActiveRecord::Migration[8.1]
  def change
    # Layout im Entwurf: Spaltenzahl je Artikel, Position der Bilder im Text (nach Absatz N, leer = automatisch)
    add_column :articles, :columns, :integer, null: false, default: 3
    add_column :article_images, :paragraph, :integer

    # Entwurf-PDF je Ausgabe (Datei per Active Storage)
    add_column :issues, :draft_requested_at, :datetime
    add_column :issues, :draft_generated_at, :datetime
    add_column :issues, :draft_warnings, :jsonb, null: false, default: []
  end
end
