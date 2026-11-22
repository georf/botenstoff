# frozen_string_literal: true

# Entwurf-PDF einer Ausgabe: anzeigen, neu erzeugen, herunterladen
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
    end
  end

  def create
    @issue.request_draft!
    redirect_to issue_draft_path(@issue), notice: t('.started')
  end
end
