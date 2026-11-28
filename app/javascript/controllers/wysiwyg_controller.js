import { Controller } from '@hotwired/stimulus';

// Editor Trix des WysiwygInput, wird erst bei Bedarf geladen. Nur die Formate von ArticleText (serverseitig
// gefiltert): Überschrift (h2), Absätze, fett, kursiv, grün (mark), Listen; keine Dateien, Bilder oder Links.
export default class extends Controller {
  static configured = false;

  connect() {
    this.element.addEventListener('trix-file-accept', event => event.preventDefault());
    this.element.addEventListener('trix-initialize', () => this.addGreenButton());
    import('trix').then(() => {
      this.constructor.configure();
      this.addGreenButton();
    });
  }

  // Knopf „Grün“ nach „Kursiv“ (Trix hat keine Schriftfarben, daher als eigenes Format mit mark)
  addGreenButton() {
    const toolbar = this.element.toolbarElement;
    const italic = toolbar?.querySelector('[data-trix-attribute="italic"]');
    if (!italic || toolbar.querySelector('[data-trix-attribute="green"]')) { return; }

    const button = document.createElement('button');
    Object.assign(button, { type: 'button', className: 'trix-button trix-button--green', title: 'Grün', tabIndex: -1 });
    button.dataset.trixAttribute = 'green';
    button.textContent = 'Grün';
    italic.after(button);
  }

  static configure() {
    if (this.configured) { return; }
    this.configured = true;

    const { config } = window.Trix;
    config.blockAttributes.default.tagName = 'p';
    config.blockAttributes.heading1.tagName = 'h2';
    config.textAttributes.green = { tagName: 'mark', inheritable: true };
    Object.assign(config.lang, {
      bold: 'Fett', bullets: 'Aufzählung', heading1: 'Überschrift', indent: 'Einrücken', italic: 'Kursiv',
      link: 'Link', numbers: 'Nummerierung', outdent: 'Ausrücken', redo: 'Wiederholen', remove: 'Entfernen',
      undo: 'Rückgängig', unlink: 'Link entfernen', url: 'URL', urlPlaceholder: 'URL eingeben …',
    });
  }
}
