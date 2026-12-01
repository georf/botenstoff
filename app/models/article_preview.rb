# frozen_string_literal: true

# Vorschau der Entwurfsseiten eines Artikels als Bilder: setzt nur die Seitengruppe des Artikels
# (DraftRenderer#partial) und wandelt die Seiten mit pdftoppm (poppler-utils) in JPEGs um. vips lädt keine PDFs,
# weil image_processing die dafür nötigen Lader sperrt (Schutz vor manipulierten Uploads). Ohne geänderten Text
# wird das Ergebnis zwischengespeichert, bis sich irgendetwas an der Ausgabe ändert (Artikel, Texte, Bilder,
# Seitenplan).
class ArticlePreview
  DPI = 110
  QUALITY = 80

  Page = Data.define(:number, :jpeg)
  class Error < StandardError; end

  attr_reader :article

  # text: noch nicht gespeicherter Text (HTML) des Artikels, z. B. aus dem Editor
  def initialize(article, text: nil)
    @article = article
    @text = text
  end

  def available? = article.planned?

  def pages = result[:pages]

  def page(number) = pages.find { it.number == number }

  def warnings = result[:warnings]

  # ändert sich mit jeder Änderung an der Ausgabe (Bilder und Texte berühren ihren Artikel)
  def version
    @version ||= begin
      articles = article.issue.articles
      key = [article.issue.updated_at, articles.maximum(:updated_at), articles.count].join('-')
      Digest::SHA256.hexdigest(key).first(16)
    end
  end

  private

  def result
    @result ||= if @text
                  render
                else
                  Rails.cache.fetch(['article_preview', article.id, version], expires_in: 1.day) { render }
                end
  end

  def render
    texts = @text ? { article.id => ArticleText.sanitize(@text) } : {}
    partial = DraftRenderer.new(article.issue, texts:).partial(article)
    jpegs = rasterize(partial.pdf, partial.pages.first, partial.pages.last)
    { pages: partial.pages.map { |number| Page.new(number:, jpeg: jpegs.fetch(number)) }, warnings: partial.warnings }
  end

  # { Seitennummer => JPEG }; die Seiten vor der Gruppe sind im PDF leer vorhanden, Seitennummern passen also
  def rasterize(pdf, first, last)
    Dir.mktmpdir('vorschau') do |dir|
      _, error, status = Open3.capture3('pdftoppm', '-jpeg', '-jpegopt', "quality=#{QUALITY}", '-r', DPI.to_s,
                                        '-f', first.to_s, '-l', last.to_s, '-', File.join(dir, 'seite'),
                                        stdin_data: pdf, binmode: true)
      raise Error, error.presence || 'pdftoppm' unless status.success?

      # pdftoppm hängt die Seitennummer mit führenden Nullen an (seite-03.jpg)
      Dir[File.join(dir, 'seite-*.jpg')].to_h { |file| [file[/(\d+)\.jpg\z/, 1].to_i, File.binread(file)] }
    end
  rescue Errno::ENOENT
    raise Error, 'pdftoppm fehlt (Paket poppler-utils)'
  end
end
