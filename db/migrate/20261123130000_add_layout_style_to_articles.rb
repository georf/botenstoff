# frozen_string_literal: true

class AddLayoutStyleToArticles < ActiveRecord::Migration[8.1]
  def change
    # Darstellung im Entwurf: normal, box (grüner Kasten, z. B. Geburten, Impressum), list (kompakt, z. B. Jubilare)
    add_column :articles, :layout_style, :string, null: false, default: 'normal', limit: 20
  end
end
