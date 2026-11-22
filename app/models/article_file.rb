# frozen_string_literal: true

# Eine hochgeladene Textfassung (Version) eines Artikels
class ArticleFile < ApplicationRecord
  CONTENT_TYPES = {
    'application/msword' => 'Word',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' => 'Word',
    'application/vnd.oasis.opendocument.text' => 'OpenDocument',
    'application/pdf' => 'PDF',
  }.freeze
  ACCEPT = '.doc,.docx,.odt,.pdf'
  MAX_SIZE = 20.megabytes

  belongs_to :article, touch: true
  belongs_to :user
  has_one_attached :file

  auto_strip_attributes :note

  validates :file, attached: { content_types: CONTENT_TYPES.keys, max_size: MAX_SIZE }

  schema_validations

  def type_label = CONTENT_TYPES[file.content_type]
end
