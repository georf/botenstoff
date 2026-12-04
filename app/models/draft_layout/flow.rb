# frozen_string_literal: true

# Füllt Spalten mit Absätzen und Fotos (Spalte für Spalte, Seite für Seite) und gleicht die Spalten am Ende aus.
#
# - Absätze werden mit Prawn probeweise gesetzt; was nicht mehr passt, läuft in der nächsten Spalte weiter. Keine
#   einzelne Zeile unten (Schusterjunge) oder oben (Hurenkind), wenn es sich vermeiden lässt.
# - Fotos „genau hier“ stehen nach ihrem Absatz. Passt eins nicht ganz, wird es bis MIN_PHOTO_SCALE verkleinert und
#   füllt den Rest der Spalte; sonst endet die Spalte (Lücke) und das Foto steht oben in der nächsten.
# - Fotos „oben“/„unten“ stehen am Anfang/Ende der Spalte, in der ihr Absatz steht (die Spalte wird dann mit
#   reserviertem Platz neu gefüllt).
# - Am Ende wird die kleinste Höhe gesucht, bei der der Rest in die Spalten passt (Spaltenausgleich).
# - Zwischenüberschriften (keep_with_next) stehen nicht allein unten in der Spalte: Passt danach nicht mehr der
#   Anfang des nächsten Absatzes, beginnen sie in der nächsten Spalte.
# - Text gedrängt: Ein Absatz darf bis zu tightening (Anteil der mittleren Buchstabenbreite) enger laufen, aber nur,
#   wenn er dadurch eine Zeile spart; gesucht wird die kleinste Laufweite in Schritten von TIGHTENING_STEP.
class DraftLayout::Flow
  include DraftLayout

  # ein Absatz: Textstücke, Ausrichtung, Schrift, Abstand danach, erlaubtes Drängen (0.03 = 3 %), mit dem nächsten
  # Absatz zusammenhalten (Zwischenüberschrift)
  Paragraph = Data.define(:fragments, :align, :size, :font, :gap, :tightening, :keep_with_next) do
    def initialize(fragments:, align:, size:, font:, gap:, tightening: 0.0, keep_with_next: false) = super
  end
  # ein Foto; aspect = Breite / Höhe, max_height in mm
  Photo = Data.define(:path, :aspect, :max_height, :credit, :credit_style, :placement)
  # Stand des Flusses: nächstes Element und Rest eines geteilten Absatzes
  State = Data.define(:index, :rest)
  TextOp = Data.define(:page, :x, :y, :width, :height, :fragments, :align, :size, :font, :leading,
                       :character_spacing) do
    def initialize(character_spacing: 0.0, **) = super
  end
  ImageOp = Data.define(:page, :x, :y, :width, :height, :path, :credit, :credit_style)
  Hole = Data.define(:page, :column, :height)
  # Ergebnis: Zeichenbefehle, Seite und Unterkante am Ende, Lücken
  Result = Data.define(:ops, :page, :bottom, :holes)
  ColumnResult = Data.define(:ops, :state, :bottom, :hole, :reserve)

  BALANCE_PRECISION = 0.5
  TIGHTENING_STEP = 0.005
  # für die mittlere Buchstabenbreite
  SAMPLE = 'Die Jugendfeuerwehr nahm vom 6. bis zum 9. August an einem Feuerwehrcamp teil.'

  # items: Paragraph und Photo in Reihenfolge; scale: Fotofaktor der Seitengruppe; spacings: Zwischenspeicher für die
  # Laufweite je Absatz und Spaltenbreite (über mehrere Durchläufe der Anpassung)
  def initialize(pdf, items, columns:, width: TEXT_WIDTH, offset: 0, scale: 1.0, spacings: {})
    @pdf = pdf
    @spacings = spacings
    @items = items
    @columns = columns
    @width = width
    @offset = offset
    @scale = scale
    @column_width = DraftLayout.column_width(columns, width)
  end

  delegate :empty?, to: :@items

  # setzt ab Seite page bei top (mm von oben); bottom_limit: Unterkante, falls nicht das Seitenende
  def call(page, top, bottom_limit: BOTTOM, balance: true)
    ops = []
    holes = []
    state = State.new(index: 0, rest: nil)
    loop do
      result = fill_page(page, state, top, bottom_limit)
      raise DraftLayout::Error, I18n.t('draft.layout_stuck', page:) if result[:state] == state && top <= TOP_MARGIN

      unless done?(result[:state])
        ops.concat(result[:ops])
        holes.concat(result[:holes])
        state = result[:state]
        page += 1
        top = DraftLayout.top_margin(page)
        next
      end

      balanced = (balance(page, state, top, bottom_limit) if balance) || result
      return Result.new(ops: ops + balanced[:ops], page:, bottom: balanced[:bottom], holes: holes + balanced[:holes])
    end
  end

  # Höhe in einer Spalte der Breite width ohne Seitenumbruch (z. B. für Kästen)
  def fits?(page, top, bottom) = done?(fill_page(page, State.new(index: 0, rest: nil), top, bottom)[:state])

  private

  def done?(state) = state.index >= @items.size

  # kleinste Spaltenhöhe, bei der der Rest auf dieser Seite vollständig passt
  def balance(page, state, top, bottom)
    low = 0.0
    high = bottom - top
    best = nil
    while high - low > BALANCE_PRECISION
      middle = (low + high) / 2
      result = fill_page(page, state, top, top + middle)
      if done?(result[:state])
        high = middle
        best = result
      else
        low = middle
      end
    end
    best
  end

  # alle Spalten einer Seite von state an
  def fill_page(page, state, top, bottom)
    ops = []
    holes = []
    content_bottom = top
    placed = {}
    left = DraftLayout.left_margin(page) + @offset
    @columns.times do |column|
      x = left + (column * (@column_width + COLUMN_GAP))
      result = fill_column_with_reservations(page, column, x, state, top, bottom, placed)
      ops.concat(result.ops)
      holes.push(result.hole) if result.hole
      content_bottom = [content_bottom, result.bottom].max
      state = result.state
      break if done?(state)
    end
    { ops:, state:, holes:, bottom: content_bottom }
  end

  # Fotos „oben“/„unten“ reservieren Platz in der Spalte, in der ihr Absatz steht; dann wird sie neu gefüllt
  def fill_column_with_reservations(page, column, x, state, top, bottom, placed)
    reserved = {}
    (@items.size + 1).times do
      result = fill_column(page, column, x, state, top, bottom, reserved, placed)
      next reserved[result.reserve] = result.reserve.placement if result.reserve

      reserved.each_key { |photo| placed[photo] = true }
      return result
    end
    raise DraftLayout::Error, 'Fotos oben/unten lassen sich nicht anordnen.'
  end

  def fill_column(page, column, x, state, top, bottom, reserved, placed)
    ops = []
    top, bottom = reserve_photos(ops, page, x, top, bottom, reserved)
    y = top
    pending = 0.0
    index = state.index
    rest = state.rest
    hole = nil
    while index < @items.size
      item = @items[index]
      first = y <= top
      if item.is_a?(Photo)
        if reserved.key?(item) || placed.key?(item)
          index += 1
          next
        end
        return ColumnResult.new(ops: [], state:, bottom: top, hole: nil, reserve: item) unless item.placement == 'here'

        space = first ? 0.0 : [pending, PHOTO_SPACE_ABOVE].max
        op = place_photo(page, x, y + space, bottom, item, first)
        if op.nil?
          hole = Hole.new(page:, column: column + 1, height: bottom - y) if bottom - y >= MIN_HOLE
          break
        end
        ops.push(op)
        y = op.y + op.height
        pending = PHOTO_SPACE_BELOW
        index += 1
      else
        fragments = rest || item.fragments
        space = first ? 0.0 : pending
        placed_text = place_paragraph(page, x, y + space, bottom, fragments, item, first)
        break if placed_text.nil? || (!first && alone?(page, x, bottom, index, placed_text))

        ops.push(placed_text[:op])
        y = placed_text[:op].y + placed_text[:height]
        if placed_text[:leftover].empty?
          rest = nil
          pending = item.gap
          index += 1
        else
          rest = placed_text[:leftover]
          break
        end
      end
    end
    ColumnResult.new(ops:, state: State.new(index:, rest:), bottom: y, hole:, reserve: nil)
  end

  # Zwischenüberschrift ganz unten: Der nächste Absatz bekäme in dieser Spalte keine Zeile (oder nur eine einzelne)
  def alone?(page, x, bottom, index, placed_text)
    item = @items[index]
    following = @items[index + 1]
    return false unless item.keep_with_next && placed_text[:leftover].empty? && following.is_a?(Paragraph)

    y = placed_text[:op].y + placed_text[:height] + item.gap
    place_paragraph(page, x, y, bottom, following.fragments, following, false).nil?
  end

  # Foto ab y; passt es nicht ganz, füllt es verkleinert (bis MIN_PHOTO_SCALE) den Rest der Spalte; nil, wenn es
  # dafür zu klein würde (dann beginnt es oben in der nächsten Spalte). Oben in der Spalte wird es immer gesetzt.
  def place_photo(page, x, y, bottom, item, first)
    width, height = photo_size(item, @column_width)
    available = bottom - y
    if height > available
      factor = available / height
      return nil unless first || factor >= MIN_PHOTO_SCALE

      width *= factor
      height = available
    end
    image_op(page, x + ((@column_width - width) / 2), y, width, height, item)
  end

  def reserve_photos(ops, page, x, top, bottom, reserved)
    reserved.each do |photo, side|
      width, height = photo_size(photo, @column_width)
      height = [height, (bottom - top) / 2].min
      width = height * photo.aspect if width > height * photo.aspect
      if side == 'top'
        ops.push(image_op(page, x + ((@column_width - width) / 2), top, width, height, photo))
        top += height + PHOTO_SPACE_BELOW
      else
        bottom -= height
        ops.push(image_op(page, x + ((@column_width - width) / 2), bottom, width, height, photo))
        bottom -= PARAGRAPH_GAP
      end
    end
    [top, bottom]
  end

  # setzt den Absatz (oder seinen Anfang) ab y; nil, wenn nicht einmal sinnvoll eine Zeile passt
  def place_paragraph(page, x, y, bottom, fragments, item, first)
    available = bottom - y
    total = lines(fragments, item, 10_000)
    box_lines = lines(fragments, item, available)
    return nil if box_lines.zero?

    if box_lines < total
      # keine einzelne Zeile unten in der Spalte, keine einzelne oben in der nächsten
      return nil if box_lines == 1 && !first

      box_lines -= 1 if total - box_lines == 1 && box_lines >= 3
    end
    height = lines_height(item, box_lines)
    leftover = box_lines < total ? leftover(fragments, item, height) : []
    op = TextOp.new(page:, x:, y:, width: @column_width, height: height + 0.01, fragments:, align: item.align,
                    size: item.size, font: item.font, leading: leading(item), character_spacing: spacing(item))
    { op:, height:, leftover: }
  end

  def lines(fragments, item, height, character_spacing = spacing(item))
    box = text_box(fragments, item, height, character_spacing)
    box.render(dry_run: true)
    return 0 if box.height.zero?

    ((box.height + leading(item)) / DraftLayout.mm(pitch(item))).round
  end

  # Rest des Absatzes für die nächste Spalte. Prawn gibt ihn ohne Farbe (grün) und teils ohne weiche Trennstriche
  # zurück, deshalb wird er aus dem Ende der Originalstücke neu gebildet.
  def leftover(fragments, item, height)
    rest = text_box(fragments, item, height + 0.01).render(dry_run: true)
    DraftLayout::Text.tail(fragments, DraftLayout::Text.plain(rest).length) || rest
  end

  def lines_height(item, count) = (count * pitch(item)) - (leading(item) / MM)

  def text_box(fragments, item, height, character_spacing = spacing(item))
    Prawn::Text::Formatted::Box.new(
      fragments.map { |fragment| { font: item.font, size: item.size }.merge(fragment) },
      document: @pdf, at: [0, DraftLayout.mm(PAGE_HEIGHT)], width: DraftLayout.mm(@column_width),
      height: DraftLayout.mm([height, 0].max), align: item.align, leading: leading(item), overflow: :truncate,
      character_spacing:
    )
  end

  # Laufweite (pt, negativ) für den Absatz: die kleinste, mit der er eine Zeile weniger braucht, höchstens
  # item.tightening der mittleren Buchstabenbreite; 0, wenn es keine Zeile spart
  def spacing(item)
    return 0.0 if item.tightening.to_f <= 0

    @spacings[[item, @column_width]] ||= begin
      normal = lines(item.fragments, item, 10_000, 0.0)
      steps = (item.tightening / TIGHTENING_STEP).round
      step = (1..steps).find { |count| lines(item.fragments, item, 10_000, tightened(item, count)) < normal }
      step ? tightened(item, step) : 0.0
    end
  end

  def tightened(item, steps) = -steps * TIGHTENING_STEP * character_width(item)

  def character_width(item)
    @character_widths ||= {}
    @character_widths[[item.font, item.size]] ||= begin
      width = nil
      @pdf.font(item.font, size: item.size) { width = @pdf.width_of(SAMPLE) / SAMPLE.length }
      width
    end
  end

  def pitch(item) = DraftLayout.pitch(item.size)

  def leading(item)
    @leading ||= {}
    @leading[[item.font, item.size]] ||= DraftLayout.leading(@pdf, item.font, item.size)
  end

  # spaltenbreit, höchstens die maximale Höhe der Größe, mal Fotofaktor der Gruppe
  def photo_size(photo, column_width)
    width = [column_width, photo.max_height * photo.aspect].min * @scale
    [width, width / photo.aspect]
  end

  def image_op(page, x, y, width, height, photo)
    ImageOp.new(page:, x:, y:, width:, height:, path: photo.path, credit: photo.credit,
                credit_style: photo.credit_style)
  end
end
