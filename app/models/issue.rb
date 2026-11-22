# frozen_string_literal: true

# Ausgabe des Dorfboten, z. B. „03/2027“
class Issue < ApplicationRecord
  PAGE_COUNT = 16
  PAGES = (1..PAGE_COUNT)

  has_many :articles, dependent: :restrict_with_error
  has_one_attached :draft_pdf

  auto_strip_attributes :title

  schema_validations

  scope :sorted, -> { order(Arel.sql('published_on DESC NULLS FIRST'), created_at: :desc) }

  def page_plan = PagePlan.new(self)

  def draft_pending?
    draft_requested_at.present? && (draft_generated_at.nil? || draft_generated_at < draft_requested_at)
  end

  def request_draft!
    update!(draft_requested_at: Time.current)
    GenerateDraftJob.perform_later(self)
  end

  # Monat für Kopfzeilen, z. B. „September 2026“
  def month_label = published_on && I18n.l(published_on, format: '%B %Y')

  def to_s = title
end
