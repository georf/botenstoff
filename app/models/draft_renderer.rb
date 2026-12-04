# frozen_string_literal: true

# Erzeugt das Entwurf-PDF einer Ausgabe mit Prawn (DraftLayout) und prüft, ob die Beiträge auf den geplanten Seiten
# beginnen.
#
# Wie die Druckerei passt der Entwurf je Seitengruppe (Seiten von einem Seitenwechsel bis vor den nächsten) die
# Fotos an: Ist die Gruppe zu voll, werden alle ihre Fotos gleichmäßig kleiner (bis DraftLayout::MIN_PHOTO_SCALE),
# gesucht per Intervallhalbierung. Passt es auch dann nicht, gibt es eine Warnung mit den Lücken in den Spalten.
# Zusätzlich füllt ein Foto, das unten in einer Spalte nicht ganz passt, den Restplatz verkleinert aus (Flow).
class DraftRenderer
  # Verkleinerung der Fotos erst ab 5 % als Hinweis melden
  REPORTED_PHOTO_SCALE = 0.95
  # Schritte der Intervallhalbierung für den Fotofaktor einer Gruppe (Genauigkeit 0,2 / 2^6)
  SEARCH_STEPS = 6

  Error = DraftLayout::Error
  Result = Data.define(:pdf, :warnings)
  # nur einige Seiten (Vorschau neben dem Artikel); pages: gesetzte Seitennummern
  Partial = Data.define(:pdf, :pages, :warnings)
  # Seiten von einem festen Seitenwechsel bis vor den nächsten; pages wie #pages
  Group = Data.define(:index, :first, :last, :pages) do
    def planned_pages = last - first + 1

    def empty? = pages.all? { it[:empty] }

    def label = first == last ? first.to_s : "#{first}–#{last}"
  end
  # gesetzte Gruppe mit Fotofaktor; failed: passt auch mit kleinsten Fotos nicht
  Fitted = Data.define(:group, :result, :scale, :failed)

  attr_reader :issue, :page_plan

  # Pfade der Bilddateien, erst bei Bedarf erzeugt (die Vorschau eines Artikels braucht nur die Bilder seiner Seiten)
  class ImagePaths
    def initialize(&resolve)
      @resolve = resolve
      @paths = {}
    end

    def key?(id) = !path(id).nil?

    def fetch(id) = path(id) || raise(KeyError, "image #{id}")

    private

    def path(id) = @paths.fetch(id) { @paths[id] = @resolve.call(id) }
  end

  # texts: { article_id => HTML } noch nicht gespeicherter Text statt der aktuellen Fassung (Vorschau beim Bearbeiten)
  def initialize(issue, texts: {})
    @issue = issue
    @texts = texts
    articles = issue.articles.includes(:article_files,
                                       article_images: { image: { image_versions: { file_attachment: :blob } } })
    @page_plan = PagePlan.new(issue, articles: articles.to_a)
    @warnings = []
  end

  def call
    pdf = DraftLayout.document
    layout = self.layout(pdf)
    DraftLayout::Painter.new(pdf, issue).draw(layout.flat_map { it.result.ops }, page_count)
    check(layout)
    Result.new(pdf: pdf.render, warnings: @warnings)
  end

  # setzt alle Gruppen nacheinander (jede beginnt auf der Seite nach dem Ende der vorigen)
  def layout(pdf = DraftLayout.document)
    @layout ||= begin
      composer = DraftLayout::Composer.new(pdf, issue)
      page = 1
      groups.map do |group|
        fit(composer, group, page).tap { |fitted| page = fitted.result.last_page + 1 }
      end
    end
  end

  def page_count = layout.last.result.last_page

  # setzt nur die Seitengruppen mit den Seiten des Artikels, jeweils ab ihrer geplanten ersten Seite. Läuft eine
  # Gruppe über, kommen die zusätzlichen Seiten mit (und eine Warnung).
  def partial(article)
    pdf = DraftLayout.document
    composer = DraftLayout::Composer.new(pdf, issue)
    range = article.page_from..article.last_page
    page = 1
    fitted = groups.select { |group| range.overlap?(group.first..group.last) }.map do |group|
      fit(composer, group, [group.first, page].max).tap { |result| page = result.result.last_page + 1 }
    end
    DraftLayout::Painter.new(pdf, issue).draw(fitted.flat_map { it.result.ops }, page - 1)
    fitted.each { check_fit(it) }
    pages = fitted.flat_map { (it.result.first_page..it.result.last_page).to_a }
    Partial.new(pdf: pdf.render, pages:, warnings: @warnings)
  end

  # neue Gruppe auf jeder Seite, auf die kein Beitrag weiterläuft (fester Seitenwechsel)
  def groups
    @groups ||= pages.slice_before { |page| !page[:continued] }.each_with_index.map do |group_pages, index|
      Group.new(index: index + 1, first: group_pages.first[:number], last: group_pages.last[:number],
                pages: group_pages)
    end
  end

  # [{ number:, articles: [DraftArticle, …], continued:, empty: }, …]
  def pages
    @pages ||= page_plan.pages.map do |page|
      { number: page.number, articles: page.starting.map { |article| draft_articles.fetch(article.id) },
        continued: page.continued.any?, empty: page.empty? }
    end
  end

  def draft_articles
    @draft_articles ||= page_plan.planned.to_h do |article|
      [article.id, DraftArticle.new(article, image_paths:, html: @texts[article.id])]
    end
  end

  private

  # größter Fotofaktor, mit dem die Gruppe auf ihre geplanten Seiten passt
  def fit(composer, group, page)
    result = composer.group(group, page)
    return Fitted.new(group:, result:, scale: 1.0, failed: false) if group.empty? || fits?(group, result)

    smallest = composer.group(group, page, scale: DraftLayout::MIN_PHOTO_SCALE)
    best = Fitted.new(group:, result: smallest, scale: DraftLayout::MIN_PHOTO_SCALE, failed: !fits?(group, smallest))
    return best if best.failed

    low = DraftLayout::MIN_PHOTO_SCALE
    high = 1.0
    SEARCH_STEPS.times do
      middle = (low + high) / 2
      result = composer.group(group, page, scale: middle)
      if fits?(group, result)
        best = Fitted.new(group:, result:, scale: middle, failed: false)
        low = middle
      else
        high = middle
      end
    end
    best
  end

  def fits?(group, result) = result.last_page - result.first_page + 1 <= group.planned_pages

  def check(layout)
    if page_count != Issue::PAGE_COUNT
      @warnings.push(I18n.t('draft.page_count', count: page_count, expected: Issue::PAGE_COUNT))
    end
    check_positions(layout.map { it.result.starts }.reduce({}, :merge))
    layout.each { |fitted| check_fit(fitted) }
  end

  def check_fit(fitted)
    group = fitted.group
    if fitted.failed
      count = fitted.result.last_page - fitted.result.first_page + 1 - group.planned_pages
      @warnings.push(I18n.t('draft.fit_failed', pages: group.label, count:))
      fitted.result.holes.each do |hole|
        @warnings.push(I18n.t('draft.hole', page: hole.page, column: hole.column, cm: (hole.height / 10).round(1)))
      end
    elsif fitted.scale < REPORTED_PHOTO_SCALE
      @warnings.push(I18n.t('draft.fit_photos', pages: group.label, percent: (fitted.scale * 100).round))
    end
  end

  # Eine zu volle (oder zu leere) Seite verschiebt alle folgenden Beiträge. Gemeldet wird der Beitrag, an dem sich
  # die Verschiebung ändert; die Beiträge danach mit gleicher Verschiebung werden zusammengefasst.
  def check_positions(starts)
    offset = 0
    shifted = []
    draft_articles.each_value do |draft_article|
      article = draft_article.article
      @warnings.push(I18n.t('draft.no_text', title: article.title)) unless draft_article.text?
      page = starts[article.id]
      next if page.nil?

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

  # verkleinerte Bilder (1000 px, JPEG) statt Originalen: reicht für den Entwurf und hält das PDF klein
  def image_paths
    @image_paths ||= begin
      images = page_plan.planned.flat_map(&:article_images).select(&:used?).map(&:image).index_by(&:id)
      ImagePaths.new { |id| images[id]&.then { image_path(it) } }
    end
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
end
