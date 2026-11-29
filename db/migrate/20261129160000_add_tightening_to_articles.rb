# frozen_string_literal: true

class AddTighteningToArticles < ActiveRecord::Migration[8.1]
  def change
    # Text gedrängt im Entwurf: höchstens so viel Prozent engere Laufweite, um Zeilen zu sparen (0 bis 4)
    add_column :articles, :tightening, :integer, null: false, default: 0
  end
end
