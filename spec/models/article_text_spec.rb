# frozen_string_literal: true

RSpec.describe ArticleText do
  describe '.convert' do
    let(:expected) do
      <<~HTML.strip
        <h2>Laternenumzug am Sportplatz</h2>
        <p><strong>Ein Abend voller Lichter</strong></p>
        <p>Am Freitag zogen <strong>über hundert</strong> Kinder mit ihren Laternen durch den Ort. <em>Der Spielmannszug</em> spielte dazu.</p>
        <p><strong>W.W.:</strong> Wie hat es Ihnen gefallen?</p>
        <p><em>Erika Mustermann</em></p>
      HTML
    end

    %w[docx odt doc].each do |extension|
      it "converts #{extension} files" do
        html = described_class.convert(file_fixture("artikel.#{extension}"), extension: ".#{extension}")
        expect(html).to eq(expected)
      end
    end

    it 'raises for files without text' do
      expect { described_class.convert(file_fixture('gross.jpg'), extension: '.docx') }
        .to raise_error(ArticleText::ConversionError)
    end

    it 'raises when LibreOffice is missing' do
      allow(Rails.configuration.x).to receive(:soffice_path).and_return('/nicht/vorhanden/soffice')
      expect { described_class.convert(file_fixture('artikel.docx'), extension: '.docx') }
        .to raise_error(ArticleText::ConversionError, 'LibreOffice ist nicht installiert.')
    end
  end

  describe '.soffice_path' do
    it 'falls back to soffice when not configured' do
      allow(Rails.configuration.x).to receive(:soffice_path).and_return(ActiveSupport::OrderedOptions.new)
      expect(described_class.soffice_path).to eq('soffice')
    end
  end

  describe '.from_libreoffice_html' do
    it 'keeps lists and drops fonts, colors and images' do
      html = <<~HTML
        <html><body>
        <p align="justify"><font color="#538135"><font size="4">Kein Titel, weil nicht zentriert und nicht fett</font></font></p>
        <ul><li><p>Erster   Punkt</p></li><li><p><b>Zweiter</b>
        Punkt</p></li></ul>
        <p><img src="x.gif"/><span style="color: red">Rot</span></p>
        <p>   </p>
        </body></html>
      HTML
      expect(described_class.from_libreoffice_html(html)).to eq(<<~HTML.strip)
        <p>Kein Titel, weil nicht zentriert und nicht fett</p>
        <ul><li>Erster Punkt</li><li><strong>Zweiter</strong> Punkt</li></ul>
        <p>Rot</p>
      HTML
    end
  end

  describe '.remove_photo_placeholders' do
    it 'removes old photo placeholders but keeps other instructions' do
      html = '<p>Text</p><p><strong>[hier bitte folgendes Foto einfügen:</strong></p>' \
             '<p>„Seite03_Beitrag2_F1_X“ bitte auf dem Foto notieren: <em>Foto: Uta</em>]</p>' \
             '<p>[in der dritten Spalte bitte folgende Fotos einfügen: „A“ Foto: B]</p>' \
             '<p>[folgende Termine bitte in die 1. Spalte – siehe Entwurf]</p><p>Ende</p>'
      expect(described_class.remove_photo_placeholders(html))
        .to eq('<p>Text</p><p>[folgende Termine bitte in die 1. Spalte – siehe Entwurf]</p><p>Ende</p>')
    end
  end

  describe '.sanitize' do
    it 'keeps the formats of the editor and removes everything else' do
      html = '<h2>Titel</h2><div>Absatz <strong>fett</strong><br>neue Zeile</div>' \
             '<p onclick="x()">Text<script>alert(1)</script> <a href="javascript:x">Link</a></p>' \
             '<ul><li><em>Punkt</em></li></ul><p> </p>loser Text'
      expect(described_class.sanitize(html)).to eq(
        '<h2>Titel</h2><p>Absatz <strong>fett</strong><br>neue Zeile</p><p>Textalert(1) Link</p>' \
        '<ul><li><em>Punkt</em></li></ul><p>loser Text</p>',
      )
    end

    it 'returns nil for empty text' do
      expect(described_class.sanitize('<p> </p><p><br></p>')).to be_nil
      expect(described_class.sanitize('')).to be_nil
    end
  end
end
