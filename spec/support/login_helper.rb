# frozen_string_literal: true

module LoginHelper
  def sign_in(user, password: 'geheim123')
    post session_path, params: { email_address: user.email_address, password: }
  end
end

RSpec.configure do |config|
  config.include LoginHelper, type: :request
end
