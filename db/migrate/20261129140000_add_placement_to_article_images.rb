# frozen_string_literal: true

class AddPlacementToArticleImages < ActiveRecord::Migration[8.1]
  def change
    # Platzierung im Entwurf: here (genau nach dem Absatz), top/bottom (Anfang/Ende der Spalte dieses Absatzes)
    add_column :article_images, :placement, :string, null: false, default: 'here', limit: 20
  end
end
