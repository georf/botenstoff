# frozen_string_literal: true

RailsLogParser::Parser.log_path = ENV.fetch('LOG_PATH') { Rails.root.join("log/#{Rails.env}.log").to_s }
