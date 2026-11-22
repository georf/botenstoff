# frozen_string_literal: true

RSpec.describe ArticleText::Diff do
  def diff(old_html, new_html) = described_class.new(old_html, new_html)

  it 'marks changed words' do
    result = diff('<h2>Laternenumzug</h2><p>Am Freitag zogen viele Kinder los.</p>',
                  '<h2>Laternenumzug</h2><p>Am Samstag zogen über hundert Kinder los.</p>')
    expect(result).to be_changed
    expect(result.to_html).to eq(
      "<p>Laternenumzug</p>\n<p>Am <del>Freitag</del><ins>Samstag</ins> zogen " \
      '<del>viele</del><ins>über hundert</ins> Kinder los.</p>',
    )
  end

  it 'shows added and removed paragraphs' do
    result = diff('<p>Erster Absatz.</p><p>Alter Absatz.</p>',
                  '<p>Erster Absatz.</p><p>Neuer Absatz.</p><p>Noch einer.</p>')
    expect(result.to_html).to eq(
      "<p>Erster Absatz.</p>\n<p><del>Alter</del><ins>Neuer</ins> Absatz.</p>\n<p><ins>Noch einer.</ins></p>",
    )
  end

  it 'can collapse unchanged paragraphs' do
    result = diff('<p>Eins.</p><p>Zwei.</p><p>Drei.</p><p>Vier.</p>',
                  '<p>Eins.</p><p>Zwei.</p><p>Drei!</p><p>Vier.</p>')
    expect(result.to_html(only_changes: true)).to eq("<p>…</p>\n<p><del>Drei.</del><ins>Drei!</ins></p>\n<p>…</p>")
  end

  it 'ignores pure formatting changes' do
    result = diff('<p>Ein <strong>fetter</strong> Text</p>', '<p>Ein fetter <em>Text</em></p>')
    expect(result).not_to be_changed
  end

  it 'escapes html' do
    expect(diff('<p>a &lt; b</p>', '<p>a &lt; c</p>').to_html).to eq('<p>a &lt; <del>b</del><ins>c</ins></p>')
  end
end
