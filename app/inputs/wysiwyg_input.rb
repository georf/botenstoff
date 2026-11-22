# frozen_string_literal: true

# Editor Trix (app/javascript/controllers/wysiwyg_controller.js), das HTML steht in einem versteckten Feld.
# Erlaubte Formate: ArticleText (Überschrift, Absätze, fett, kursiv, Listen).
class WysiwygInput < SimpleForm::Inputs::Base
  def input(wrapper_options = nil)
    options = merge_wrapper_options(input_html_options, wrapper_options)
    id = options[:id] || "#{object_name}_#{attribute_name}".parameterize(separator: '_')
    @builder.hidden_field(attribute_name, id:, value: object.public_send(attribute_name)) +
      template.content_tag('trix-editor', '', input: id, class: Array(options[:class]) + %w[trix-content article-text],
                                              lang: 'de', data: { controller: 'wysiwyg' })
  end
end
