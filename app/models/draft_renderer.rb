# frozen_string_literal: true

# Erzeugt das Entwurf-PDF einer Ausgabe: HTML (app/views/drafts/issue.html.haml) mit CSS für den Druck,
# gesetzt mit WeasyPrint (Spalten, Silbentrennung, Seitenköpfe). Danach wird mit pdftotext geprüft, ob die
# Beiträge auf den geplanten Seiten beginnen.
class DraftRenderer
  TIMEOUT = 300
  MATCH_LENGTH = 30
  WAPPEN_PATH = Rails.root.join('app/assets/images/wappen.svg')

  class Error < StandardError; end

  Result = Data.define(:pdf, :warnings)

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
      html_path = File.join(dir, 'entwurf.html')
      pdf_path = File.join(dir, 'entwurf.pdf')
      File.write(html_path, html)
      run(Rails.configuration.x.weasyprint_path.presence || 'weasyprint', '--base-url', dir, html_path, pdf_path)
      check_pages(pdf_path)
      Result.new(pdf: File.binread(pdf_path), warnings: @warnings)
    end
  end

  def html
    @html ||= ApplicationController.render(template: 'drafts/issue', layout: false,
                                           assigns: { issue:, pages:, wappen_path: WAPPEN_PATH })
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
    seen = Hash.new(0)
    shifted = []
    draft_articles.each_value do |draft_article|
      article = draft_article.article
      @warnings.push(I18n.t('draft.no_text', title: article.title)) unless draft_article.text?
      needle = normalize(draft_article.anchor_text).first(MATCH_LENGTH)
      page = found_page(needle, page_texts, occurrence: seen[needle])
      seen[needle] += 1
      next @warnings.push(I18n.t('draft.not_found', title: article.title)) if page.nil?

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

  # Seite des n-ten Vorkommens der Überschrift (gleiche Überschriften, z. B. „Veranstaltungskalender“)
  def found_page(needle, page_texts, occurrence:)
    pages = page_texts.each_with_index.flat_map { |text, index| [index + 1] * text.scan(needle).size }
    pages[occurrence]
  end

  # Leerraum und weiche Trennstriche ignorieren
  def normalize(text) = text.to_s.gsub(/[\s­]+/, '')
end
