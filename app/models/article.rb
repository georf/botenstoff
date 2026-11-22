# frozen_string_literal: true

class Article < ApplicationRecord
  belongs_to :issue
  belongs_to :created_by, class_name: 'User'
  has_many :article_files, -> { order(created_at: :desc, id: :desc) }, dependent: :restrict_with_error,
                                                                       inverse_of: :article
  has_many :images, -> { order(:created_at, :id) }, dependent: :restrict_with_error, inverse_of: :article

  auto_strip_attributes :title

  schema_validations

  scope :sorted, -> { order(:title) }

  def latest_article_file = article_files.first

  def images_with_problems = images.select(&:problems?)

  def to_s = title
end
