# frozen_string_literal: true

RSpec.describe 'Errors' do
  %w[not_found unprocessable_entity internal_server_error].each do |path|
    it "renders #{path}" do
      get "/#{path}"
      expect(response.body).to include('Zur Startseite')
      get "/#{path}?generation=1"
      expect(response).to have_http_status(:ok)
    end

    it "renders #{path} as text" do
      get "/#{path}.txt"
      expect(response.media_type).to eq('text/plain')
      expect(response.body).not_to include('<html')
    end
  end
end
