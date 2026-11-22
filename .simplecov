# frozen_string_literal: true

SimpleCov.start 'rails' do
  add_filter '/app/models/concerns/schema_validations.rb'
end
