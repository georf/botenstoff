# frozen_string_literal: true

# Propshaft serves everything below app/assets/* and vendor/assets/* with a digest. Sass sources are only read by
# dartsass-rails at build time.
Rails.application.config.assets.excluded_paths += %w[app/assets/stylesheets vendor/assets/stylesheets]
                                                  .map { |path| Rails.root.join(path) }

# Dart Sass (dartsass-rails): app/assets/stylesheets/application.scss → app/assets/builds/application.css
Rails.application.config.dartsass.builds = { 'application.scss' => 'application.css' }
# Bootstrap 5.3 only works with @import (module support: Bootstrap 6), so the import deprecation is silenced.
Rails.application.config.dartsass.build_options += %w[
  --load-path=vendor/assets/stylesheets --quiet-deps --silence-deprecation=import
]
