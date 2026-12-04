# frozen_string_literal: true

RSpec.describe ArticleText do
  describe '.convert' do
    let(:expected) do
      <<~HTML.strip
        <h2>Laternenumzug am Sportplatz</h2>
        <h4>Ein Abend voller Lichter</h4>
        <p>Am Freitag zogen <strong>über hundert</strong> Kinder mit ihren Laternen durch den Ort. <em>Der Spielmannszug</em> spielte dazu.</p>
        <p><strong>W.W.:</strong> Wie hat es Ihnen gefallen?</p>
        <address>Erika Mustermann</address>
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
    it 'keeps lists and green text, drops fonts, other colors and images' do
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
        <p><mark>Kein Titel, weil nicht zentriert und nicht fett</mark></p>
        <ul><li>Erster Punkt</li><li><strong>Zweiter</strong> Punkt</li></ul>
        <p>Rot</p>
      HTML
    end

    it 'keeps green text inside paragraphs' do
      html = '<p>Hallo <span style="color: #00b050">grün</span> und <font color="#ff0000">rot</font></p>'
      expect(described_class.from_libreoffice_html(html)).to eq('<p>Hallo <mark>grün</mark> und rot</p>')
    end
  end

  describe '.guess_formats' do
    let(:html) do
      '<h2>Kalender</h2><p><strong>Senioren</strong></p><p><strong>Mittwoch, 06.01.2027</strong></p>' \
        '<p><strong>[folgende Termine bitte in die 1. Spalte]</strong></p><p>Text</p>' \
        '<p>Ende.<br><br><em>Ihr Bürgermeister</em></p>'
    end

    it 'turns short bold paragraphs into subheadings and the italic end into the signature' do
      expect(described_class.guess_formats(html)).to eq(
        '<h2>Kalender</h2><h4>Senioren</h4><p><strong>Mittwoch, 06.01.2027</strong></p>' \
        '<p><strong>[folgende Termine bitte in die 1. Spalte]</strong></p><p>Text</p>' \
        '<p>Ende.</p><address>Ihr Bürgermeister</address>',
      )
    end

    it 'turns them into labels in a calendar' do
      expect(described_class.guess_formats(html, sections: true)).to start_with('<h2>Kalender</h2><h3>Senioren</h3>')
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

  describe '.body_blocks and .signature_size' do
    def blocks(html)
      nodes = described_class.body_blocks(html)
      [nodes.map(&:to_html), described_class.signature_size(nodes)]
    end

    it 'finds signatures with several lines' do
      expect(blocks('<h2>Liebe Bürger,</h2><p>Text</p><p><em>Ihr Bürgermeister</em></p><p><em>H.-P. Stuhr</em></p>'))
        .to eq([['<p>Text</p>', '<p><em>Ihr Bürgermeister</em></p>', '<p><em>H.-P. Stuhr</em></p>'], 2])
      expect(blocks('<p>Text</p><p><em>Freundliche Grüße,<br>Anke Kieseler</em></p>').last).to eq(1)
    end

    it 'separates a signature after a line break in the last paragraph' do
      expect(blocks('<p>Eins.<br><br>Zwei.<br><br><em>Wolfgang Dalk</em></p>'))
        .to eq([['<p>Eins.<br><br>Zwei.</p>', '<p><em>Wolfgang Dalk</em></p>'], 1])
    end

    it 'uses the signature format instead of guessing' do
      expect(blocks('<p>Text</p><address>Ihr Bürgermeister</address><address>H.-P. Stuhr</address>').last).to eq(2)
      expect(blocks('<p>Eins<br><br><em>Kursiv</em></p><address>Name</address>'))
        .to eq([['<p>Eins<br><br><em>Kursiv</em></p>', '<address>Name</address>'], 1])
    end

    it 'keeps other last paragraphs' do
      expect(blocks('<p>Eins <em>kursiv</em><br><strong>fett</strong></p>'))
        .to eq([['<p>Eins <em>kursiv</em><br><strong>fett</strong></p>'], 0])
      expect(blocks("<p>Text</p><p><em>#{'Sehr lang ' * 10}</em></p>").last).to eq(0)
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

    it 'keeps the paragraph formats and removes empty paragraphs' do
      html = '<h3>Senioren</h3><p><br></p><h4>Januar</h4><p>Termin</p><address>Name</address><address><br></address>'
      expect(described_class.sanitize(html))
        .to eq('<h3>Senioren</h3><h4>Januar</h4><p>Termin</p><address>Name</address>')
    end

    it 'returns nil for empty text' do
      expect(described_class.sanitize('<p> </p><p><br></p>')).to be_nil
      expect(described_class.sanitize('')).to be_nil
    end
  end
end
