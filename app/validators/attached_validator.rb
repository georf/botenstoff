# frozen_string_literal: true

# Prüft eine Active-Storage-Datei auf Vorhandensein, Dateityp und Größe.
#   validates :file, attached: { content_types: %w[application/pdf], max_size: 20.megabytes }
class AttachedValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    return record.errors.add(attribute, :blank) unless value.attached?

    blob = value.blob
    if options[:content_types] && options[:content_types].exclude?(blob.content_type)
      record.errors.add(attribute, :content_type_invalid)
    end
    return unless options[:max_size] && blob.byte_size > options[:max_size]

    record.errors.add(attribute, :file_too_large,
                      max_size: ActiveSupport::NumberHelper.number_to_human_size(options[:max_size], locale: :de))
  end
end
