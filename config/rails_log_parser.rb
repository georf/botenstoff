# frozen_string_literal: true

RailsLogParser.configure do |parser|
  parser.ignore_lines = [
    /SolidQueue.* Fail claimed jobs .* job_ids: \[\], process_ids: \[\]/,
    /Rack::Multipart::EmptyContentError/,
    /ActionController::BadRequest/,
    /Discarded .+ due to a ActiveJob::DeserializationError/,
    /Discarded .+ due to a ActiveRecord::RecordNotFound/,
    /ArgumentError \(invalid byte sequence in UTF-8\)/,
  ]
end
