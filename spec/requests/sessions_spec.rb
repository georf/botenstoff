# frozen_string_literal: true

RSpec.describe 'Sessions' do
  let(:user) { create(:user) }

  it 'redirects to the login when not signed in' do
    get root_path
    expect(response).to redirect_to(new_session_path)
    follow_redirect!
    expect(response.body).to include('Anmelden')
  end

  it 'signs in and returns to the requested page' do
    issue = create(:issue)
    get issue_path(issue)
    sign_in(user)
    expect(response).to redirect_to(issue_url(issue))
  end

  it 'rejects wrong passwords' do
    sign_in(user, password: 'falsch')
    expect(response).to redirect_to(new_session_path)
    expect(flash[:alert]).to eq('E-Mail-Adresse oder Passwort ist falsch.')
  end

  it 'rejects inactive users and ends their sessions' do
    sign_in(user)
    user.update!(active: false)
    get root_path
    expect(response).to redirect_to(new_session_path)

    sign_in(user)
    expect(flash[:alert]).to eq('E-Mail-Adresse oder Passwort ist falsch.')
  end

  it 'signs out' do
    sign_in(user)
    delete session_path
    expect(response).to redirect_to(new_session_path)
    get root_path
    expect(response).to redirect_to(new_session_path)
  end
end
