# frozen_string_literal: true

# Setzt eine Seitengruppe (DraftRenderer::Group) mit ihren Beiträgen zu Zeichenbefehlen zusammen: Titelkopf auf
# Seite 1, Überschriften, Fließtext in Spalten (DraftLayout::Flow), Darstellungen (Kasten, Liste, Fotos rechts,
# Kalender-Rubriken, Foto über die ganze Seite), fehlender Text und leere Seiten.
class DraftLayout::Composer
  include DraftLayout

  LineOp = Data.define(:page, :x1, :y1, :x2, :y2, :width, :color)
  RectOp = Data.define(:page, :x, :y, :width, :height, :color, :dash)
  # Ergebnis einer Gruppe: Zeichenbefehle, letzte Seite, Lücken, Startseite je Artikel
  GroupResult = Data.define(:ops, :first_page, :last_page, :holes, :starts)
  ArticleResult = Data.define(:ops, :page, :bottom, :holes, :start)

  WAPPEN_PATH = Rails.root.join('app/assets/images/wappen.png').to_s
  MASTHEAD_HEIGHT = 26.0
  HEADING_SIZE = 16
  BOX_HEADING_SIZE = 10
  BOX_PADDING_X = 3.0
  BOX_PADDING_Y = 2.5
  LABEL_SIZE = 9.5
  # Platz für Überschrift und ein paar Zeilen, sonst beginnt der Beitrag auf der nächsten Seite
  MIN_ARTICLE_START = 30.0
  PAGE_PHOTO_HEIGHT = 242.0
  BOX_LAYOUTS = %w[box list].freeze

  def initialize(pdf, issue)
    @pdf = pdf
    @issue = issue
    @aspects = {}
    # Laufweite je Absatz (Text gedrängt), bleibt über die Durchläufe der Anpassung erhalten
    @spacings = {}
  end

  # scale: Faktor für alle Fotos der Gruppe (Anpassung, damit sie auf ihre Seiten passt)
  def group(group, page, scale: 1.0)
    @scale = scale
    ops = []
    holes = []
    starts = {}
    first_page = page
    y = DraftLayout.top_margin(page)
    y = masthead(ops) if page == 1
    group.pages.each do |plan_page|
      next ops.push(empty_page(page, plan_page[:number])) if plan_page[:empty]

      plan_page[:articles].each do |draft_article|
        result = article(draft_article, page, y)
        ops.concat(result.ops)
        holes.concat(result.holes)
        starts[draft_article.article.id] = result.start
        page = result.page
        y = result.bottom + ARTICLE_GAP
      end
    end
    GroupResult.new(ops:, first_page:, last_page: page, holes:, starts:)
  end

  private

  def article(draft_article, page, y)
    if y > DraftLayout.top_margin(page) && BOTTOM - y < MIN_ARTICLE_START
      page += 1
      y = DraftLayout.top_margin(page)
    end
    @tightening = draft_article.article.tightening / 100.0
    return box_article(draft_article, page, y) if BOX_LAYOUTS.include?(draft_article.layout_style)

    ops = []
    start = page
    y = heading(ops, draft_article.heading, page, y) if draft_article.heading
    result = if !draft_article.text? then missing(draft_article, page, y)
             elsif draft_article.photos_right? then photos_right(draft_article, page, y)
             else body(draft_article, page, y)
             end
    ArticleResult.new(ops: ops + result.ops, page: result.page, bottom: result.bottom, holes: result.holes, start:)
  end

  # Fließtext in Gruppen: Kalender-Rubriken und Fotos über die ganze Seite unterbrechen die Spalten
  def body(draft_article, page, y)
    ops = []
    holes = []
    draft_article.item_groups.each_with_index do |items, index|
      y += PARAGRAPH_GAP unless index.zero?
      if draft_article.label?(items.first)
        page, y = label(ops, items.first.text, page, y)
      elsif draft_article.page_figure?(items.first)
        page, y = page_photo(ops, photo(items.first), page, y)
      else
        result = flow(items.flat_map { |item| flow_items(item) }, draft_article.columns).call(page, y)
        ops.concat(result.ops)
        holes.concat(result.holes)
        page = result.page
        y = result.bottom
      end
    end
    ArticleResult.new(ops:, page:, bottom: y, holes:, start: nil)
  end

  # Kasten/Liste: kleinere Schrift, linksbündig, nicht über Seiten geteilt
  def box_article(draft_article, page, y)
    2.times do
      result = box_at(draft_article, page, y)
      return result if result.page == page || y <= DraftLayout.top_margin(page)

      page += 1
      y = DraftLayout.top_margin(page)
    end
  end

  def box_at(draft_article, page, y)
    border = draft_article.layout_style == 'box'
    padding_x = border ? BOX_PADDING_X : 0
    padding_y = border ? BOX_PADDING_Y : 0
    ops = []
    top = y
    y += padding_y
    if draft_article.heading
      y = text(ops, [{ text: draft_article.heading, styles: [:bold] }], page, y, size: BOX_HEADING_SIZE, font: 'Sans',
                                                                                 align: :left, offset: padding_x,
                                                                                 width: TEXT_WIDTH - (2 * padding_x))
      y += 1.5
    end
    result = flow(box_items(draft_article), draft_article.columns, width: TEXT_WIDTH - (2 * padding_x),
                                                                   offset: padding_x).call(page, y)
    bottom = result.bottom + padding_y
    if border && result.page == page
      ops.push(RectOp.new(page:, x: DraftLayout.left_margin(page), y: top, width: TEXT_WIDTH, height: bottom - top,
                          color: GREEN, dash: false))
    end
    ArticleResult.new(ops: ops + result.ops, page: result.page, bottom:, holes: result.holes, start: page)
  end

  # Leitartikel Seite 1: Text in den linken Spalten, Fotos untereinander in der schmaleren rechten Spalte; die
  # Fotos werden kleiner (bis MIN_PHOTO_SCALE), damit die Fotospalte nicht länger als der Text ist
  def photos_right(draft_article, page, y)
    text_width, photo_width = draft_article.photos_right_widths
    columns = draft_article.text_columns
    area = (columns * text_width) + ((columns - 1) * COLUMN_GAP)
    items = draft_article.blocks.flat_map { |block| paragraphs(block) }
    photos = draft_article.figures.map { |figure| photo(figure) }
    sizes = photos.map do |item|
      width = [photo_width, item.max_height * item.aspect].min * @scale
      [width, width / item.aspect]
    end
    photo_height = sizes.sum(&:last) + ([photos.size - 1, 0].max * PHOTO_SPACE_BELOW)
    text_flow = DraftLayout::Flow.new(@pdf, items, columns:, width: area, spacings: @spacings)
    result = text_flow.call(page, y)
    if result.page == page && result.bottom - y < photo_height * MIN_PHOTO_SCALE
      # Text länger laufen lassen, bis neben die verkleinerten Fotos
      result = text_flow.call(page, y, bottom_limit: y + (photo_height * MIN_PHOTO_SCALE), balance: false)
    end
    factor = [[(result.bottom - y) / photo_height, 1.0].min, MIN_PHOTO_SCALE].max
    ops = result.ops.dup
    top = y
    x = DraftLayout.left_margin(page) + area + COLUMN_GAP
    photos.zip(sizes).each do |item, (width, height)|
      width *= factor
      height *= factor
      ops.push(DraftLayout::Flow::ImageOp.new(page:, x: x + ((photo_width - width) / 2), y: top, width:, height:,
                                              path: item.path, credit: item.credit, credit_style: item.credit_style))
      top += height + PHOTO_SPACE_BELOW
    end
    bottom = result.page == page ? [result.bottom, top - PHOTO_SPACE_BELOW].max : result.bottom
    ArticleResult.new(ops:, page: result.page, bottom:, holes: result.holes, start: nil)
  end

  # Foto über die ganze Satzbreite; passt es nicht mehr, wird es bis MIN_PHOTO_SCALE kleiner, sonst nächste Seite
  def page_photo(ops, item, page, y)
    width = [TEXT_WIDTH, PAGE_PHOTO_HEIGHT * item.aspect].min * @scale
    height = width / item.aspect
    available = BOTTOM - y
    if height > available
      if available >= height * MIN_PHOTO_SCALE
        width *= available / height
        height = available
      else
        page += 1
        y = DraftLayout.top_margin(page)
      end
    end
    x = DraftLayout.left_margin(page) + ((TEXT_WIDTH - width) / 2)
    ops.push(DraftLayout::Flow::ImageOp.new(page:, x:, y:, width:, height:, path: item.path, credit: item.credit,
                                            credit_style: item.credit_style))
    [page, y + height + PHOTO_SPACE_BELOW]
  end

  # Kalender-Rubrik: fett, Strich über die ganze Breite
  def label(ops, text, page, y)
    if BOTTOM - y < 20
      page += 1
      y = DraftLayout.top_margin(page)
    end
    y = text(ops, [{ text:, styles: [:bold] }], page, y, size: LABEL_SIZE, font: 'Sans', align: :left) + 1
    left = DraftLayout.left_margin(page)
    ops.push(LineOp.new(page:, x1: left, y1: y, x2: left + TEXT_WIDTH, y2: y, width: 0.3, color: TEXT_COLOR))
    [page, y + 2.5]
  end

  def missing(draft_article, page, y)
    ops = missing_box(page, y, I18n.t('draft.text_missing'))
    bottom = y + 12
    # ohne Text belegt ein mehrseitig geplanter Beitrag trotzdem seine Seiten
    article = draft_article.article
    (article.last_page - article.page_from).times do
      page += 1
      y = DraftLayout.top_margin(page)
      ops.concat(missing_box(page, y, I18n.t('draft.text_missing_continued', title: draft_article.heading)))
      bottom = y + 12
    end
    ArticleResult.new(ops:, page:, bottom:, holes: [], start: nil)
  end

  def missing_box(page, y, message)
    [
      RectOp.new(page:, x: DraftLayout.left_margin(page), y:, width: TEXT_WIDTH, height: 12, color: MISSING_COLOR,
                 dash: true),
      text_op([{ text: message, styles: [:italic], color: MISSING_COLOR }], page, y + 3.5,
              size: BODY_SIZE, font: 'Serif', align: :center),
    ]
  end

  def empty_page(page, number)
    text_op([{ text: I18n.t('draft.empty_page', number:), styles: [:italic], color: '9A9A9A' }], page,
            DraftLayout.top_margin(page) + 100, size: 14, font: 'Sans', align: :center)
  end

  # Überschrift grün, fett, kursiv, zentriert über die ganze Breite
  def heading(ops, title, page, y)
    text(ops, [{ text: title, styles: %i[bold italic], color: GREEN }], page, y, size: HEADING_SIZE, font: 'Sans',
                                                                                 align: :center) + 3
  end

  # Wappen, „Unser Dorfbote“, Untertitel und Ausgabe, grüne Linie; gibt die Oberkante für den Inhalt zurück
  def masthead(ops)
    top = FIRST_TOP_MARGIN
    left = DraftLayout.left_margin(1)
    image = Vips::Image.new_from_file(WAPPEN_PATH)
    width = MASTHEAD_HEIGHT * image.width / image.height
    ops.push(DraftLayout::Flow::ImageOp.new(page: 1, x: left, y: top, width:, height: MASTHEAD_HEIGHT,
                                            path: WAPPEN_PATH, credit: nil, credit_style: nil))
    info = left + width + 6
    info_width = TEXT_WIDTH - width - 6
    text(ops, [{ text: 'Unser Dorfbote', color: GREEN }], 1, top + 2, size: 34, font: 'Title', align: :left,
                                                                      offset: width + 6, width: info_width)
    line = [{ text: I18n.t('draft.subtitle') }]
    issue = [{ text: [@issue.title, @issue.month_label].compact.join(' | ') }]
    ops.push(text_op(line, 1, top + MASTHEAD_HEIGHT - 5, size: 9, font: 'Serif', align: :left, x: info,
                                                         width: info_width))
    ops.push(text_op(issue, 1, top + MASTHEAD_HEIGHT - 5, size: 9, font: 'Serif', align: :right, x: info,
                                                          width: info_width))
    rule = top + MASTHEAD_HEIGHT + 3
    ops.push(LineOp.new(page: 1, x1: left, y1: rule, x2: left + TEXT_WIDTH, y2: rule, width: 0.6, color: GREEN))
    rule + 5
  end

  # Text über die ganze Breite (oder width ab offset) setzen; gibt die Unterkante zurück
  def text(ops, fragments, page, y, size:, font:, align:, offset: 0, width: TEXT_WIDTH)
    op = text_op(fragments, page, y, size:, font:, align:, x: DraftLayout.left_margin(page) + offset, width:)
    ops.push(op)
    y + op.height
  end

  def text_op(fragments, page, y, size:, font:, align:, x: nil, width: TEXT_WIDTH)
    x ||= DraftLayout.left_margin(page)
    leading = DraftLayout.leading(@pdf, font, size)
    box = Prawn::Text::Formatted::Box.new(fragments.map { |fragment| { font:, size: }.merge(fragment) },
                                          document: @pdf, at: [0, DraftLayout.mm(PAGE_HEIGHT)],
                                          width: DraftLayout.mm(width), height: DraftLayout.mm(PAGE_HEIGHT),
                                          align:, leading:)
    box.render(dry_run: true)
    DraftLayout::Flow::TextOp.new(page:, x:, y:, width:, height: (box.height / MM) + 0.01, fragments:, align:, size:,
                                  font:, leading:)
  end

  def flow(items, columns, width: TEXT_WIDTH, offset: 0)
    DraftLayout::Flow.new(@pdf, items, columns:, width:, offset:, scale: @scale, spacings: @spacings)
  end

  def box_items(draft_article)
    draft_article.items.flat_map do |item|
      next [photo(item)] if item.is_a?(DraftArticle::Figure)

      paragraphs(item, size: SMALL_SIZE, align: :left, gap: 0.0)
    end
  end

  def flow_items(item)
    item.is_a?(DraftArticle::Figure) ? [photo(item)] : paragraphs(item)
  end

  # ein Block (p, h3, h4, address, ul, ol) → Absätze für den Fluss; Unterschrift rechtsbündig, Zwischenüberschrift
  # beim nächsten Absatz
  def paragraphs(block, size: BODY_SIZE, align: nil, gap: PARAGRAPH_GAP)
    list = DraftLayout::Text.paragraphs(block.html)
    list.each_with_index.map do |fragments, index|
      DraftLayout::Flow::Paragraph.new(fragments:, align: align || (block.author ? :right : :justify), size:,
                                       font: 'Serif', gap: index == list.size - 1 ? gap : 0.0,
                                       tightening: block.author ? 0.0 : @tightening,
                                       keep_with_next: block.subheading?)
    end
  end

  def photo(figure)
    path = figure.path.delete_prefix('file://')
    credit = I18n.t('draft.photo', photographer: figure.photographer.presence || I18n.t('draft.photographer_missing'))
    DraftLayout::Flow::Photo.new(path:, aspect: aspect(path), max_height: DraftArticle::PHOTO_HEIGHTS.fetch(figure.size),
                                 credit:, credit_style: figure.credit_style, placement: figure.placement)
  end

  def aspect(path)
    @aspects[path] ||= Vips::Image.new_from_file(path).then { |image| image.width.to_f / image.height }
  end
end
