# frozen_string_literal: true

# Erster Administrator, z. B.:
#   ADMIN_NAME='Georg' ADMIN_EMAIL='…' ADMIN_PASSWORD='…' bin/rails db:seed
if User.none? && ENV['ADMIN_EMAIL'].present?
  User.create!(
    name: ENV.fetch('ADMIN_NAME', 'Administrator'),
    email_address: ENV.fetch('ADMIN_EMAIL'),
    password: ENV.fetch('ADMIN_PASSWORD'),
    admin: true,
  )
end
