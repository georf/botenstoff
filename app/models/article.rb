# frozen_string_literal: true

class Article < ApplicationRecord
  SHORT_NAME_FORMAT = /\A[[:alnum:]-]+\z/
  COLUMNS = [3, 2, 1, 4].freeze
  # Text gedrängt: höchstens so viel Prozent engere Laufweite, um Zeilen zu sparen (siehe DraftLayout::Flow)
  TIGHTENINGS = (0..4).to_a.freeze
  SHORT_NAME_IGNORED_WORDS = %w[der die das ein eine einer unser unsere unseren und mit von zum zur im am an].freeze

  # photos_right: Fotos untereinander in der rechten Spalte, Text in den übrigen Spalten (Leitartikel auf Seite 1)
  # sections: Veranstaltungskalender, kurze ganz fette Absätze sind Rubriken mit Strich über die ganze Breite
  enum :layout_style,
       { normal: 'normal', box: 'box', list: 'list', photos_right: 'photos_right', sections: 'sections' },
       prefix: :layout, validate: true

  belongs_to :issue
  belongs_to :created_by, class_name: 'User'
  # Löschen des Artikels löscht alle Textfassungen und eigenen Bilder (auch aus Artikeln, die sie übernommen haben)
  # und die Verwendungen übernommener Bilder
  has_many :article_files, -> { order(created_at: :desc, id: :desc) }, dependent: :destroy, inverse_of: :article
  # eigene Bilder (hier hochgeladen)
  has_many :images, -> { order(:created_at, :id) }, dependent: :destroy, inverse_of: :article
  # alle Bilder im Artikel (eigene und übernommene, auch nicht verwendete) in Reihenfolge F1, F2, …
  has_many :article_images, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :article
  # davon die, die in Entwurf und Zulieferung kommen (ohne die als „nicht verwenden“ markierten)
  has_many :used_article_images, -> { used.order(:position, :id) }, class_name: 'ArticleImage',
                                                                    inverse_of: :article, dependent: nil
  has_many :used_images, through: :used_article_images, source: :image

  auto_strip_attributes :title, :short_name

  validates :page_from, :page_to, inclusion: { in: Issue::PAGES }, allow_nil: true
  validates :page_from, presence: true, if: :page_to
  validate { errors.add(:page_to, :before_page_from) if page_from && page_to && page_to < page_from }
  validates :short_name, format: { with: SHORT_NAME_FORMAT }, allow_nil: true
  validates :columns, inclusion: { in: COLUMNS }
  validates :tightening, inclusion: { in: TIGHTENINGS }
  before_save :place_at_end_of_page, if: :page_from_changed?

  schema_validations

  scope :sorted, -> { order(:title) }
  scope :planned, -> { where.not(page_from: nil) }
  scope :unplanned, -> { where(page_from: nil) }
  scope :plan_sorted, -> { order(Arel.sql('page_from NULLS LAST'), :page_position, :title) }

  def latest_article_file = article_files.first

  def images_with_problems = used_images.select(&:problems?)

  def planned? = page_from.present?

  def last_page = page_to || page_from

  # läuft von einer früheren Seite auf diese Seite weiter
  def continued_on?(page) = planned? && page > page_from && page <= last_page

  # Name für Dateien der Druckerei, z. B. „Ferienspiele“ in „Seite03_Beitrag2_T1_Ferienspiele.docx“
  def file_short_name
    short_name.presence || suggested_short_name
  end

  def suggested_short_name
    words = title.to_s.scan(/[[:alnum:]]+/)
    word = words.find { |w| w.length >= 3 && SHORT_NAME_IGNORED_WORDS.exclude?(w.downcase) } || words.first
    word.to_s.first(20).presence || "Artikel#{id}"
  end

  # in der Reihenfolge der auf derselben Seite beginnenden Beiträge nach oben/unten
  def move(direction)
    siblings = issue.articles.where(page_from:).order(:page_position, :id).to_a
    index = siblings.index(self)
    target = direction.to_s == 'up' ? index.to_i - 1 : index.to_i + 1
    return if index.nil? || page_from.nil? || target.negative? || target >= siblings.size

    siblings[index], siblings[target] = siblings[target], siblings[index]
    transaction do
      siblings.each_with_index { |article, position| article.update_column(:page_position, position + 1) }
    end
  end

  # andere Artikel, die Bilder dieses Artikels übernommen haben (verlieren sie beim Löschen)
  def articles_borrowing_images
    Article.where(id: ArticleImage.where(image_id: images.select(:id)).where.not(article_id: id).select(:article_id))
           .sorted
  end

  def to_s = title

  private

  def place_at_end_of_page
    self.page_position = (issue.articles.where(page_from:).where.not(id:).maximum(:page_position) || 0) + 1 if page_from
    self.page_position = nil unless page_from
  end
end
