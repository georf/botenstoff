# frozen_string_literal: true

# Eigenes Konto: Passwort ändern
class AccountsController < ApplicationController
  before_action { authorize!(:change_password, current_user) }

  def edit
    @user = current_user
  end

  def update
    @user = current_user
    if !@user.authenticate(params.dig(:user, :password_challenge).to_s)
      @user.errors.add(:password_challenge, :invalid)
      render :edit, status: :unprocessable_content
    elsif password_params[:password].blank?
      @user.errors.add(:password, :blank)
      render :edit, status: :unprocessable_content
    elsif @user.update(password_params)
      @user.sessions.where.not(id: Current.session.id).destroy_all
      redirect_to root_path, notice: t('.done')
    else
      render :edit, status: :unprocessable_content
    end
  end

  protected

  def password_params
    params.expect(user: %i[password password_confirmation])
  end
end
