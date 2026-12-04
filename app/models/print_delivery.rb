# frozen_string_literal: true

# Zulieferung einer Ausgabe an die Druckerei: Texte (docx mit Foto-Platzhaltern) und Fotos, benannt nach dem
# Schema „Seite03_Beitrag2_T1_Ferienspiele.docx“ / „Seite03_Beitrag2_F1_Ferienspiele.jpg“, dazu eine Checkliste.
class PrintDelivery
  Photo = Data.define(:filename, :article_image, :version) do
    delegate :image, :credit_style, to: :article_image
    delegate :photographer, to: :image
  end
  Entry = Data.define(:article, :page, :number, :text_filename, :article_file, :photos, :warnings) do
    def prefix = format('Seite%<page>02d_Beitrag%<number>d', page:, number:)
  end

  attr_reader :issue, :page_plan

  def initialize(issue)
    @issue = issue
    articles = issue.articles.includes(article_files: { file_attachment: :blob },
                                       article_images: { image: { image_versions: { file_attachment: :blob } } })
    @page_plan = PagePlan.new(issue, articles: articles.to_a)
  end

  def entries
    @entries ||= page_plan.planned.map { |article| build_entry(article) }
  end

  # Hinweise zur ganzen Ausgabe
  def warnings
    list = []
    if page_plan.empty_pages.any?
      list.push(I18n.t('print_delivery.empty_pages',
                       pages: page_plan.empty_pages.to_sentence))
    end
    page_plan.unplanned.each { |article| list.push(I18n.t('print_delivery.unplanned', title: article.title)) }
    duplicate_filenames.each { |filename| list.push(I18n.t('print_delivery.duplicate', filename:)) }
    list
  end

  def warnings_count = warnings.size + entries.sum { |entry| entry.warnings.size }

  def folder_name
    name = issue.title.gsub(/[^[:alnum:]-]+/, '_').gsub(/\A_|_\z/, '')
    name.downcase.start_with?('dorfbote') ? name : "Dorfbote_#{name}"
  end

  def zip_filename = "#{folder_name}.zip"

  def docx_for(entry)
    html = ArticleText.remove_photo_placeholders(entry.article_file.content_html)
    # Platzhalter an der Stelle, an der das Foto im Entwurf steht
    positions = DraftArticle.new(entry.article, html:).photo_positions(entry.photos.map(&:article_image))
    photos = entry.photos.zip(positions).map do |photo, paragraph|
      { filename: photo.filename, photographer: photo.photographer, credit_dark: photo.credit_style == 'dark',
        paragraph: }
    end
    ArticleText::Docx.new(html, photos:).to_s
  end

  # schreibt das ZIP nach path
  def write_zip(path)
    Zip::OutputStream.open(path) do |zip|
      entries.each do |entry|
        if entry.text_filename
          zip.put_next_entry("#{folder_name}/#{entry.text_filename}")
          zip.write(docx_for(entry))
        end
        entry.photos.each do |photo|
          zip.put_next_entry("#{folder_name}/#{photo.filename}")
          photo.version.file.blob.open { |file| IO.copy_stream(file, zip) }
        end
      end
      zip.put_next_entry("#{folder_name}/Checkliste.txt")
      zip.write(checklist)
    end
  end

  def checklist
    lines = [I18n.t('print_delivery.checklist.title', issue: issue.title),
             I18n.t('print_delivery.checklist.created', time: I18n.l(Time.current, format: :short)), '']
    if warnings_count.positive?
      lines.push(I18n.t('print_delivery.checklist.warnings'), *warnings.map { "  ! #{it}" })
      entries.each { |entry| entry.warnings.each { lines.push("  ! #{entry.prefix} #{entry.article.title}: #{it}") } }
      lines.push('')
    end
    page_plan.pages.each do |page|
      lines.push(I18n.t('print_delivery.checklist.page', number: page.number))
      page.continued.each do |article|
        lines.push("  #{I18n.t('print_delivery.checklist.continued', title: article.title, page: article.page_from)}")
      end
      entries.select { |entry| entry.page == page.number }.each { |entry| lines.concat(checklist_entry(entry)) }
      lines.push("  #{I18n.t('print_delivery.checklist.empty')}") if page.empty?
      lines.push('')
    end
    lines.join("\r\n")
  end

  private

  def build_entry(article)
    number = page_plan.number_for(article)
    prefix = format('Seite%<page>02d_Beitrag%<number>d', page: article.page_from, number:)
    short = article.file_short_name
    article_file = article.article_files.first
    text = article_file&.content_html.present?
    photos = article.article_images.select(&:used?).each_with_index.filter_map do |article_image, index|
      version = article_image.image.image_versions.first
      next unless version

      extension = version.file.filename.extension_with_delimiter.downcase
      Photo.new(filename: "#{prefix}_F#{index + 1}_#{short}#{extension}", article_image:, version:)
    end
    Entry.new(article:, page: article.page_from, number:, article_file: (article_file if text),
              text_filename: ("#{prefix}_T1_#{short}.docx" if text), photos:,
              warnings: entry_warnings(article_file, photos))
  end

  def entry_warnings(article_file, photos)
    list = []
    if article_file.nil?
      list.push(I18n.t('print_delivery.text_missing'))
    elsif article_file.content_html.blank?
      list.push(I18n.t('print_delivery.text_not_converted'))
    end
    photos.each do |photo|
      photo.image.problems.each do |problem|
        list.push("#{photo.filename}: #{I18n.t("images.problems.#{problem}", min: ImageVersion::MIN_LONGEST_SIDE)}")
      end
    end
    list
  end

  def duplicate_filenames
    names = entries.flat_map { |entry| [entry.text_filename, *entry.photos.map(&:filename)] }.compact
    names.tally.select { |_name, count| count > 1 }.keys
  end

  def checklist_entry(entry)
    lines = ["  #{I18n.t('print_delivery.checklist.article', number: entry.number, title: entry.article.title)}"]
    if entry.article.last_page > entry.page
      lines.push("    #{I18n.t('print_delivery.checklist.runs_until', page: entry.article.last_page)}")
    end
    lines.push("    #{entry.text_filename || I18n.t('print_delivery.checklist.no_text')}")
    entry.photos.each do |photo|
      photographer = photo.photographer.presence || I18n.t('print_delivery.checklist.photographer_missing')
      lines.push("    #{photo.filename} (#{I18n.t('print_delivery.checklist.photo', photographer:)}, " \
                 "#{photo.version.width} × #{photo.version.height} px)")
    end
    entry.warnings.each { lines.push("    ! #{it}") }
    lines
  end
end
