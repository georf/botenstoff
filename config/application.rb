# frozen_string_literal: true

require_relative 'boot'

require 'rails'
# Pick the frameworks you want:
require 'active_model/railtie'
require 'active_job/railtie'
require 'active_record/railtie'
require 'active_storage/engine'
require 'action_controller/railtie'
# require "action_mailer/railtie" # no mails (DebugJob uses /usr/bin/mail)
# require "action_mailbox/engine"
# require "action_text/engine"
require 'action_view/railtie'
# require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Botenstoff
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    config.autoload_lib(ignore: %w[assets tasks])

    # Secrets come from ENV. Development and test use a fixed default, production must set SECRET_KEY_BASE
    # (assets:precompile also works with SECRET_KEY_BASE_DUMMY=1).
    if ENV['SECRET_KEY_BASE'].present?
      config.secret_key_base = ENV.fetch('SECRET_KEY_BASE')
    elsif Rails.env.local?
      config.secret_key_base = '3b1f0c6f4e5a7d2c9b8e1f0a6d4c3b2a1908f7e6d5c4b3a2918f7e6d5c4b3a29' \
                               '18f7e6d5c4b3a2918f7e6d5c4b3a2918f7e6d5c4b3a2918f7e6d5c4b3a2918f'
    end

    config.time_zone = 'Berlin'
    config.i18n.default_locale = :de
    config.i18n.available_locales = [:de]
    config.action_controller.include_all_helpers = false

    config.active_job.queue_adapter = :solid_queue
    config.solid_queue.shutdown_timeout = 30.seconds

    # dynamic error pages (ErrorsController)
    config.exceptions_app = routes

    config.mission_control.jobs.http_basic_auth_enabled = false
    config.mission_control.jobs.base_controller_class = 'AdminController'

    config.active_storage.variant_processor = :vips
    # files are only delivered by our own controllers (login required), see FileDelivery
    config.active_storage.draw_routes = false

    # E-Mail-Adressen per DNS prüfen (MX-, A- oder AAAA-Eintrag), nur in production an, siehe EmailValidator
    config.x.email_dns_check = false
    config.x.debug_email_address = ENV.fetch('DEBUG_EMAIL_ADDRESS', 'georf@georf.de')
    # LibreOffice wandelt hochgeladene Texte (doc, docx, odt) in HTML um, siehe ArticleText
    config.x.soffice_path = ENV.fetch('SOFFICE_PATH', 'soffice')
    # Schriften für das Entwurf-PDF (DejaVu Serif/Sans Condensed, Pakete fonts-dejavu-core und fonts-dejavu-extra),
    # siehe DraftLayout
    config.x.draft_fonts_dir = ENV.fetch('DRAFT_FONTS_DIR', '/usr/share/fonts/truetype/dejavu')

    config.generators do |g|
      g.system_tests    nil
      g.template_engine :haml
      g.test_framework  :rspec,
                        controller_specs: false,
                        fixtures: false,
                        routing_specs: false,
                        view_specs: false
      g.assets false
      g.helper false
    end
  end
end
