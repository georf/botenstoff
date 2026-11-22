# frozen_string_literal: true

RSpec.describe 'Print deliveries' do
  let(:issue) { create(:issue) }
  let(:article) { create(:article, issue:, title: 'Laternenumzug', page_from: 1, short_name: 'Laterne') }

  before do
    create(:article_file, article:, content_html: '<p>Text</p>')
    create(:image, article:)
    sign_in(create(:user))
  end

  it 'shows the files and warnings' do
    get issue_print_delivery_path(issue)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Seite01_Beitrag1_T1_Laterne.docx', 'Seite01_Beitrag1_F1_Laterne.jpg',
                                     'Noch leere Seiten: 2, 3')
  end

  it 'downloads the zip' do
    get issue_print_delivery_path(issue, format: :zip)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('application/zip')
    expect(response.headers['Content-Disposition']).to include('attachment', '.zip')
    Zip::File.open_buffer(response.body) do |zip|
      expect(zip.entries.map(&:name)).to include(a_string_ending_with('Seite01_Beitrag1_F1_Laterne.jpg'))
    end
  end
end
