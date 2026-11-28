# frozen_string_literal: true

# Text eines Artikels als schlichtes HTML: Überschrift (h2), Absätze, fett, kursiv, grün (mark), Listen.
# Quellen sind hochgeladene Word-/odt-Dateien (Umwandlung per LibreOffice) oder der Editor Trix im Browser.
module ArticleText
  TAGS = %w[h2 p br strong em mark ul ol li].freeze
  BLOCK_TAGS = %w[h2 p ul ol].freeze
  MAX_HEADING_LENGTH = 200
  MAX_SIGNATURE_LENGTH = 80
  MAX_SIGNATURE_LINES = 3
  CONVERSION_TIMEOUT = 120

  class ConversionError < StandardError; end

  # Wandelt eine Datei (doc, docx, odt) in schlichtes HTML um.
  def self.convert(path, extension:)
    Dir.mktmpdir('botenstoff-text') do |dir|
      source = File.join(dir, "text#{extension.downcase}")
      FileUtils.cp(path, source)
      run_libreoffice(source, dir)
      html_path = File.join(dir, 'text.html')
      raise ConversionError, 'LibreOffice hat keine HTML-Datei erzeugt.' unless File.exist?(html_path)

      html = from_libreoffice_html(File.read(html_path, encoding: 'UTF-8'))
      raise ConversionError, 'Die Datei enthält keinen Text.' if text_blank?(html)

      html
    end
  end

  # config.x liefert für nicht gesetzte Werte ein leeres OrderedOptions (z. B. ohne Neustart nach Konfig-Änderung)
  def self.soffice_path
    Rails.configuration.x.soffice_path.presence || 'soffice'
  end

  def self.run_libreoffice(source, dir)
    command = [
      'timeout', CONVERSION_TIMEOUT.to_s, soffice_path,
      "-env:UserInstallation=file://#{dir}/profile", '--headless', '--norestore',
      '--convert-to', 'html', '--outdir', dir, source
    ]
    _output, error, status = Open3.capture3(*command)
    return if status.success?

    case status.exitstatus
    when 124 then raise ConversionError, 'Die Umwandlung hat zu lange gedauert.'
    when 126, 127 then raise ConversionError, 'LibreOffice ist nicht installiert.'
    else raise ConversionError, "LibreOffice ist fehlgeschlagen: #{error.strip.first(300)}"
    end
  end

  # HTML von LibreOffice auf die erlaubten Formate reduzieren (Schriften, Farben, Größen fallen weg).
  def self.from_libreoffice_html(html)
    body = Nokogiri::HTML5(html).at('body') || return
    blocks = []
    collect_blocks(body, blocks)
    blocks.reject! { |block| block[:html].blank? }
    first = blocks.first
    first[:tag] = 'h2' if first && first[:tag] == 'p' && heading?(first)
    blocks.map { |block| render_block(block) }.join("\n")
  end

  # Gespeichertes oder im Browser bearbeitetes HTML bereinigen.
  def self.sanitize(html)
    return if html.blank?

    fragment = Nokogiri::HTML5.fragment(Rails::HTML5::SafeListSanitizer.new.sanitize(html, tags: TAGS + %w[div],
                                                                                           attributes: []))
    # Trix-Absätze ohne eigenes Tag (div) werden zu p
    fragment.css('div').each { |div| div.name = 'p' }
    fragment.children.to_a.each { |node| wrap_loose_node(node) }
    fragment.css('p, h2, li').each { |node| node.remove if node.text.strip.empty? && node.css('br').empty? }
    result = fragment.to_html.strip
    text_blank?(result) ? nil : result
  end

  # alte Foto-Platzhalter („[hier bitte folgendes Foto einfügen: … Foto: Name]“) entfernen, z. B. aus
  # importierten Zulieferungen; sie werden für die Druckerei mit aktuellen Dateinamen neu erzeugt
  def self.remove_photo_placeholders(html)
    fragment = Nokogiri::HTML5.fragment(html.to_s)
    inside = false
    fragment.children.to_a.each do |node|
      text = node.text.squish
      starts = text.start_with?('[') && text.include?('Foto') && text.include?('einfügen')
      next unless inside || starts

      inside = text.exclude?(']')
      node.remove
    end
    fragment.to_html.strip
  end

  # Absätze und Listen des Fließtextes ohne Überschrift und alte Foto-Platzhalter (für Layout und Bildpositionen)
  def self.body_blocks(html)
    fragment = Nokogiri::HTML5.fragment(remove_photo_placeholders(html))
    separate_signature(fragment)
    fragment.children.select do |node|
      node.element? && node.name != 'h2' && node.text.strip.present?
    end
  end

  # Anzahl der Absätze am Ende, die zur Unterschrift gehören (rechtsbündig): kurz und ganz kursiv, höchstens drei,
  # z. B. „Ihr Bürgermeister“ / „Hans-Peter Stuhr“ oder „Constance Beiersdorf“ / „Kita-Leitung“
  def self.signature_size(nodes)
    nodes.reverse.take_while { |node| signature?(node) }.size.clamp(0, MAX_SIGNATURE_LINES)
  end

  def self.signature?(node)
    text = node.text.squish
    italic = node.css('em, i').map { |em| em.text.squish }.join(' ').squish
    node.name == 'p' && text.present? && text.length <= MAX_SIGNATURE_LENGTH && text == italic
  end

  # Steht die Unterschrift nach einem Zeilenumbruch im letzten Absatz („… Text.<br><br><em>Name</em>“, so entsteht
  # es im Editor), wird sie ein eigener Absatz. Verändert das übergebene Fragment.
  def self.separate_signature(fragment)
    last = fragment.children.to_a.rfind(&:element?)
    return unless last&.name == 'p'

    br = last.children.to_a.rfind { |child| child.element? && child.name == 'br' }
    return if br.nil?

    tail = br.xpath('following-sibling::node()')
    signature = Nokogiri::XML::Node.new('p', fragment.document)
    tail.each { |node| signature.add_child(node.dup) }
    return unless signature?(signature)

    tail.each(&:remove)
    # Zeilenumbrüche vor der Unterschrift fallen weg
    br = br.previous_sibling.tap { br.remove } while break_or_blank?(br)
    last.add_next_sibling(signature) if last.text.strip.present?
  end

  def self.break_or_blank?(node)
    node && ((node.element? && node.name == 'br') || (node.text? && node.text.strip.empty?))
  end

  def self.heading(html)
    Nokogiri::HTML5.fragment(html.to_s).at_css('h2')&.text&.squish.presence
  end

  def self.text_blank?(html)
    Nokogiri::HTML5.fragment(html.to_s).text.strip.empty?
  end

  def self.plain_text(html)
    Nokogiri::HTML5.fragment(html.to_s).css('h2, p, li').map { |node| node.text.squish }.join("\n\n")
  end

  class << self
    private

    def collect_blocks(node, blocks)
      node.children.each do |child|
        next unless child.element?

        case child.name
        when 'p', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'
          blocks.push(tag: 'p', html: block_html(child), align: alignment(child),
                      all_bold: all_bold?(child), length: child.text.squish.length)
        when 'ul', 'ol'
          items = child.css('> li').map { |li| block_html(li) }.compact_blank
          blocks.push(tag: child.name, items:, html: items.join) if items.any?
        when 'img', 'style', 'script', 'title', 'meta'
          next
        else
          collect_blocks(child, blocks)
        end
      end
    end

    # Inhalt eines Absatzes: Leerraum zusammenfassen, Fett/Kursiv-Stücke verbinden, Ränder kürzen
    def block_html(node)
      inline_html(node)
        .gsub(%r{</(strong|em|mark)>(\s*)<\1>}, '\\2')
        .gsub(/\s+/, ' ')
        .gsub(%r{\s+(</(?:strong|em|mark)>)}, '\\1 ')
        .gsub(/\A(?:\s|<br>)+|(?:\s|<br>)+\z/, '')
        .gsub(/ {2,}/, ' ')
    end

    def inline_html(node)
      html = +''
      node.children.each do |child|
        if child.text?
          html << ERB::Util.html_escape(child.text.gsub(/\s+/, ' '))
        elsif child.element?
          html << inline_element(child)
        end
      end
      html
    end

    def inline_element(child)
      case child.name
      when 'b', 'strong' then wrap('strong', inline_html(child))
      when 'i', 'em' then wrap('em', inline_html(child))
      when 'font', 'span' then green?(child) ? wrap('mark', inline_html(child)) : inline_html(child)
      when 'br' then '<br>'
      when 'img', 'style', 'script' then ''
      when 'p', 'div' then " #{inline_html(child)} "
      else inline_html(child)
      end
    end

    def wrap(tag, content)
      return content if content.strip.empty?

      leading = content[/\A\s*/]
      trailing = content[/\s*\z/]
      "#{leading}<#{tag}>#{content.strip}</#{tag}>#{trailing}"
    end

    # grüne Schrift aus Word (z. B. #538135, „Grün, Akzent 6, dunkler“) wird zu mark
    def green?(node)
      color = node['color'].presence || node['style'].to_s[/(?:\A|;)\s*color:\s*([^;]+)/, 1]
      hex = color.to_s.strip[/\A#(\h{6})\z/, 1] or return false
      red, green, blue = hex.scan(/../).map(&:hex)
      green >= red + 30 && green >= blue + 30
    end

    def alignment(node)
      node['align'].presence || node['style'].to_s[/text-align:\s*(\w+)/, 1]
    end

    def all_bold?(node)
      text = node.text.squish
      bold = node.css('b, strong').map { |b| b.text.squish }.join(' ').squish
      text.present? && text == bold
    end

    def heading?(block)
      block[:length] <= MAX_HEADING_LENGTH && (block[:align] == 'center' || block[:all_bold])
    end

    def render_block(block)
      case block[:tag]
      when 'ul', 'ol' then "<#{block[:tag]}>#{block[:items].map { |item| "<li>#{item}</li>" }.join}</#{block[:tag]}>"
      when 'h2' then "<h2>#{Nokogiri::HTML5.fragment(block[:html]).text.squish.then { ERB::Util.html_escape(it) }}</h2>"
      else "<p>#{block[:html]}</p>"
      end
    end

    def wrap_loose_node(node)
      return if node.element? && BLOCK_TAGS.include?(node.name)
      return node.remove if node.text? && node.text.strip.empty?

      paragraph = Nokogiri::XML::Node.new('p', node.document)
      node.add_previous_sibling(paragraph)
      paragraph.add_child(node)
    end
  end
end
