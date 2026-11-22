# frozen_string_literal: true

RSpec.describe 'Users and account' do
  let(:admin) { create(:user, :admin) }
  let(:editor) { create(:user) }

  it 'lets admins manage users' do
    sign_in(admin)
    get users_path
    expect(response).to have_http_status(:ok)

    post users_path, params: { user: { name: 'Neu', email_address: ' Neu@Example.com ', password: 'passwort1',
                                       password_confirmation: 'passwort1' } }
    expect(response).to redirect_to(users_path)
    user = User.find_by(email_address: 'neu@example.com')
    expect(user).to have_attributes(name: 'Neu', admin: false, active: true)

    get edit_user_path(user)
    expect(response).to have_http_status(:ok)
    patch user_path(user), params: { user: { name: 'Neuer Name', password: '', password_confirmation: '' } }
    expect(user.reload.name).to eq('Neuer Name')
    expect(user.authenticate('passwort1')).to be_truthy

    patch user_path(user), params: { user: { password: 'anderes1', password_confirmation: 'anderes1' } }
    expect(user.reload.authenticate('anderes1')).to be_truthy
  end

  it 'does not let admins lock themselves out' do
    sign_in(admin)
    patch user_path(admin), params: { user: { admin: '0', active: '0' } }
    expect(admin.reload).to have_attributes(admin: true, active: true)
  end

  it 'denies the user management to editors' do
    sign_in(editor)
    get users_path
    expect(response).to redirect_to(root_path)
    patch user_path(editor), params: { user: { admin: '1' } }
    expect(editor.reload.admin).to be(false)
    get '/admin-jobs'
    expect(response).to redirect_to(root_path)
  end

  it 'lets users change their own password' do
    sign_in(editor)
    get edit_account_path
    expect(response).to have_http_status(:ok)

    patch account_path, params: { user: { password_challenge: 'falsch', password: 'neuesPW1',
                                          password_confirmation: 'neuesPW1' } }
    expect(response).to have_http_status(:unprocessable_content)

    patch account_path, params: { user: { password_challenge: 'geheim123', password: 'kurz',
                                          password_confirmation: 'kurz' } }
    expect(response).to have_http_status(:unprocessable_content)

    patch account_path, params: { user: { password_challenge: 'geheim123', password: 'neuesPW1',
                                          password_confirmation: 'neuesPW1' } }
    expect(response).to redirect_to(root_path)
    expect(editor.reload.authenticate('neuesPW1')).to be_truthy
  end
end
