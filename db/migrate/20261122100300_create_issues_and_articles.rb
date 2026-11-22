# frozen_string_literal: true

class CreateIssuesAndArticles < ActiveRecord::Migration[8.1]
  def change
    create_table :issues do |t|
      t.string :title, null: false, limit: 100
      t.date :published_on
      t.timestamps
    end
    add_index :issues, :title, unique: true

    create_table :articles do |t|
      t.references :issue, null: false, foreign_key: true
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false, limit: 200
      t.timestamps
    end

    create_table :article_files do |t|
      t.references :article, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :note, null: false, limit: 200
      t.timestamps
    end

    create_table :images do |t|
      t.references :article, null: false, foreign_key: true
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.string :photographer, limit: 200
      t.text :caption
      t.timestamps
    end

    create_table :image_versions do |t|
      t.references :image, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :note, limit: 200
      t.integer :width, null: false
      t.integer :height, null: false
      t.timestamps
    end
  end
end
