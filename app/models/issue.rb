# frozen_string_literal: true

# Ausgabe des Dorfboten, z. B. „03/2027“
class Issue < ApplicationRecord
  has_many :articles, dependent: :restrict_with_error

  auto_strip_attributes :title

  schema_validations

  scope :sorted, -> { order(Arel.sql('published_on DESC NULLS FIRST'), created_at: :desc) }

  def to_s = title
end
