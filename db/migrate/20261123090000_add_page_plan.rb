# frozen_string_literal: true

class AddPagePlan < ActiveRecord::Migration[8.1]
  def up
    # Seitenplan: Seite von/bis, Reihenfolge der auf einer Seite beginnenden Beiträge, Kurzname für Dateinamen
    add_column :articles, :page_from, :integer
    add_column :articles, :page_to, :integer
    add_column :articles, :page_position, :integer
    add_column :articles, :short_name, :string, limit: 40

    # Bilder in Artikeln (eigene und aus anderen Artikeln übernommene) mit Reihenfolge F1, F2, …
    create_table :article_images do |t|
      t.references :article, null: false, foreign_key: true
      t.references :image, null: false, foreign_key: true
      t.integer :position, null: false
      t.timestamps
    end
    add_index :article_images, %i[article_id image_id], unique: true

    execute <<~SQL.squish
      INSERT INTO article_images (article_id, image_id, position, created_at, updated_at)
      SELECT article_id, id, ROW_NUMBER() OVER (PARTITION BY article_id ORDER BY created_at, id), created_at, created_at
      FROM images
    SQL
  end

  def down
    drop_table :article_images
    remove_column :articles, :page_from
    remove_column :articles, :page_to
    remove_column :articles, :page_position
    remove_column :articles, :short_name
  end
end
