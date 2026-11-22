# frozen_string_literal: true

set :application, 'botenstoff'
set :repo_url, 'git@github.com:TODO/botenstoff.git' # TODO: Repo steht noch nicht fest
set :deploy_to, '/srv/botenstoff'

set :ruby_version, File.read(File.expand_path('../mise.toml', __dir__))[/ruby\s*=\s*"([^"]+)"/, 1]
set :migration_servers, -> { release_roles(fetch(:migration_role)) }

set :bundle_jobs, 1
set :systemd_usage, true
set :enable_puma, true
set :enable_solid_queue, true

# uploads of Active Storage
append :linked_dirs, 'storage'

after 'featureset:puma_reload', 'featureset:generate_static_500_html'
