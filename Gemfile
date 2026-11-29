# frozen_string_literal: true

source 'https://rubygems.org'

gem 'rails', '~> 8.1.4'

gem 'pg' # postgres adapter
gem 'puma' # webserver
gem 'bcrypt' # password hashes (has_secure_password)
gem 'bootsnap', require: false # Reduces boot times through caching; required in config/boot.rb

gem 'propshaft' # asset pipeline (digests, no bundling)
gem 'dartsass-rails' # sass builds via dart sass (bootstrap 5 is vendored in vendor/assets/stylesheets)
gem 'importmap-rails' # es modules without bundler (app/javascript)
gem 'turbo-rails' # hotwire: page accelerator
gem 'stimulus-rails' # hotwire: small js controllers
gem 'haml-rails' # haml templating
gem 'simple_form' # form helper
gem 'action_text-trix' # rich text editor Trix (without Action Text)
gem 'rails-i18n' # german translations of rails

gem 'cancancan' # abilities
gem 'generated_schema_validations' # validate models by schema
gem 'auto_strip_attributes' # remove whitespaces and change to nil
gem 'valid_email2' # validate emails
gem 'image_processing' # active storage variants
gem 'prawn' # Entwurf-PDF (Satz in Ruby)
gem 'text-hyphen' # Silbentrennung für den Entwurf
gem 'diff-lcs' # Wortvergleich zwischen Textfassungen
gem 'rubyzip' # ZIP und docx für die Druckerei
gem 'ruby-vips' # Bildverarbeitung mit libvips (Maße, Vorschaubilder)

gem 'solid_queue' # background jobs
gem 'mission_control-jobs' # control page for background jobs
gem 'rails_log_parser' # to analyse log

group :development, :test do
  gem 'debug' # debugger
  gem 'brakeman', require: false # static security analysis
  gem 'bundler-audit', require: false # gems with known security issues
  gem 'ruby_audit', require: false # ruby and rubygems with known security issues
  gem 'rubocop', require: false
  gem 'rubocop-performance', require: false
  gem 'rubocop-rails', require: false
  gem 'rubocop-rspec', require: false
  gem 'rubocop-rspec_rails', require: false
  gem 'rubocop-factory_bot', require: false
  gem 'rspec-rails' # test framework
  gem 'factory_bot_rails' # factories for models
  gem 'simplecov', require: false # test coverage
end

group :development do
  gem 'web-console' # console on exception pages
  gem 'capistrano3_featureset' # deployment
end
