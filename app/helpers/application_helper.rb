# frozen_string_literal: true

module ApplicationHelper
  # Auswahl „Position im Entwurf“ für ein Foto: automatisch, vor dem ersten Absatz, nach Absatz N
  def image_position_options(paragraph_options)
    [[t('images.card.position_auto'), ''], [t('images.card.position_start'), 0]] +
      paragraph_options.map { |number, text| [t('images.card.position_after', number:, text:), number] }
  end

  # „Text gedrängt“ im Seitenplan: normal, bis 1 %, …
  def tightening_label(percent)
    percent.zero? ? t('page_plans.show.tightening_none') : t('page_plans.show.tightening_option', percent:)
  end
end
