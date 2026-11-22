# Botenstoff

Redaktionssystem für den „Dorfboten“, das Informationsblatt der Gemeinde Admannshagen-Bargeshagen.

Das ehrenamtliche Redaktionsteam lädt hier die Textfassungen und Bilder der Artikel hoch, statt sie per E-Mail
hin- und herzuschicken. So ist immer klar, welche Fassung die aktuelle ist, und zu jedem Bild sind Fotograf und
Bildunterschrift hinterlegt.

## Funktionen

- **Ausgaben** (z. B. „Dorfbote 03/2027“) mit Artikeln; Artikel lassen sich in eine andere Ausgabe verschieben.
- **Textfassungen** je Artikel: Word (.doc, .docx) oder OpenDocument (.odt), höchstens 20 MB, jeweils mit
  Notiz („Version 1“, „nach der Rechtschreibprüfung“). Der Text wird per LibreOffice in schlichtes HTML umgewandelt
  und auf der Seite angezeigt. Im Browser (Editor Trix) bearbeitete Texte werden als neue Fassung gespeichert.
  Die neueste Fassung wird hervorgehoben.
- **Bilder** je Artikel im Original, mit Fotograf und Bildunterschrift, auch in mehreren Versionen.
  Fehlt der Fotograf oder ist die längste Seite kürzer als 1000 Pixel, wird das Bild gespeichert, aber markiert.
- **Seitenplan** je Ausgabe (16 Seiten): Beiträge Seiten zuordnen, Reihenfolge, Spalten, Darstellung (normal,
  Kasten, Liste), Kurznamen; Beitrag-Nummern nach dem Schema der Druckerei. Bilder mit Reihenfolge, Position im Text
  und Größe, auch in mehreren Artikeln verwendbar.
- **Entwurf-PDF** (WeasyPrint): dreispaltiges Layout nach dem Seitenplan mit Titelkopf, Seitenköpfen, Fotos mit
  Fotonachweis; Hinweise, wenn Beiträge nicht auf der geplanten Seite beginnen.
- **Zulieferung für die Druckerei**: ZIP mit Texten (Word, mit Foto-Platzhaltern), Fotos und Checkliste, benannt
  nach Seite und Beitrag.
- **Benutzerverwaltung** durch Administratoren, kein Registrieren. Jeder kann sein eigenes Passwort ändern.
- Dateien werden nur an angemeldete Benutzer ausgeliefert.

## Technik

Ruby 4.0 (über [mise](https://mise.jdx.dev)), Rails 8.1, PostgreSQL, Active Storage (libvips über
ruby-vips), solid_queue, Propshaft, Importmap, Turbo/Stimulus, Bootstrap 5 (Dart Sass), HAML, simple_form,
cancancan.

## Entwicklung

Voraussetzungen: mise, PostgreSQL, libvips (mit libheif für iPhone-Fotos), LibreOffice (Writer, `soffice` im
PATH), WeasyPrint, poppler-utils (`pdftotext`), DejaVu-Schriften.

```sh
# Datenbank-Benutzer (einmalig)
sudo -u postgres createuser --createdb botenstoff
sudo -u postgres psql -c "ALTER USER botenstoff PASSWORD 'botenstoff'"

mise install
bundle install
bin/rails db:prepare
ADMIN_NAME='Admin' ADMIN_EMAIL='admin@example.com' ADMIN_PASSWORD='geheim123' bin/rails db:seed
bin/dev # http://localhost:3006
```

Tests und Prüfungen:

```sh
bundle exec rspec
bundle exec rubocop
bin/brakeman
bin/bundler-audit check --update
bundle exec ruby-audit check
```

Abweichender Datenbank-Host oder -Port: `POSTGRES_HOST`, `POSTGRES_PORT`.

## Betrieb

Deployment mit Capistrano (`bundle exec cap production deploy`, Gem capistrano3_featureset). Puma und solid_queue
laufen als systemd-Dienste. Benötigte Umgebungsvariablen in Produktion:

- `SECRET_KEY_BASE`
- `RAILS_DB_DATABASE`, `RAILS_DB_USERNAME`, `RAILS_DB_PASSWORD` (optional `RAILS_DB_HOST`, `RAILS_DB_PORT`)
- optional `DEBUG_EMAIL_ADDRESS` (Empfänger der Log-Auswertung von `DebugJob`)
- optional `SOFFICE_PATH` (Pfad zu LibreOffice, Standard `soffice`)
- optional `WEASYPRINT_PATH` (Pfad zu WeasyPrint, Standard `weasyprint`)

Auf dem Server werden benötigt (Debian): `libvips42` (bzw. `libvips42t64`), `libheif-plugin-libde265`,
`libreoffice-writer-nogui`, `weasyprint`, `poppler-utils`, `fonts-dejavu-core`, `fonts-dejavu-extra`. Ältere Uploads ohne umgewandelten Text: `bin/rails botenstoff:convert_texts`.

Hochgeladene Dateien liegen in `storage/` (bei Capistrano als `shared/storage` verlinkt) und müssen gesichert werden.

## Lizenz

Botenstoff steht unter der GNU General Public License Version 3 (siehe [LICENSE](LICENSE)).

Wappen und Farben gehören der Gemeinde Admannshagen-Bargeshagen (`app/assets/images/wappen.svg`,
`public/icon.*`) und sind von der Lizenz des Codes ausgenommen.

Bootstrap (vendor/assets/stylesheets/bootstrap5) steht unter der MIT-Lizenz.
