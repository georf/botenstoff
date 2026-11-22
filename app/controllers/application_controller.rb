# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern

  helper_method :current_user
  check_authorization unless: :skip_authorization?

  rescue_from CanCan::AccessDenied do
    redirect_to root_path, alert: t('application.access_denied')
  end

  protected

  def current_user = Current.user

  def current_ability
    @current_ability ||= Ability.new(current_user)
  end

  def skip_authorization? = false
end
