# frozen_string_literal: true

RSpec.describe 'Page plans' do
  let(:issue) { create(:issue) }
  let!(:leser) { create(:article, issue:, title: 'Leitartikel') }
  let!(:ferien) { create(:article, issue:, title: 'Ferienspiele') }

  before { sign_in(create(:user)) }

  it 'shows and saves the page plan' do
    get issue_page_plan_path(issue)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Seitenplan', 'Seite 16', 'Noch leere Seiten', 'Text gedrängt', 'bis 3 %')

    patch issue_page_plan_path(issue), params: { articles: {
      leser.id => { page_from: '1', page_to: '', short_name: 'Urlaub', columns: '2', tightening: '3' },
      ferien.id => { page_from: '1', page_to: '2', short_name: '' },
    } }
    expect(response).to redirect_to(issue_page_plan_path(issue))
    expect(leser.reload).to have_attributes(page_from: 1, page_to: nil, short_name: 'Urlaub', page_position: 1,
                                            columns: 2, tightening: 3)
    expect(ferien.reload).to have_attributes(page_from: 1, page_to: 2, short_name: nil, page_position: 2)

    get issue_page_plan_path(issue)
    expect(response.body).to include('läuft bis Seite 2', '(Fortsetzung von Seite 1)')
    get issue_path(issue)
    expect(response.body).to include('Seite 1 · Beitrag 2')
    get article_path(ferien)
    expect(response.body).to include('Seite 1 · Beitrag 2')
  end

  it 'shows invalid entries' do
    patch issue_page_plan_path(issue), params: { articles: { leser.id => { page_from: '5', page_to: '3' } } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Leitartikel: bis Seite darf nicht vor der ersten Seite liegen')
    expect(leser.reload.page_from).to be_nil
  end

  it 'moves articles on a page' do
    leser.update!(page_from: 1)
    ferien.update!(page_from: 1)
    patch move_article_path(ferien, direction: :up)
    expect(response).to redirect_to(issue_page_plan_path(issue, anchor: 'seite-1'))
    expect(issue.page_plan.number_for(ferien.reload)).to eq(1)
  end
end
