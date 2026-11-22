# frozen_string_literal: true

# Ausgabe des Dorfboten, z. B. „03/2027“
class Issue < ApplicationRecord
  PAGE_COUNT = 16
  PAGES = (1..PAGE_COUNT)

  has_many :articles, dependent: :restrict_with_error

  auto_strip_attributes :title

  schema_validations

  scope :sorted, -> { order(Arel.sql('published_on DESC NULLS FIRST'), created_at: :desc) }

  def page_plan = PagePlan.new(self)

  def to_s = title
end
