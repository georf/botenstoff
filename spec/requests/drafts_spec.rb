# frozen_string_literal: true

RSpec.describe 'Drafts' do
  let(:issue) { create(:issue) }

  before { sign_in(create(:user)) }

  it 'generates, shows and delivers the draft' do
    get issue_draft_path(issue)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Es wurde noch kein Entwurf erzeugt.')

    post issue_draft_path(issue)
    expect(response).to redirect_to(issue_draft_path(issue))
    expect(GenerateDraftJob).to have_been_enqueued.with(issue)
    get issue_draft_path(issue)
    expect(response.body).to include('Der Entwurf wird gerade erzeugt.')

    allow(DraftRenderer).to receive(:new).and_return(
      instance_double(DraftRenderer, call: DraftRenderer::Result.new(pdf: '%PDF-1.4 test', warnings: ['Achtung'])),
    )
    perform_enqueued_jobs
    get issue_draft_path(issue)
    expect(response.body).to include('Achtung', '<iframe', 'Entwurf herunterladen')

    get issue_draft_path(issue, format: :pdf)
    expect(response.body).to eq('%PDF-1.4 test')
    expect(response.headers['Content-Disposition']).to start_with('inline')
  end

  it 'delivers the draft as Word file' do
    create(:article_file, article: create(:article, issue:, page_from: 1), content_html: '<p>Hallo</p>')
    get issue_draft_path(issue)
    expect(response.body).to include('Entwurf als Word-Datei (docx)')

    get issue_draft_path(issue, format: :docx)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('application/vnd.openxmlformats-officedocument.wordprocessingml.document')
    expect(response.headers['Content-Disposition']).to include('attachment', 'Entwurf_')
    expect(response.body).to start_with('PK')
  end

  it 'stores errors of the renderer' do
    allow(DraftRenderer).to receive(:new).and_raise(DraftRenderer::Error, 'kaputt')
    GenerateDraftJob.perform_now(issue)
    expect(issue.reload.draft_warnings).to eq(['Der Entwurf konnte nicht erzeugt werden: kaputt'])
    expect(issue).not_to be_draft_pending
  end
end
