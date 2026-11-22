# frozen_string_literal: true

RSpec.describe 'Errors' do
  %w[not_found unprocessable_entity internal_server_error].each do |path|
    it "renders #{path}" do
      get "/#{path}"
      expect(response.body).to include('Zur Startseite')
      get "/#{path}?generation=1"
      expect(response).to have_http_status(:ok)
    end
  end
end
