# frozen_string_literal: true

# Zulieferung an die Druckerei: Prüfseite und ZIP mit Texten (docx), Fotos und Checkliste
class PrintDeliveriesController < ApplicationController
  ZIP_DIRECTORY = Rails.root.join('tmp/print_deliveries')

  before_action do
    @issue = Issue.find(params[:issue_id])
    authorize!(:read, @issue)
    @print_delivery = PrintDelivery.new(@issue)
  end

  def show
    respond_to do |format|
      format.html
      format.zip { send_zip }
    end
  end

  protected

  def send_zip
    FileUtils.mkdir_p(ZIP_DIRECTORY)
    remove_old_zips
    path = ZIP_DIRECTORY.join("#{SecureRandom.uuid}.zip")
    @print_delivery.write_zip(path)
    send_file path, filename: @print_delivery.zip_filename, type: 'application/zip', disposition: :attachment
  end

  # ZIP-Dateien werden nach dem Ausliefern nicht sofort gelöscht (send_file liest sie noch), sondern beim
  # nächsten Download, wenn sie älter als eine Stunde sind
  def remove_old_zips
    ZIP_DIRECTORY.glob('*.zip').each do |file|
      file.delete if file.mtime < 1.hour.ago
    rescue Errno::ENOENT
      nil
    end
  end
end
