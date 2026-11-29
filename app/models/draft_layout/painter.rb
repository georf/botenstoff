# frozen_string_literal: true

# Zeichnet die gesetzten Seiten (Befehle aus Flow und Composer) mit Prawn: Text, Fotos mit Fotonachweis, Linien,
# Rahmen und die Kopfzeile ab Seite 2. Positionen in mm von oben links, Prawn rechnet in Punkten von unten links.
class DraftLayout::Painter
  include DraftLayout

  CREDIT_SIZE = 6
  HEADER_SIZE = 7.5
  HEADER_Y = 12.0

  def initialize(pdf, issue)
    @pdf = pdf
    @issue = issue
  end

  def draw(ops, page_count)
    @pdf.fill_color TEXT_COLOR
    (page_count - @pdf.page_count).times { @pdf.start_new_page }
    (2..page_count).each { |page| header(page) }
    ops.each do |op|
      @pdf.go_to_page(op.page)
      case op
      when DraftLayout::Flow::TextOp then text(op)
      when DraftLayout::Flow::ImageOp then image(op)
      when DraftLayout::Composer::LineOp then line(op)
      when DraftLayout::Composer::RectOp then rect(op)
      end
    end
  end

  private

  def text(op)
    Prawn::Text::Formatted::Box.new(
      op.fragments.map { |fragment| { font: op.font, size: op.size }.merge(fragment) },
      document: @pdf, at: [x(op.x), y(op.y)], width: DraftLayout.mm(op.width), height: DraftLayout.mm(op.height),
      align: op.align, leading: op.leading, overflow: :truncate, character_spacing: op.character_spacing
    ).render
  end

  def image(op)
    @pdf.image(op.path, at: [x(op.x), y(op.y)], width: DraftLayout.mm(op.width), height: DraftLayout.mm(op.height))
    credit(op) if op.credit
  end

  # Fotonachweis weiß unten links im Foto, auf Wunsch mit dunklem Hintergrund (für helle Fotos)
  def credit(op)
    @pdf.font('Sans', size: CREDIT_SIZE, style: :italic) do
      width = @pdf.width_of(op.credit)
      left = x(op.x + 1.2)
      baseline = y(op.y + op.height - 1.6)
      if op.credit_style == 'dark'
        @pdf.transparent(0.55) do
          @pdf.fill_color '000000'
          @pdf.fill_rectangle([left - DraftLayout.mm(0.8), baseline + DraftLayout.mm(2.4)], width + DraftLayout.mm(1.6),
                              DraftLayout.mm(3.2))
        end
      end
      @pdf.fill_color 'FFFFFF'
      @pdf.draw_text(op.credit, at: [left, baseline])
      @pdf.fill_color TEXT_COLOR
    end
  end

  def line(op)
    @pdf.stroke_color op.color
    @pdf.line_width DraftLayout.mm(op.width)
    @pdf.stroke_line [x(op.x1), y(op.y1)], [x(op.x2), y(op.y2)]
  end

  def rect(op)
    @pdf.stroke_color op.color
    @pdf.line_width DraftLayout.mm(0.35)
    @pdf.dash(DraftLayout.mm(1.2)) if op.dash
    @pdf.stroke_rectangle [x(op.x), y(op.y)], DraftLayout.mm(op.width), DraftLayout.mm(op.height)
    @pdf.undash
  end

  # „Unser Dorfbote“ links, „Dezember 2026 · Seite 2“ rechts, grün kursiv
  def header(page)
    @pdf.go_to_page(page)
    left = DraftLayout.left_margin(page)
    right_text = "#{[@issue.month_label, 'Seite'].compact.join(' · ')} #{page}"
    @pdf.font('Sans', size: HEADER_SIZE, style: :italic) do
      @pdf.fill_color GREEN
      @pdf.draw_text('Unser Dorfbote', at: [x(left), y(HEADER_Y)])
      @pdf.draw_text(right_text, at: [x(left + TEXT_WIDTH) - @pdf.width_of(right_text), y(HEADER_Y)])
      @pdf.fill_color TEXT_COLOR
    end
  end

  def x(value) = DraftLayout.mm(value)

  def y(value) = DraftLayout.mm(PAGE_HEIGHT - value)
end
