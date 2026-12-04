# frozen_string_literal: true

# Eine Textfassung (Version) eines Artikels: hochgeladene Datei (Word/odt, wird in HTML umgewandelt)
# oder im Browser bearbeiteter Text.
class ArticleFile < ApplicationRecord
  CONTENT_TYPES = {
    'application/msword' => 'Word',
    'application/x-ole-storage' => 'Word', # so erkennt Marcel manche .doc-Dateien
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' => 'Word',
    'application/vnd.oasis.opendocument.text' => 'OpenDocument',
  }.freeze
  EXTENSIONS = %w[.doc .docx .odt].freeze
  ACCEPT = EXTENSIONS.join(',')
  MAX_SIZE = 20.megabytes

  enum :source, { upload: 'upload', browser: 'browser' }, default: :upload, validate: true

  belongs_to :article, touch: true
  belongs_to :user
  has_one_attached :file

  auto_strip_attributes :note

  validates :file, attached: { content_types: CONTENT_TYPES.keys, max_size: MAX_SIZE }, if: :upload?, on: :create
  validate :file_extension, if: -> { upload? && file.attached? }, on: :create
  validates :content_html, presence: true, if: :browser?
  before_validation { self.content_html = ArticleText.sanitize(content_html) if browser? }

  schema_validations

  # nach dem Hochladen der Datei (Active Storage lädt in seinem after_commit hoch, daher danach definiert)
  after_create_commit { ConvertArticleFileJob.perform_later(self) if upload? }

  def type_label = CONTENT_TYPES[file.content_type]

  def conversion_pending? = upload? && content_html.blank? && conversion_error.blank?

  def convert!
    file.open do |tempfile|
      html = ArticleText.convert(tempfile.path, extension: file.filename.extension_with_delimiter,
                                                sections: article.layout_sections?)
      update!(content_html: html, conversion_error: nil)
    end
  rescue ArticleText::ConversionError => e
    update!(conversion_error: e.message.first(500))
  end

  private

  # LibreOffice erkennt das Format an der Endung, deshalb muss sie zum Inhalt passen
  def file_extension
    return if EXTENSIONS.include?(file.filename.extension_with_delimiter.downcase)

    errors.add(:file, :content_type_invalid)
  end
end
