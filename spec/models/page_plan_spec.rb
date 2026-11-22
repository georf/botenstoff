# frozen_string_literal: true

RSpec.describe PagePlan do
  let(:issue) { create(:issue) }

  def article(title, from = nil, to = nil) = create(:article, issue:, title:, page_from: from, page_to: to)

  # wie Ausgabe 03/2026: Bürgermeister Seite 2–3, Ferienspiele beginnt auf Seite 3 als Beitrag 2
  it 'numbers articles like the printing house' do
    leser = article('An unsere Leserinnen und Leser!', 1)
    geburten = article('Geburten', 1)
    buergermeister = article('Liebe Bürgerinnen und Bürger', 2, 3)
    ferien = article('Ferienspiele', 3)
    feuerwehr = article('Ferien? Nicht ohne Feuerwehr', 4, 5)
    wurf = article('Wurfsendung', 5)
    offen = article('Noch offen')

    plan = issue.page_plan
    expect([leser, geburten, buergermeister, ferien, feuerwehr, wurf].map { plan.number_for(it) })
      .to eq([1, 2, 1, 2, 1, 2])
    expect(plan.number_for(offen)).to be_nil
    expect(plan.page(3)).to have_attributes(continued: [buergermeister], starting: [ferien])
    expect(plan.unplanned).to eq([offen])
    expect(plan.empty_pages).to eq((6..16).to_a)
    expect(plan.sorted_articles).to eq([leser, geburten, buergermeister, ferien, feuerwehr, wurf, offen])
  end
end
