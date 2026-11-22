# frozen_string_literal: true

# Benutzerverwaltung (nur Admins). Kein Registrieren.
class UsersController < ApplicationController
  load_and_authorize_resource

  def index
    @users = @users.sorted
  end

  def new; end

  def edit; end

  def create
    if @user.save
      redirect_to users_path, notice: t('.done')
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    attributes = user_params
    attributes = attributes.except(:password, :password_confirmation) if attributes[:password].blank?
    attributes = attributes.except(:admin, :active) if @user == current_user
    if @user.update(attributes)
      redirect_to users_path, notice: t('.done')
    else
      render :edit, status: :unprocessable_content
    end
  end

  protected

  def user_params
    params.expect(user: %i[name email_address admin active password password_confirmation])
  end
end
