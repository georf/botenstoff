# frozen_string_literal: true

class AddContentToArticleFiles < ActiveRecord::Migration[8.1]
  def change
    # upload: Word-/odt-Datei, Text wird per LibreOffice in HTML umgewandelt; browser: im Browser bearbeitet
    add_column :article_files, :source, :string, null: false, default: 'upload', limit: 20
    add_column :article_files, :content_html, :text
    add_column :article_files, :conversion_error, :string, limit: 500
  end
end
