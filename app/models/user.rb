# frozen_string_literal: true

class User < ApplicationRecord
  MIN_PASSWORD_LENGTH = 8

  has_secure_password
  has_many :sessions, dependent: :destroy

  normalizes :email_address, with: ->(email) { email.strip.downcase }
  auto_strip_attributes :name

  validates :email_address, 'valid_email_2/email': true
  validates :password, length: { minimum: MIN_PASSWORD_LENGTH }, allow_nil: true

  schema_validations

  scope :sorted, -> { order(:name) }
  scope :active, -> { where(active: true) }

  def self.authenticate_active(email_address:, password:)
    user = authenticate_by(email_address:, password:)
    user if user&.active?
  end

  def to_s = name
end
