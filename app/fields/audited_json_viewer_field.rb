require "administrate/field/base"

class AuditedJsonViewerField < Administrate::Field::Base
  # An [old, new] pair is a change; anything else, such as a destroyed record's
  # value or a report summary's, is shown as it is.
  def change_text(value)
    if value.is_a?(Array) && value.size == 2
      value.map { |v| value_text(v) }.join(" => ")
    else
      value_text(value)
    end
  end

  private

  def value_text(value)
    value.nil? ? "nil" : value.to_s
  end
end
