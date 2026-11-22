# frozen_string_literal: true

# Basis für Admin-Bereiche (u. a. mission_control-jobs unter /admin-jobs)
class AdminController < ApplicationController
  before_action { raise CanCan::AccessDenied unless current_user&.admin? }

  protected

  def skip_authorization? = true
end
