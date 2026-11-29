# frozen_string_literal: true

# Erzeugt das Entwurf-PDF einer Ausgabe: HTML (app/views/drafts/issue.html.haml) mit CSS für den Druck,
# gesetzt mit WeasyPrint (Spalten, Silbentrennung, Seitenköpfe). Danach wird mit pdftotext geprüft, ob die
# Beiträge auf den geplanten Seiten beginnen.
#
# Wie die Druckerei passt der Entwurf je Seitengruppe (Seiten von einem Seitenwechsel bis zum nächsten) Fotos und
# Absatzabstände an: Ist die Gruppe zu voll, werden die Fotos bis auf 80 % verkleinert und die Absätze enger, ist
# Platz übrig, werden die Absätze etwas weiter (einheitlich auf den Seiten der Gruppe). Gesucht wird per
# Intervallhalbierung, alle Gruppen gemeinsam in jedem Durchlauf (Gruppen beeinflussen sich wegen des festen
# Seitenwechsels nicht). Passt eine Gruppe auch eng nicht, gibt es eine Warnung mit den Lücken in den Spalten.
class DraftRenderer
  TIMEOUT = 300
  MATCH_LENGTH = 30
  WAPPEN_PATH = Rails.root.join('app/assets/images/wappen.svg')
  # Absatzabstand in mm: normal (eine Leerzeile wie im Heft), enger und weiter für die Anpassung
  BASE_GAP = 4.2
  MIN_GAP = 1.0
  MAX_GAP = 5.5
  MIN_PHOTO_SCALE = 0.8
  # Verkleinerung der Fotos erst ab 5 % als Hinweis melden
  REPORTED_PHOTO_SCALE = 0.95
  # Durchläufe der Intervallhalbierung nach dem ersten Versuch und dem Versuch am Rand (Genauigkeit 1/16)
  SEARCH_STEPS = 4
  # Satzspiegel für die Lückenprüfung (wie @page in drafts/issue.html.haml), in mm
  INNER_MARGIN = 10
  OUTER_MARGIN = 15
  BOTTOM_LIMIT = 297 - 12.4
  MIN_HOLE = 20

  class Error < StandardError; end

  Result = Data.define(:pdf, :warnings)
  # Seiten von einem festen Seitenwechsel bis vor den nächsten; pages wie #pages
  Group = Data.define(:index, :first, :last, :pages) do
    def planned_pages = last - first + 1

    def empty? = pages.all? { it[:empty] }
  end
  # Anpassung einer Gruppe: Fotos (Faktor) und Absatzabstand (mm)
  Fit = Data.define(:photo_scale, :paragraph_gap) do
    # value von -1 (so eng wie möglich) über 0 (normal) bis 1 (so weit wie erlaubt)
    def self.for(value)
      if value.negative?
        new(photo_scale: 1 + (value * (1 - MIN_PHOTO_SCALE)), paragraph_gap: BASE_GAP + (value * (BASE_GAP - MIN_GAP)))
      else
        new(photo_scale: 1.0, paragraph_gap: BASE_GAP + (value * (MAX_GAP - BASE_GAP)))
      end
    end
  end

  attr_reader :issue, :page_plan

  def initialize(issue)
    @issue = issue
    articles = issue.articles.includes(:article_files,
                                       article_images: { image: { image_versions: { file_attachment: :blob } } })
    @page_plan = PagePlan.new(issue, articles: articles.to_a)
    @warnings = []
  end

  def call
    Dir.mktmpdir('botenstoff-entwurf') do |dir|
      @dir = dir
      values = fit_groups
      pdf_path = render(values)
      check_pages(pdf_path)
      check_fit(pdf_path, values)
      Result.new(pdf: File.binread(pdf_path), warnings: @warnings)
    end
  end

  # values: { Gruppennummer => Wert für Fit.for }, fehlende Gruppen normal
  def html(values = {})
    ApplicationController.render(template: 'drafts/issue', layout: false,
                                 assigns: { issue:, groups:, fit_css: fit_css(values), wappen_path: WAPPEN_PATH })
  end

  # neue Gruppe auf jeder Seite, auf die kein Beitrag weiterläuft (fester Seitenwechsel)
  def groups
    @groups ||= pages.slice_before { |page| !page[:continued] }.each_with_index.map do |group_pages, index|
      Group.new(index: index + 1, first: group_pages.first[:number], last: group_pages.last[:number],
                pages: group_pages)
    end
  end

  # [[Seitennummer, [DraftArticle, …], Fortsetzung?, leer?], …]
  def pages
    @pages ||= page_plan.pages.map do |page|
      { number: page.number, articles: page.starting.map { |article| draft_articles.fetch(article.id) },
        continued: page.continued.any?, empty: page.empty? }
    end
  end

  def draft_articles
    @draft_articles ||= page_plan.planned.to_h do |article|
      [article.id, DraftArticle.new(article, image_paths:)]
    end
  end

  private

  # sucht je Gruppe den größten Wert (weiteste Absätze), mit dem die Gruppe auf ihre geplanten Seiten passt;
  # Gruppen, die auch mit -1 nicht passen, bekommen -1 und stehen in @overfull
  def fit_groups
    searching = groups.reject(&:empty?).to_h { [it.index, { fits: nil, fails: nil }] }
    tries = searching.transform_values { 0.0 }
    best = {}
    (SEARCH_STEPS + 2).times do
      break if tries.empty?

      counts = rendered_pages(render(best.merge(tries)))
      tries.each do |index, value|
        state = searching.fetch(index)
        if counts.fetch(index) <= groups[index - 1].planned_pages
          state[:fits] = [state[:fits], value].compact.max
        else
          state[:fails] = [state[:fails], value].compact.min
        end
        best[index] = state[:fits] || -1.0
      end
      tries = next_tries(searching)
    end
    @overfull = searching.select { |_index, state| state[:fits].nil? }.keys
    best
  end

  # nächster Versuch je Gruppe: erst der Rand (-1 bzw. 1), dann die Mitte zwischen passend und zu voll
  def next_tries(searching)
    searching.filter_map do |index, state|
      value = if state[:fits].nil?
                -1.0 unless state[:fails] <= -1.0
              elsif state[:fails].nil?
                1.0 unless state[:fits] >= 1.0
              elsif state[:fails] - state[:fits] > 0.1
                (state[:fits] + state[:fails]) / 2
              end
      [index, value] if value
    end.to_h
  end

  def render(values)
    @render_count = @render_count.to_i + 1
    html_path = File.join(@dir, "entwurf-#{@render_count}.html")
    pdf_path = File.join(@dir, "entwurf-#{@render_count}.pdf")
    File.write(html_path, html(values))
    run(Rails.configuration.x.weasyprint_path.presence || 'weasyprint', '--base-url', @dir, html_path, pdf_path)
    pdf_path
  end

  # { Gruppennummer => Seitenzahl im PDF } über die Sprungziele „gruppe-N“ (id der Abschnitte)
  def rendered_pages(pdf_path)
    starts = group_starts(pdf_path)
    total = page_count(pdf_path)
    groups.to_h do |group|
      following = starts.select { |index, _page| index > group.index }.values.min || (total + 1)
      [group.index, following - starts.fetch(group.index, following)]
    end
  end

  def group_starts(pdf_path)
    output, _error, status = Open3.capture3('pdfinfo', '-dests', pdf_path)
    raise Error, I18n.t('draft.missing', program: 'pdfinfo') unless status.success?

    output.scan(/^\s*(\d+)\s.*"gruppe-(\d+)"/).to_h { |page, index| [index.to_i, page.to_i] }
  end

  def page_count(pdf_path)
    output, _error, _status = Open3.capture3('pdfinfo', pdf_path)
    output[/^Pages:\s+(\d+)/, 1].to_i
  end

  def fit_css(values)
    groups.map do |group|
      fit = Fit.for(values.fetch(group.index, 0.0))
      id = "#gruppe-#{group.index}"
      paragraphs = "#{id} article:not(.layout-box):not(.layout-list) .body p"
      rules = ["#{paragraphs} { margin-bottom: #{fit.paragraph_gap.round(2)}mm; }"]
      if fit.photo_scale < 1
        rules.push("#{id} .body figure img { max-width: #{(fit.photo_scale * 100).round(1)}%; }")
        DraftArticle::PHOTO_HEIGHTS.each do |size, height|
          rules.push("#{id} .body figure.size-#{size} img { max-height: #{(height * fit.photo_scale).round(1)}mm; }")
        end
      end
      rules.join("\n")
    end.join("\n")
  end

  # Hinweise zur Anpassung und für zu volle Gruppen die Lücken in den Spalten (wie es die Druckerei von Hand löst)
  def check_fit(pdf_path, values)
    starts = group_starts(pdf_path)
    counts = rendered_pages(pdf_path)
    groups.each do |group|
      fit = Fit.for(values.fetch(group.index, 0.0))
      pages = group.first == group.last ? group.first.to_s : "#{group.first}–#{group.last}"
      if @overfull.include?(group.index)
        @warnings.push(I18n.t('draft.fit_failed', pages:, count: counts[group.index] - group.planned_pages))
        first = starts.fetch(group.index)
        (first...(first + counts[group.index] - 1)).each { |page| check_holes(pdf_path, page) }
      elsif fit.photo_scale < REPORTED_PHOTO_SCALE
        @warnings.push(I18n.t('draft.fit_photos', pages:, percent: (fit.photo_scale * 100).round))
      end
    end
  end

  # Spalten einer vollen Seite, die unten mehr als MIN_HOLE mm frei lassen (meist passte das nächste Foto nicht)
  def check_holes(pdf_path, page)
    output = page_layout(pdf_path, page)
    width = output[/<page [^>]*width="([\d.]+)"/, 1].to_f
    return if width.zero?

    scale = 210 / width
    # Text und Fotos (ohne Kopfzeile)
    boxes = output.scan(/<(?:text|image) top="([\d.]+)" left="([\d.]+)" width="[\d.]+" height="([\d.]+)"/)
                  .map { |top, left, height| [left.to_f * scale, (top.to_f + height.to_f) * scale] }
                  .select { |_left, bottom| bottom > 20 }
    columns(page).each_with_index do |(from, to), index|
      bottom = boxes.select { |left, _bottom| left.between?(from - 1, to) }.map(&:last).max
      next if bottom.nil? || BOTTOM_LIMIT - bottom < MIN_HOLE

      @warnings.push(I18n.t('draft.hole', page:, column: index + 1, cm: ((BOTTOM_LIMIT - bottom) / 10).round(1)))
    end
  end

  # Lage von Text und Bildern einer Seite (pdftohtml schreibt dabei auch die Bilder, daher ins Arbeitsverzeichnis)
  def page_layout(pdf_path, page)
    base = File.join(@dir, "seite-#{page}")
    Open3.capture3('pdftohtml', '-xml', '-q', '-f', page.to_s, '-l', page.to_s, '-zoom', '1', pdf_path, base)
    File.exist?("#{base}.xml") ? File.read("#{base}.xml") : ''
  end

  # x-Bereiche der drei Spalten (gerade Seiten links im Heft: Bund rechts)
  def columns(page)
    left = page.even? ? OUTER_MARGIN : INNER_MARGIN
    gap = DraftArticle::COLUMN_GAP_MM
    width = (DraftArticle::TEXT_WIDTH_MM - (2 * gap)) / 3.0
    Array.new(3) { |index| [left + (index * (width + gap)), left + (index * (width + gap)) + width] }
  end

  # verkleinerte Bilder (1000 px, JPEG) statt Originalen: reicht für den Entwurf und hält das PDF klein
  def image_paths
    @image_paths ||= page_plan.planned.flat_map(&:article_images).map(&:image).uniq.to_h do |image|
      [image.id, image_path(image)]
    end.compact
  end

  def image_path(image)
    version = image.latest_version
    return if version.nil?

    variant = version.file.variant(:draft).processed
    "file://#{ActiveStorage::Blob.service.path_for(variant.key)}"
  rescue StandardError => e
    @warnings.push(I18n.t('draft.image_failed', article: image.article.title, error: e.message.first(200)))
    nil
  end

  def run(*command)
    _output, error, status = Open3.capture3('timeout', TIMEOUT.to_s, *command)
    return if status.success?

    case status.exitstatus
    when 124 then raise Error, I18n.t('draft.timeout')
    when 126, 127 then raise Error, I18n.t('draft.missing', program: command.first)
    else raise Error, "#{command.first}: #{error.strip.lines.last(3).join.first(500)}"
    end
  end

  def check_pages(pdf_path)
    output, _error, status = Open3.capture3('pdftotext', '-enc', 'UTF-8', pdf_path, '-')
    raise Error, I18n.t('draft.missing', program: 'pdftotext') unless status.success?

    page_texts = output.split("\f").map { |text| normalize(text) }
    if page_texts.size != Issue::PAGE_COUNT
      @warnings.push(I18n.t('draft.page_count', count: page_texts.size, expected: Issue::PAGE_COUNT))
    end
    check_positions(page_texts)
  end

  # Eine zu volle (oder zu leere) Seite verschiebt alle folgenden Beiträge. Gemeldet wird der Beitrag, an dem sich
  # die Verschiebung ändert; die Beiträge danach mit gleicher Verschiebung werden zusammengefasst.
  def check_positions(page_texts)
    offset = 0
    used = Hash.new(0)
    previous = 1
    shifted = []
    draft_articles.each_value do |draft_article|
      article = draft_article.article
      @warnings.push(I18n.t('draft.no_text', title: article.title)) unless draft_article.text?
      needle = normalize(draft_article.anchor_text).first(MATCH_LENGTH)
      page = found_page(needle, page_texts, from: previous, used:)
      next @warnings.push(I18n.t('draft.not_found', title: article.title)) if page.nil?

      previous = page
      new_offset = page - article.page_from
      if new_offset == offset
        shifted.push(article.title) unless offset.zero?
        next
      end

      push_shifted(shifted, offset)
      offset = new_offset
      next if offset.zero?

      reason = offset.positive? ? 'too_full' : 'too_empty'
      @warnings.push(I18n.t("draft.wrong_page_#{reason}", title: article.title, page:, planned: article.page_from))
    end
    push_shifted(shifted, offset)
  end

  def push_shifted(shifted, offset)
    return if shifted.empty?

    @warnings.push(I18n.t('draft.also_shifted', count: offset.abs, titles: shifted.map { "„#{it}“" }.join(', ')))
    shifted.clear
  end

  # erste Seite ab from, auf der die Überschrift (bzw. der Anfang des Textes) noch nicht vergeben ist; die Beiträge
  # stehen in Heftreihenfolge, so trifft „Freiwillige Feuerwehr“ im Kalender nicht den Text eines früheren Artikels
  # (used zählt die schon vergebenen Vorkommen je Text und Seite, z. B. zweimal „Veranstaltungskalender“)
  def found_page(needle, page_texts, from:, used:)
    page_texts.each_with_index do |text, index|
      page = index + 1
      next if page < from || text.scan(needle).size <= used[[needle, page]]

      used[[needle, page]] += 1
      return page
    end
    nil
  end

  # Leerraum und weiche Trennstriche ignorieren
  def normalize(text) = text.to_s.gsub(/[\s­]+/, '')
end
