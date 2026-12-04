# frozen_string_literal: true

# Wortweiser Vergleich zweier Textfassungen (HTML von ArticleText). Verglichen wird der reine Text je Absatz;
# reine Formatierungsänderungen (fett, kursiv) werden nicht angezeigt.
#   ArticleText::Diff.new(old_html, new_html).to_html
#   => "<p>Am <del>Freitag</del><ins>Samstag</ins> zogen …</p>"
class ArticleText::Diff
  PARAGRAPH = :paragraph
  CHANGE_TYPES = %i[del ins].freeze

  def initialize(old_html, new_html)
    @old_tokens = tokenize(old_html)
    @new_tokens = tokenize(new_html)
  end

  def changed? = @old_tokens != @new_tokens

  # only_changes: unveränderte Absätze werden zu „…“ zusammengefasst
  def to_html(only_changes: false)
    paragraphs = paragraphs_html
    paragraphs = collapse_unchanged(paragraphs) if only_changes
    paragraphs.map { |paragraph| "<p>#{paragraph}</p>" }.join("\n")
  end

  private

  def paragraphs_html
    paragraphs = [+'']
    parts.each do |type, tokens|
      tokens.chunk { |token| token == PARAGRAPH }.each do |separator, chunk|
        if separator
          # neuer Absatz; ein gelöschter/eingefügter Absatzwechsel wird nicht extra markiert
          chunk.size.times { paragraphs.push(+'') }
        else
          paragraphs.last << render(type, chunk.join)
        end
      end
    end
    paragraphs.compact_blank
  end

  def collapse_unchanged(paragraphs)
    paragraphs.chunk_while { |a, b| !changed_paragraph?(a) && !changed_paragraph?(b) }.map do |group|
      changed_paragraph?(group.first) ? group : ['…']
    end.flatten
  end

  def changed_paragraph?(paragraph) = paragraph.include?('<del>') || paragraph.include?('<ins>')

  # zusammenhängende Stücke gleicher Art: [[:same | :del | :ins, tokens], …]
  def parts
    result = []
    ::Diff::LCS.sdiff(@old_tokens, @new_tokens).each do |change|
      case change.action
      when '=' then append(result, :same, change.old_element)
      when '-' then append(result, :del, change.old_element)
      when '+' then append(result, :ins, change.new_element)
      when '!'
        append(result, :del, change.old_element)
        append(result, :ins, change.new_element)
      end
    end
    reorder_deletions_first(result)
  end

  def append(result, type, token)
    if result.last&.first == type
      result.last.last.push(token)
    else
      result.push([type, [token]])
    end
  end

  # bei Ersetzungen erst alles Gelöschte, dann alles Eingefügte zeigen („alt neu“ statt „a n l e u t“)
  def reorder_deletions_first(parts)
    parts.chunk_while { |a, b| a.first != :same && b.first != :same }.flat_map do |group|
      next group if group.size == 1

      CHANGE_TYPES.filter_map do |type|
        tokens = group.select { |part| part.first == type }.flat_map(&:last)
        [type, tokens] if tokens.any?
      end
    end
  end

  def render(type, text)
    escaped = ERB::Util.html_escape(text)
    case type
    when :del then "<del>#{escaped}</del>"
    when :ins then "<ins>#{escaped}</ins>"
    else escaped
    end
  end

  # Wörter und Leerraum als eigene Token, Absätze als PARAGRAPH
  def tokenize(html)
    nodes = Nokogiri::HTML5.fragment(html.to_s).css(ArticleText::TEXT_SELECTOR)
    blocks = nodes.map { |node| node.text.squish }.compact_blank
    blocks.each_with_index.flat_map do |text, index|
      tokens = text.scan(/\S+|\s+/)
      index.zero? ? tokens : [PARAGRAPH, *tokens]
    end
  end
end
