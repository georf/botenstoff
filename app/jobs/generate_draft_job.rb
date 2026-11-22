# frozen_string_literal: true

# Erzeugt das Entwurf-PDF einer Ausgabe (dauert je nach Bildern einige Sekunden bis Minuten)
class GenerateDraftJob < ApplicationJob
  limits_concurrency to: 1, key: ->(issue) { "draft-#{issue.id}" }, duration: 15.minutes

  def perform(issue)
    result = DraftRenderer.new(issue).call
    issue.draft_pdf.attach(io: StringIO.new(result.pdf), filename: "Entwurf_#{issue.title.parameterize}.pdf",
                           content_type: 'application/pdf')
    issue.update!(draft_generated_at: Time.current, draft_warnings: result.warnings)
  rescue DraftRenderer::Error => e
    issue.update!(draft_generated_at: Time.current, draft_warnings: [I18n.t('draft.failed', error: e.message)])
  end
end
