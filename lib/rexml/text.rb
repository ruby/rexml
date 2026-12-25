# frozen_string_literal: true
require 'strscan'
require_relative 'security'
require_relative 'entity'
require_relative 'doctype'
require_relative 'child'
require_relative 'doctype'
require_relative 'parseexception'

module REXML
  # Represents text nodes in an XML document
  class Text < Child
    include Comparable
    # The order in which the substitutions occur
    SPECIALS = [ /&(?!#?[\w-]+;)/u, /</u, />/u, /"/u, /'/u, /\r/u ].freeze
    SUBSTITUTES = ['&amp;', '&lt;', '&gt;', '&quot;', '&apos;', '&#13;'].freeze
    # Characters which are substituted in written strings
    SLAICEPS = [ '<', '>', '"', "'", '&' ].freeze
    SETUTITSBUS = [ /&lt;/u, /&gt;/u, /&quot;/u, /&apos;/u, /&amp;/u ].freeze

    # If +raw+ is true, then REXML leaves the value alone
    attr_accessor :raw

    NEEDS_A_SECOND_CHECK = /(<|&((#{Entity::NAME});|(#0*((?:\d+)|(?:x[a-fA-F0-9]+)));)?)/um
    ENTITY_NAME_PATTERN = /\A#{Entity::NAME}\z/um
    NUMERICENTITY = /&#0*((?:\d+)|(?:x[a-fA-F0-9]+));/
    VALID_CHAR = [
      0x9, 0xA, 0xD,
      (0x20..0xD7FF),
      (0xE000..0xFFFD),
      (0x10000..0x10FFFF)
    ].freeze

    VALID_XML_CHARS = Regexp.new('^['+
      VALID_CHAR.map { |item|
        case item
        when Integer
          [item].pack('U').force_encoding('utf-8')
        when Range
          [item.first, '-'.ord, item.last].pack('UUU').force_encoding('utf-8')
        end
      }.join +
    ']*$').freeze

    # Constructor
    # +arg+ if a String, the content is set to the String.  If a Text,
    # the object is shallowly cloned.
    #
    # +respect_whitespace+ (boolean, false) if true, whitespace is
    # respected
    #
    # +parent+ (nil) if this is a Parent object, the parent
    # will be set to this.
    #
    # +raw+ (nil) This argument can be given three values.
    # If true, then the value of used to construct this object is expected to
    # contain no unescaped XML markup, and REXML will not change the text. If
    # this value is false, the string may contain any characters, and REXML will
    # escape any and all defined entities whose values are contained in the
    # text.  If this value is nil (the default), then the raw value of the
    # parent will be used as the raw value for this node.  If there is no raw
    # value for the parent, and no value is supplied, the default is false.
    # Use this field if you have entities defined for some text, and you don't
    # want REXML to escape that text in output.
    #   Text.new( "<&", false, nil, false ) #-> "&lt;&amp;"
    #   Text.new( "&lt;&amp;", false, nil, false ) #-> "&amp;lt;&amp;amp;"
    #   Text.new( "<&", false, nil, true )  #-> Parse exception
    #   Text.new( "&lt;&amp;", false, nil, true )  #-> "&lt;&amp;"
    #   # Assume that the entity "s" is defined to be "sean"
    #   # and that the entity    "r" is defined to be "russell"
    #   Text.new( "sean russell" )          #-> "&s; &r;"
    #   Text.new( "sean russell", false, nil, true ) #-> "sean russell"
    #
    # +entity_filter+ (nil) This can be an array of entities to match in the
    # supplied text.  This argument is only useful if +raw+ is set to false.
    #   Text.new( "sean russell", false, nil, false, ["s"] ) #-> "&s; russell"
    #   Text.new( "sean russell", false, nil, true, ["s"] ) #-> "sean russell"
    # In the last example, the +entity_filter+ argument is ignored.
    #
    # +illegal+ INTERNAL USE ONLY
    def initialize(arg, respect_whitespace=false, parent=nil, raw=nil,
      entity_filter=nil, illegal=NEEDS_A_SECOND_CHECK )

      @raw = false
      @parent = nil
      @entity_filter = nil

      if parent
        super( parent )
        @raw = parent.raw
      end

      if arg.kind_of? String
        @string = arg.dup
      elsif arg.kind_of? Text
        @string = arg.instance_variable_get(:@string).dup
        @raw = arg.raw
        @entity_filter = arg.instance_variable_get(:@entity_filter)
      else
        raise "Illegal argument of type #{arg.type} for Text constructor (#{arg})"
      end

      @string.squeeze!(" \n\t") unless respect_whitespace
      @string.gsub!(/\r\n?/, "\n")
      @raw = raw unless raw.nil?
      @entity_filter = entity_filter if entity_filter
      clear_cache

      Text.check(@string, illegal) if @raw
    end

    def parent= parent
      super(parent)
      Text.check(@string, NEEDS_A_SECOND_CHECK) if @raw and @parent
    end

    # check for illegal characters
    def Text.check string, pattern, doctype = nil

      # illegal anywhere
      if !string.match?(VALID_XML_CHARS)
        string.chars.each do |c|
          case c.ord
          when *VALID_CHAR
          else
            raise "Illegal character #{c.inspect} in raw string #{string.inspect}"
          end
        end
      end

      return string unless string.include?("&") || string.include?("<")

      scanner = StringScanner.new(string)
      while scanner.skip_until(/<|&/)
        if scanner.matched == "<"
          raise "Illegal character \"<\" in raw string #{string.inspect}"
        end

        unless (value = scanner.scan_until(/[^\s];/))
          raise "Illegal character \"&\" in raw string #{string.inspect}"
        end
        value.chop!

        if /\s/.match?(value)
          raise "Illegal character \"&\" in raw string #{string.inspect}"
        end

        if value[0] == "#"
          character_reference = value[1..-1]

          unless (/\A(\d+|x[0-9a-fA-F]+)\z/.match?(character_reference))
            if character_reference[0] == "x" || character_reference[-1] == "x"
              raise "Illegal character \"&\" in raw string #{string.inspect}"
            else
              raise "Illegal character #{string.inspect} in raw string #{string.inspect}"
            end
          end

          case (character_reference[0] == "x" ? character_reference[1..-1].to_i(16) : character_reference[0..-1].to_i)
          when *VALID_CHAR
          else
            raise "Illegal character #{string.inspect} in raw string #{string.inspect}"
          end
        elsif !(ENTITY_NAME_PATTERN.match?(value))
          raise "Illegal character \"&\" in raw string #{string.inspect}"
        end
      end

      string
    end

    def node_type
      :text
    end

    def empty?
      @string.size==0
    end


    def clone
      Text.new(self, true)
    end


    # Appends text to this text node.  The text is appended in the +raw+ mode
    # of this text node.
    #
    # +returns+ the text itself to enable method chain like
    # 'text << "XXX" << "YYY"'.
    def <<( to_append )
      @string << to_append.gsub( /\r\n?/, "\n" )
      clear_cache
      self
    end


    # +other+ a String or a Text
    # +returns+ the result of (to_s <=> arg.to_s)
    def <=>( other )
      to_s() <=> other.to_s
    end

    def doctype
      @parent&.document&.doctype
    end

    REFERENCE = /#{Entity::REFERENCE}/
    # Returns the string value of this text node.  This string is always
    # escaped, meaning that it is a valid XML text node string, and all
    # entities that can be escaped, have been inserted.  This method respects
    # the entity filter set in the constructor.
    #
    #   # Assume that the entity "s" is defined to be "sean", and that the
    #   # entity "r" is defined to be "russell"
    #   t = Text.new( "< & sean russell", false, nil, false, ['s'] )
    #   t.to_s   #-> "&lt; &amp; &s; russell"
    #   t = Text.new( "< & &s; russell", false, nil, false )
    #   t.to_s   #-> "&lt; &amp; &s; russell"
    #   u = Text.new( "sean russell", false, nil, true )
    #   u.to_s   #-> "sean russell"
    def to_s
      return @string if @raw
      @normalized ||= Text::normalize( @string, doctype, @entity_filter )
    end

    def inspect
      @string.inspect
    end

    # Returns the string value of this text.  This is the text without
    # entities, as it might be used programmatically, or printed to the
    # console.  This ignores the 'raw' attribute setting, and any
    # entity_filter.
    #
    #   # Assume that the entity "s" is defined to be "sean", and that the
    #   # entity "r" is defined to be "russell"
    #   t = Text.new( "< & sean russell", false, nil, false, ['s'] )
    #   t.value   #-> "< & sean russell"
    #   t = Text.new( "< & &s; russell", false, nil, false )
    #   t.value   #-> "< & sean russell"
    #   u = Text.new( "sean russell", false, nil, true )
    #   u.value   #-> "sean russell"
    def value
      @unnormalized ||= Text::unnormalize(@string, doctype,
                                          entity_expansion_text_limit: document&.entity_expansion_text_limit)
    end

    # Sets the contents of this text node.  This expects the text to be
    # unnormalized.  It returns self.
    #
    #   e = Element.new( "a" )
    #   e.add_text( "foo" )   # <a>foo</a>
    #   e[0].value = "bar"    # <a>bar</a>
    #   e[0].value = "<a>"    # <a>&lt;a&gt;</a>
    def value=( val )
      @string = val.gsub( /\r\n?/, "\n" )
      clear_cache
      @raw = false
    end

    def wrap(string, width, addnewline=false)
      # Recursively wrap string at width.
      return string if string.length <= width
      place = string.rindex(' ', width) # Position in string with last ' ' before cutoff
      if addnewline
        "\n" + string[0,place] + "\n" + wrap(string[place+1..-1], width)
      else
        string[0,place] + "\n" + wrap(string[place+1..-1], width)
      end
    end

    def indent_text(string, level=1, style="\t", indentfirstline=true)
      Kernel.warn("#{self.class.name}#indent_text is deprecated. See REXML::Formatters", uplevel: 1)
      return string if level < 0

      new_string = +''
      string.each_line { |line|
        indent_string = style * level
        new_line = (indent_string + line).sub(/[\s]+$/,'')
        new_string << new_line
      }
      new_string.strip! unless indentfirstline
      new_string
    end

    # == DEPRECATED
    # See REXML::Formatters
    #
    def write( writer, indent=-1, transitive=false, ie_hack=false )
      Kernel.warn("#{self.class.name}#write is deprecated.  See REXML::Formatters", uplevel: 1)
      formatter = if indent > -1
          REXML::Formatters::Pretty.new( indent )
        else
          REXML::Formatters::Default.new
        end
      formatter.write( self, writer )
    end

    # FIXME
    # This probably won't work properly
    def xpath
      @parent.xpath + "/text()"
    end

    # Writes out text, substituting special characters beforehand.
    # +out+ A String, IO, or any other object supporting <<( String )
    # +input+ the text to substitute and the write out
    #
    #   z=utf8.unpack("U*")
    #   ascOut=""
    #   z.each{|r|
    #     if r <  0x100
    #       ascOut.concat(r.chr)
    #     else
    #       ascOut.concat(sprintf("&#x%x;", r))
    #     end
    #   }
    #   puts ascOut
    def write_with_substitution out, input
      copy = input.clone
      # Doing it like this rather than in a loop improves the speed
      copy.gsub!( SPECIALS[0], SUBSTITUTES[0] )
      copy.gsub!( SPECIALS[1], SUBSTITUTES[1] )
      copy.gsub!( SPECIALS[2], SUBSTITUTES[2] )
      copy.gsub!( SPECIALS[3], SUBSTITUTES[3] )
      copy.gsub!( SPECIALS[4], SUBSTITUTES[4] )
      copy.gsub!( SPECIALS[5], SUBSTITUTES[5] )
      out << copy
    end

    private
    def clear_cache
      @normalized = nil
      @unnormalized = nil
    end

    # Reads text, substituting entities
    #
    # Deprecated since 3.4.5. Use Text.unnormalize instead.
    def Text::read_with_substitution( input, illegal=nil )
      Kernel.warn("#{name}.read_with_substitution is deprecated. " +
                  "Use #{name}.unnormalize instead.", uplevel: 1)
      copy = input.to_s
      if illegal and copy =~ illegal
        raise ParseException.new( "malformed text: Illegal character #$& in \"#{copy}\"" )
      end
      unnormalize(copy)
    end

    EREFERENCE = /&(?!#{Entity::NAME};)/
    DEFAULT_ENTITY_REPLACEMENTS = { "&" => "&amp;", ">" => "&gt;", "<" => "&lt;", '"' => "&quot;", "'" => "&apos;" }.freeze
    DEFAULT_ENTITY_PATTERN = /[&><"']/
    PREDEFINED_ENTITY_NAMES = %w[amp gt lt quot apos].freeze
    private_constant :DEFAULT_ENTITY_REPLACEMENTS, :DEFAULT_ENTITY_PATTERN, :PREDEFINED_ENTITY_NAMES

    # Escapes all possible entities
    def Text::normalize( input, doctype=nil, entity_filter=nil )
      copy = input.to_s
      return copy if copy.empty?

      if doctype && !doctype.entities.equal?(DocType::DEFAULT_ENTITIES)
        replacements = nil
        doctype.entities.each_value do |entity|
          next if PREDEFINED_ENTITY_NAMES.include?(entity.name)
          value = entity.value
          next if value.nil? || value.empty?
          next if value.match?(DEFAULT_ENTITY_PATTERN)
          next if entity_filter&.include?(entity.name)
          next unless copy.include?(value)
          replacements ||= DEFAULT_ENTITY_REPLACEMENTS.dup
          replacements[value] ||= "&#{entity.name};"
        end
        return copy.gsub(Regexp.union(replacements.keys), replacements) if replacements
      end

      return copy unless copy.match?(DEFAULT_ENTITY_PATTERN)
      copy.gsub(DEFAULT_ENTITY_PATTERN, DEFAULT_ENTITY_REPLACEMENTS)
    end

    # Unescapes all possible entities
    def Text::unnormalize( string, doctype=nil, filter=nil, illegal=nil, entity_expansion_text_limit: nil, expanding: nil )
      is_valid = string.valid_encoding?
      has_cr = string.include?("\r")
      has_amp = string.include?("&")
      return string.dup if is_valid && !has_cr && !has_amp

      rv = has_cr ? string.gsub( /\r\n?/, "\n" ) : string
      return rv.dup if is_valid && !has_amp

      entity_expansion_text_limit ||= Security.entity_expansion_text_limit
      sum = 0
      rv.gsub( REFERENCE ) {
        s = Text.expand($&, doctype, filter, expanding: expanding)
        if sum + s.bytesize > entity_expansion_text_limit
          raise "entity expansion has grown too large"
        else
          sum += s.bytesize
        end
        s
      }
    end

    # Expands a numeric character reference's code point to a String.
    # Code points that are not valid XML characters are rejected, matching
    # the validation Text.check applies to literal references. This keeps the
    # entity-expansion path from emitting XML-forbidden characters (NUL,
    # control chars, U+FFFE/U+FFFF, code points beyond U+10FFFF, ...).
    def Text.expand_character_reference(code_point, reference)
      case code_point
      when *VALID_CHAR
        [code_point].pack('U*')
      else
        raise ParseException.new("Illegal character reference: <#{reference}>")
      end
    end

    def Text.expand(ref, doctype, filter, expanding: nil)
      if ref[1] == ?#
        if ref[2] == ?x
          expand_character_reference(ref[3...-1].to_i(16), ref)
        else
          expand_character_reference(ref[2...-1].to_i, ref)
        end
      elsif ref == '&amp;'
        '&'
      elsif filter and filter.include?( ref[1...-1] )
        ref
      elsif doctype
        doctype.entity( ref[1...-1], expanding: expanding ) or ref
      else
        entity_value = DocType::DEFAULT_ENTITIES[ ref[1...-1] ]
        entity_value ? entity_value.value : ref
      end
    end
  end
end
