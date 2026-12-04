import { Controller } from '@hotwired/stimulus';

// Editor Trix des WysiwygInput, wird erst bei Bedarf geladen. Nur die Formate von ArticleText (serverseitig
// gefiltert): fett, kursiv, grün (mark), Listen und die Absatzformate Überschrift (h2), Rubrik (h3),
// Zwischenüberschrift (h4), Fließtext (p) und Unterschrift (address); keine Dateien, Bilder oder Links.
// Enter beginnt einen neuen Absatz, Umschalt+Enter nur eine neue Zeile (Trix macht sonst immer eine neue Zeile).

// Absatzformate in der Reihenfolge der Knöpfe; Fließtext ist „kein Format“
const FORMATS = [
  { attribute: 'heading1', label: 'Überschrift', title: 'Überschrift des Artikels (grün, über alle Spalten)' },
  { attribute: 'label', label: 'Rubrik', title: 'Rubrik, z. B. „Senioren“ (über alle Spalten, mit Strich)' },
  { attribute: 'subheading', label: 'Zwischentitel', title: 'Zwischenüberschrift, z. B. „Januar“ (fett, ohne Strich)' },
  { attribute: null, label: 'Fließtext', title: 'normaler Absatz' },
  { attribute: 'signature', label: 'Unterschrift', title: 'Unterschrift am Ende (kursiv, rechtsbündig)' },
];
const FORMAT_ATTRIBUTES = FORMATS.map(format => format.attribute).filter(Boolean);

export default class extends Controller {
  static configured = false;

  connect() {
    this.element.addEventListener('trix-file-accept', event => event.preventDefault());
    this.element.addEventListener('trix-initialize', () => this.addButtons());
    this.element.addEventListener('trix-selection-change', () => this.updatePlainButton());
    // capture: vor Trix, das Enter sonst als neue Zeile einfügt
    this.element.addEventListener('keydown', event => this.handleEnter(event), true);
    import('trix').then(() => {
      this.constructor.configure();
      this.addButtons();
    });
  }

  handleEnter(event) {
    if (event.key !== 'Enter' || event.shiftKey || event.isComposing) { return; }

    const { editor } = this.element;
    const block = editor?.composition.getBlock();
    // Listen und Überschriften behandelt Trix selbst (neuer Punkt bzw. danach Fließtext)
    if (!block || block.isListItem() || block.breaksOnReturn()) { return; }

    event.preventDefault();
    editor.recordUndoEntry('Absatz');
    // Enter in einer leeren Unterschrift-Zeile beendet die Unterschrift
    if (block.isEmpty() && block.hasAttributes()) {
      editor.deactivateAttribute(block.getLastAttribute());
    } else {
      editor.composition.insertBlockBreak();
    }
  }

  addButtons() {
    const toolbar = this.element.toolbarElement;
    if (!toolbar || toolbar.querySelector('.trix-button-group--formats')) { return; }

    // Knopf „Grün“ nach „Kursiv“ (Trix hat keine Schriftfarben, daher als eigenes Format mit mark)
    const italic = toolbar.querySelector('[data-trix-attribute="italic"]');
    italic?.after(this.button('Grün', 'Grün', 'trix-button--green', 'green'));

    // Absatzformate als Knöpfe mit Text in einer eigenen Gruppe vor den übrigen Absatz-Werkzeugen
    const group = document.createElement('span');
    group.className = 'trix-button-group trix-button-group--formats';
    FORMATS.forEach(({ attribute, label, title }) => {
      const button = this.button(label, title, 'trix-button--format', attribute);
      if (!attribute) {
        button.classList.add('trix-button--plain');
        // Fokus im Editor lassen (wie bei den Knöpfen von Trix)
        button.addEventListener('mousedown', event => event.preventDefault());
        button.addEventListener('click', () => this.removeFormats());
      }
      group.append(button);
    });
    toolbar.querySelector('.trix-button-group--block-tools')?.before(group);
    this.updatePlainButton();
  }

  button(text, title, className, attribute) {
    const button = document.createElement('button');
    Object.assign(button, { type: 'button', className: `trix-button ${className}`, title, tabIndex: -1 });
    if (attribute) { button.dataset.trixAttribute = attribute; }
    button.textContent = text;
    return button;
  }

  removeFormats() {
    const { editor } = this.element;
    if (!editor) { return; }

    editor.recordUndoEntry('Fließtext');
    FORMAT_ATTRIBUTES.forEach(attribute => {
      if (editor.attributeIsActive(attribute)) { editor.deactivateAttribute(attribute); }
    });
    this.updatePlainButton();
  }

  // „Fließtext“ ist aktiv, wenn kein anderes Absatzformat aktiv ist
  updatePlainButton() {
    const { editor, toolbarElement: toolbar } = this.element;
    const button = toolbar?.querySelector('.trix-button--plain');
    if (!editor || !button) { return; }

    const plain = !FORMAT_ATTRIBUTES.some(attribute => editor.attributeIsActive(attribute));
    button.classList.toggle('trix-active', plain);
  }

  static configure() {
    if (this.configured) { return; }
    this.configured = true;

    const { config } = window.Trix;
    config.blockAttributes.default.tagName = 'p';
    config.blockAttributes.heading1.tagName = 'h2';
    config.blockAttributes.label = { tagName: 'h3', terminal: true, breakOnReturn: true, group: false };
    config.blockAttributes.subheading = { tagName: 'h4', terminal: true, breakOnReturn: true, group: false };
    // Enter in der Unterschrift ergibt eine weitere Zeile der Unterschrift („Ihr Bürgermeister“ / Name)
    config.blockAttributes.signature = { tagName: 'address', terminal: true, group: false };
    config.textAttributes.green = { tagName: 'mark', inheritable: true };
    Object.assign(config.lang, {
      bold: 'Fett', bullets: 'Aufzählung', heading1: 'Überschrift', indent: 'Einrücken', italic: 'Kursiv',
      link: 'Link', numbers: 'Nummerierung', outdent: 'Ausrücken', redo: 'Wiederholen', remove: 'Entfernen',
      undo: 'Rückgängig', unlink: 'Link entfernen', url: 'URL', urlPlaceholder: 'URL eingeben …',
    });
  }
}
