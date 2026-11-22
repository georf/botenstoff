# frozen_string_literal: true

class ErrorsController < ApplicationController
  allow_unauthenticated_access
  before_action { request.format = :html unless request.format&.text? }

  def not_found
    render(status: status_or_ok_on_generation(:not_found))
  end

  def unacceptable
    render(status: status_or_ok_on_generation(:unprocessable_content))
  end

  def internal_server_error
    render(status: status_or_ok_on_generation(:internal_server_error))
  end

  protected

  def skip_authorization? = true

  # ?generation=1: static public/500.html is generated on deployment (featureset:generate_static_500_html)
  def status_or_ok_on_generation(key)
    params[:generation].present? ? :ok : key
  end
end
