# frozen_string_literal: true

require 'text/hyphen'

# Absatz-HTML aus ArticleText (p, h3, h4, address, ul, ol mit strong, em, mark, br) als Textstücke für Prawn
# ({ text:, styles:, color: }), mit weichen Trennstrichen (U+00AD) für die Silbentrennung.
module DraftLayout::Text
  SOFT_HYPHEN = "\u00AD"
  # Wörter ab dieser Länge trennen; Zahlen, Abkürzungen und Adressen nicht
  MIN_WORD = 6
  WORD = /[[:alpha:]]+(?:-[[:alpha:]]+)*/

  # Absatz (Nokogiri-Knoten p) → Textstücke; Listen → je Punkt ein Absatz mit „• “ bzw. „1. “
  def self.paragraphs(html)
    node = Nokogiri::HTML5.fragment(html.to_s).children.find(&:element?)
    return [] if node.nil?

    case node.name
    when 'ul', 'ol'
      node.css('> li').each_with_index.map do |item, index|
        bullet = node.name == 'ol' ? "#{index + 1}. " : '• '
        trim([{ text: bullet }, *fragments(item)])
      end
    else
      [trim(fragments(node, styles: block_styles(node)))]
    end
  end

  # Rubrik und Zwischenüberschrift fett, Unterschrift kursiv
  def self.block_styles(node)
    case node.name
    when ArticleText::LABEL_TAG, ArticleText::SUBHEADING_TAG then [:bold]
    when ArticleText::SIGNATURE_TAG then [:italic]
    else []
    end
  end

  def self.fragments(node, styles: [], color: nil)
    node.children.flat_map do |child|
      if child.text?
        text = child.text.gsub(/\s+/, ' ')
        text.empty? ? [] : [fragment(hyphenate(text), styles, color)]
      elsif child.name == 'br'
        [fragment("\n", styles, color)]
      elsif child.element?
        fragments(child, styles: styles | style_of(child), color: child.name == 'mark' ? DraftLayout::GREEN : color)
      else
        []
      end
    end
  end

  def self.fragment(text, styles, color)
    { text:, styles: styles.dup, color: }.compact
  end

  def self.style_of(node)
    case node.name
    when 'strong', 'b' then [:bold]
    when 'em', 'i' then [:italic]
    else []
    end
  end

  # Leerraum und Zeilenumbrüche am Anfang und Ende des Absatzes weg (sonst stünde dort eine leere Zeile)
  def self.trim(list)
    list = list.dup
    list.shift while list.any? && list.first[:text].strip.empty?
    list.pop while list.any? && list.last[:text].strip.empty?
    list[0] = list[0].merge(text: list[0][:text].lstrip) if list.any?
    list[-1] = list[-1].merge(text: list[-1][:text].rstrip) if list.any?
    list
  end

  def self.hyphenate(text)
    text.gsub(WORD) do |word|
      # Wörter mit Bindestrich in den Teilen trennen („Schleswig-Holstein“)
      word.split('-').map { |part| hyphenate_word(part) }.join('-')
    end
  end

  def self.hyphenate_word(word)
    return word if word.length < MIN_WORD || word == word.upcase

    points = hyphenator.hyphenate(word)
    return word if points.empty?

    word.dup.tap { |result| points.reverse_each { |point| result.insert(point, SOFT_HYPHEN) } }
  end

  def self.hyphenator
    @hyphenator ||= Text::Hyphen.new(language: 'de', left: 2, right: 3)
  end

  # die letzten length Zeichen (ohne weiche Trennstriche gezählt) der Textstücke, mit ihren Formaten
  def self.tail(fragments, length)
    result = []
    fragments.reverse_each do |fragment|
      break if length.zero?

      text = fragment[:text]
      count = 0
      start = text.length
      while start.positive? && count < length
        start -= 1
        count += 1 unless text[start] == SOFT_HYPHEN
      end
      result.unshift(fragment.merge(text: text[start..]))
      length -= count
    end
    result if length.zero?
  end

  # reiner Text ohne Trennstriche (Seitenprüfung, Lücken-Hinweise)
  def self.plain(fragments) = fragments.sum('') { it[:text] }.delete(SOFT_HYPHEN)
end
