import { Controller } from '@hotwired/stimulus';

// Editor Trix des WysiwygInput, wird erst bei Bedarf geladen. Nur die Formate von ArticleText (serverseitig
// gefiltert): Überschrift (h2), Absätze, fett, kursiv, Listen; keine Dateien, Bilder oder Links.
export default class extends Controller {
  static configured = false;

  connect() {
    import('trix').then(() => this.constructor.configure());
    this.element.addEventListener('trix-file-accept', event => event.preventDefault());
  }

  static configure() {
    if (this.configured) { return; }
    this.configured = true;

    const { config } = window.Trix;
    config.blockAttributes.default.tagName = 'p';
    config.blockAttributes.heading1.tagName = 'h2';
    Object.assign(config.lang, {
      bold: 'Fett', bullets: 'Aufzählung', heading1: 'Überschrift', indent: 'Einrücken', italic: 'Kursiv',
      link: 'Link', numbers: 'Nummerierung', outdent: 'Ausrücken', redo: 'Wiederholen', remove: 'Entfernen',
      undo: 'Rückgängig', unlink: 'Link entfernen', url: 'URL', urlPlaceholder: 'URL eingeben …',
    });
  }
}
