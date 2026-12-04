require 'uri'

module StdUriTemplate

  # Public API
  public

  def self.expand(template, substitutions)
    expand_impl(template, substitutions)
  end

  # Private implementation
  private

  module Operator
    NO_OP = :no_op
    PLUS = :plus
    HASH = :hash
    DOT = :dot
    SLASH = :slash
    SEMICOLON = :semicolon
    QUESTION_MARK = :question_mark
    AMP = :amp
  end

  def self.validate_literal(c, col)
    case c
    when '+', '#', '/', ';', '?', '&', ' ', '!', '=', '$', '|', '*', ':', '~', '-'
      raise ArgumentError, "Illegal character identified in the token at col:#{col}"
    end
  end

  def self.get_max_char(buffer, col)
    return -1 if buffer.nil?

    value = buffer.to_s

    if value.empty?
      -1
    else
      begin
        parsed = Integer(value)
      rescue ArgumentError
        raise ArgumentError, "Cannot parse max chars at col:#{col}"
      end

      if value.start_with?('0')
        raise ArgumentError, "Leading zeros are not allowed in max chars at col:#{col}"
      end

      if parsed < 1 || parsed > 9999
        raise ArgumentError, "Max chars must be between 1 and 9999 at col:#{col}"
      end

      parsed
    end
  end

  def self.get_operator(c, token, col)
    case c
    when '+'
      Operator::PLUS
    when '#'
      Operator::HASH
    when '.'
      Operator::DOT
    when '/'
      Operator::SLASH
    when ';'
      Operator::SEMICOLON
    when '?'
      Operator::QUESTION_MARK
    when '&'
      Operator::AMP
    else
      validate_literal(c, col)
      token << c
      Operator::NO_OP
    end
  end

  def self.expand_impl(str, substitutions)
    result = ''
    token = nil
    operator = nil
    composite = false
    max_char_buffer = nil
    first_token = true

    str.chars.each_with_index do |character, i|
      case character
      when '{'
        token = ''
        first_token = true
      when '}'
        if token
          if !max_char_buffer.nil? && max_char_buffer.empty?
            raise ArgumentError, "Empty prefix after colon at col:#{i}"
          end
          expanded = expand_token(operator, token, composite, get_max_char(max_char_buffer, i), first_token, substitutions, result, i)
          first_token = false if expanded && first_token
          token = nil
          operator = nil
          composite = false
          max_char_buffer = nil
        else
          raise ArgumentError, "Failed to expand token, invalid at col:#{i}"
        end
      when ','
        if token
          if !max_char_buffer.nil? && max_char_buffer.empty?
            raise ArgumentError, "Empty prefix after colon at col:#{i}"
          end
          expanded = expand_token(operator, token, composite, get_max_char(max_char_buffer, i), first_token, substitutions, result, i)
          first_token = false if expanded && first_token
          token = ''
          composite = false
          max_char_buffer = nil
        else
          result << character
        end
      else
        if token
          if operator.nil?
            operator = get_operator(character, token, i)
          elsif max_char_buffer
            if character >= '0' && character <= '9'
              max_char_buffer << character
            else
              raise ArgumentError, "Illegal character identified in the token at col:#{i}"
            end
          else
            if character == ':'
              max_char_buffer = ''
            elsif character == '*'
              composite = true
            else
              validate_literal(character, i)
              token << character
            end
          end
        else
          if character.ord > 0x7F
            character.encode('UTF-8').bytes.each { |b| result << sprintf("%%%02X", b) }
          else
            result << character
          end
        end
      end
    end

    if token.nil?
      result
    else
      raise ArgumentError, 'Unterminated token'
    end
  end

  def self.add_prefix(op, result)
    case op
    when Operator::HASH
      result << '#'
    when Operator::DOT
      result << '.'
    when Operator::SLASH
      result << '/'
    when Operator::SEMICOLON
      result << ';'
    when Operator::QUESTION_MARK
      result << '?'
    when Operator::AMP
      result << '&'
    end
  end

  def self.add_separator(op, result)
    case op
    when Operator::DOT
      result << '.'
    when Operator::SLASH
      result << '/'
    when Operator::SEMICOLON
      result << ';'
    when Operator::QUESTION_MARK, Operator::AMP
      result << '&'
    else
      result << ','
    end
  end

  def self.add_value(op, token, value, result, max_char)
    case op
    when Operator::PLUS, Operator::HASH
      add_expanded_value(nil, value, result, max_char, false)
    when Operator::QUESTION_MARK, Operator::AMP
      result << token + '='
      add_expanded_value(nil, value, result, max_char, true)
    when Operator::SEMICOLON
      result << token
      add_expanded_value('=', value, result, max_char, true)
    when Operator::DOT, Operator::SLASH, Operator::NO_OP
      add_expanded_value(nil, value, result, max_char, true)
    end
  end

  def self.add_value_element(op, token, value, result, max_char)
    case op
    when Operator::PLUS, Operator::HASH
      add_expanded_value(nil, value, result, max_char, false)
    when Operator::QUESTION_MARK, Operator::AMP, Operator::SEMICOLON, Operator::DOT, Operator::SLASH, Operator::NO_OP
      add_expanded_value(nil, value, result, max_char, true)
    end
  end

  def self.reserved?(c)
    case c
    when ':', '/', '?', '#', '[', ']', '@', '!', '$', '&', "'", '(', ')', '*', '+', ',', ';', '='
      true
    else
      false
    end
  end

  def self.add_expanded_value(prefix, value, result, max_char, replace_reserved)
    string_value = convert_native_types(value)
    max = (max_char != -1) ? [max_char, string_value.length].min : string_value.length

    if (max > 0 && !prefix.nil?)
      result << prefix
    end

    max.times do |i|
      character = string_value[i]

      to_append = character
      if replace_reserved || !reserved?(character)
        to_append = URI.encode_www_form_component(character)
      end

      # the hex digits that follow are unreserved and get copied raw
      if character == '%' && !replace_reserved && i + 2 < max && hex_digit?(string_value[i + 1]) && hex_digit?(string_value[i + 2])
        result << '%'
      else
        if character == ' '
          result << "%20"
        elsif character == '%'
          result << "%25"
        elsif character == '*' && replace_reserved
          result << "%2A"
        elsif character == '~'
          result << '~'
        else
          result << to_append
        end
      end
    end
  end

  def self.list?(value)
    value.kind_of?(Array) || value.kind_of?(Enumerable)
  end

  def self.map?(value)
    value.kind_of?(Hash)
  end

  module SubstitutionType
    EMPTY = :empty
    STRING = :string
    LIST = :list
    MAP = :map
  end

  def self.get_substitution_type(value, col)
    if value.nil?
      SubstitutionType::EMPTY
    elsif is_native_type(value)
      SubstitutionType::STRING
    elsif map?(value)
      SubstitutionType::MAP
    elsif list?(value)
      SubstitutionType::LIST
    else
      raise ArgumentError, "Illegal class passed as substitution, found #{value.class} at col:#{col}"
    end
  end

  def self.empty?(subst_type, value)
    case subst_type
    when SubstitutionType::STRING
      value.nil?
    when SubstitutionType::LIST
      value.respond_to?(:empty?) ? value.all?(&:nil?) : true
    when SubstitutionType::MAP
      value.respond_to?(:empty?) ? value.values.all?(&:nil?) : true
    else
      true
    end
  end

  def self.is_native_type(value)
    if (([Integer, Float, String].any? { |type| value.is_a?(type) }) || ([true, false].include? value))
      true
    else
      false
    end
  end

  def self.convert_native_types(value)
    if value.is_a?(Float)
      format_float(value)
    elsif ([Integer, String].any? { |type| value.is_a?(type) }) || ([true, false].include? value)
      value.to_s
    else
      raise ArgumentError, "Illegal class passed as substitution, found #{value.class}"
    end
  end

  # Shortest round-trip digits, written without an exponent; -0.0 is written 0.
  def self.format_float(value)
    return value.to_s unless value.finite?
    return '0' if value.zero?

    negative = value.negative?
    mantissa, exponent = value.to_s.delete_prefix('-').downcase.split('e')
    integer_part, fraction_part = mantissa.split('.')
    fraction_part ||= ''
    digits = integer_part + fraction_part
    point = integer_part.length + exponent.to_i
    leading_zeros = digits.each_char.take_while { |c| c == '0' }.length
    point -= leading_zeros
    digits = digits[leading_zeros..]
    digits = digits.chop while digits.end_with?('0')
    plain = if point <= 0
              "0.#{'0' * -point}#{digits}"
            elsif point >= digits.length
              digits + ('0' * (point - digits.length))
            else
              "#{digits[0, point]}.#{digits[point..]}"
            end
    negative ? "-#{plain}" : plain
  end

  def self.hex_digit?(c)
    (c >= '0' && c <= '9') || (c >= 'A' && c <= 'F') || (c >= 'a' && c <= 'f')
  end

  def self.check_varname(token, col)
    if token.start_with?('.') || token.end_with?('.')
      raise ArgumentError, "Variable name cannot start or end with a dot at col:#{col}"
    end

    if token.include?('..')
      raise ArgumentError, "Variable name cannot contain consecutive dots at col:#{col}"
    end

    i = 0
    while i < token.length
      if token[i] == '%'
        if i + 2 >= token.length || !hex_digit?(token[i + 1]) || !hex_digit?(token[i + 2])
          raise ArgumentError, "Invalid percent encoding in variable name at col:#{col}"
        end
        i += 3
      else
        i += 1
      end
    end
  end

  def self.expand_token(operator, token, composite, max_char, first_token, substitutions, result, col)
    raise ArgumentError, "Found an empty token at col:#{col}" if token.empty?
    check_varname(token, col)

    value = substitutions[token]
    subst_type = get_substitution_type(value, col)
    if (subst_type == SubstitutionType::EMPTY || empty?(subst_type, value))
      return false
    end

    if first_token
      add_prefix(operator, result)
    else
      add_separator(operator, result)
    end

    case subst_type
    when SubstitutionType::STRING
      add_string_value(operator, token, value, result, max_char)
    when SubstitutionType::LIST
      add_list_value(operator, token, value, result, max_char, composite)
    when SubstitutionType::MAP
      add_map_value(operator, token, value, result, max_char, composite)
    end

    true
  end

  def self.add_string_value(operator, token, value, result, max_char)
    add_value(operator, token, value, result, max_char)
  end

  def self.add_list_value(operator, token, value, result, max_char, composite)
    first = true
    value.each do |v|
      next if v.nil?
      if first
        add_value(operator, token, v, result, max_char)
        first = false
      else
        if composite
          add_separator(operator, result)
          add_value(operator, token, v, result, max_char)
        else
          result << ','
          add_value_element(operator, token, v, result, max_char)
        end
      end
    end
    !first
  end

  def self.add_map_value(operator, token, value, result, max_char, composite)
    first = true
    raise ArgumentError, 'Value trimming is not allowed on Maps' if max_char != -1

    value.sort_by { |key, _| key.to_s }.each do |key, val|
      next if val.nil?
      if composite
        add_separator(operator, result) unless first
        add_value_element(operator, token, key.to_s, result, max_char)
        result << '=' if operator != Operator::SEMICOLON || !convert_native_types(val).empty?
      else
        if first
          add_value(operator, token, key.to_s, result, max_char)
        else
          result << ','
          add_value_element(operator, token, key.to_s, result, max_char)
        end
        result << ','
      end
      add_value_element(operator, token, val, result, max_char)
      first = false
    end
    !first
  end
end
