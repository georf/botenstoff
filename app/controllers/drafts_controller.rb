# frozen_string_literal: true

# Entwurf-PDF einer Ausgabe: anzeigen, neu erzeugen, herunterladen; als Word-Datei aus dem aktuellen Stand
class DraftsController < ApplicationController
  include FileDelivery

  before_action do
    @issue = Issue.find(params[:issue_id])
    authorize!(action_name == 'create' ? :update : :read, @issue)
  end

  def show
    respond_to do |format|
      format.html { @page_plan = @issue.page_plan }
      format.pdf do
        raise ActiveRecord::RecordNotFound unless @issue.draft_pdf.attached?

        deliver_blob(@issue.draft_pdf.blob, disposition: params[:download] ? :attachment : :inline)
      end
      format.docx do
        docx = DraftDocx.new(@issue)
        send_data docx.to_s, filename: docx.filename, type: Mime[:docx], disposition: :attachment
      end
    end
  end

  def create
    @issue.request_draft!
    redirect_to issue_draft_path(@issue), notice: t('.started')
  end
end
