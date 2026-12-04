# frozen_string_literal: true

# Dateinamen mit Umlauten (z. B. „Seite02_Beitrag1_T1_Bürgermeister.docx“) als UTF-8 markieren,
# damit Windows und macOS sie im ZIP richtig anzeigen
Zip.unicode_names = true

# keine Zip64-Zusatzfelder (rubyzip 3 schreibt sie sonst an jede Datei): ältere LibreOffice-Versionen halten
# solche docx für beschädigt und wollen sie reparieren; unsere Archive bleiben weit unter 4 GB
Zip.write_zip64_support = false
