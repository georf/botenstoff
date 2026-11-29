# frozen_string_literal: true

class AddCreditStyleToArticleImages < ActiveRecord::Migration[8.1]
  def change
    # Fotonachweis im Bild: white (weiße Schrift, Standard) oder dark (weiß auf dunklem Hintergrund, für helle Fotos)
    add_column :article_images, :credit_style, :string, null: false, default: 'white', limit: 20
  end
end
