# frozen_string_literal: true

class AddSizeToArticleImages < ActiveRecord::Migration[8.1]
  def change
    # Größe im Entwurf: small, medium, large (maximale Bildhöhe)
    add_column :article_images, :size, :string, null: false, default: 'medium', limit: 20
  end
end
