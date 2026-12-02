# frozen_string_literal: false

require 'set'

module REXML
  # If you add a method, keep in mind two things:
  # (1) the first argument will always be a list of nodes from which to
  # filter.  In the case of context methods (such as position), the function
  # should return an array with a value for each child in the array.
  # (2) all method calls from XML will have "-" replaced with "_".
  # Therefore, in XML, "local-name()" is identical (and actually becomes)
  # "local_name()"
  class FunctionsClass # :nodoc:
    def initialize
      @context = nil
      @node_indexes = nil
    end

    AVAILABLE_FUNCTIONS = %w[
      boolean
      ceiling
      concat
      contains
      count
      false
      floor
      id
      lang
      last
      local-name
      name
      namespace-uri
      normalize-space
      not
      number
      position
      round
      starts-with
      string
      string-length
      substring
      substring-after
      substring-before
      sum
      translate
      true
    ].to_set.freeze

    def context=(value); @context = value; end

    # The evaluation's shared index cache, set by XPathParser so that sorting
    # here does not re-index the same children for every call.  It is
    # nil for the shared Functions instance, which is reachable without going
    # through XPathParser; sort then caches for one call only.
    def node_indexes=(value); @node_indexes = value; end

    # Returns the last node of the given list of nodes.
    def last( )
      @context[:size]
    end

    def position( )
      @context[:position]
    end

    # Returns the size of the given list of nodes.
    def count( node_set )
      require_node_set("count", node_set).size
    end

    # Since REXML is non-validating, this method is not implemented as it
    # requires a DTD
    def id( object )
      []
    end

    def local_name(node_set=nil)
      node_set = require_node_set("local-name", node_set, optional: true)
      target_named_node(node_set)&.local_name || ""
    end

    def namespace_uri( node_set=nil )
      node_set = require_node_set("namespace-uri", node_set, optional: true)
      target_named_node(node_set)&.namespace || ""
    end

    def name( node_set=nil )
      node_set = require_node_set("name", node_set, optional: true)
      target_named_node(node_set)&.expanded_name || ""
    end

    # Helper method.
    def target_named_node(node_set = nil)
      node =
        case node_set
        when nil
          @context[:node]
        when Array
          XPathParser.sort(node_set, @node_indexes).first
        end
      node if node.respond_to?(:namespace)
    end

    # A node-set is converted to a string by returning the string-value of the
    # node in the node-set that is first in document order. If the node-set is
    # empty, an empty string is returned.
    #
    # A number is converted to a string as follows
    #
    # NaN is converted to the string NaN
    #
    # positive zero is converted to the string 0
    #
    # negative zero is converted to the string 0
    #
    # positive infinity is converted to the string Infinity
    #
    # negative infinity is converted to the string -Infinity
    #
    # if the number is an integer, the number is represented in decimal form
    # as a Number with no decimal point and no leading zeros, preceded by a
    # minus sign (-) if the number is negative
    #
    # otherwise, the number is represented in decimal form as a Number
    # including a decimal point with at least one digit before the decimal
    # point and at least one digit after the decimal point, preceded by a
    # minus sign (-) if the number is negative; there must be no leading zeros
    # before the decimal point apart possibly from the one required digit
    # immediately before the decimal point; beyond the one required digit
    # after the decimal point there must be as many, but only as many, more
    # digits as are needed to uniquely distinguish the number from all other
    # IEEE 754 numeric values.
    #
    # The boolean false value is converted to the string false. The boolean
    # true value is converted to the string true.
    #
    # An object of a type other than the four basic types is converted to a
    # string in a way that is dependent on that type.
    def string( object=@context[:node] )
      if object.respond_to?(:node_type)
        case object.node_type
        when :attribute
          object.value
        when :element
          string_value(object)
        when :document
          string_value(object.root)
        when :processing_instruction
          object.content
        else
          object.to_s
        end
      else
        case object
        when Array
          string(XPathParser.sort(object, @node_indexes).first)
        when Float
          if object.nan?
            "NaN"
          elsif object.infinite?
            object > 0 ? "Infinity" : "-Infinity"
          else
            integer = object.to_i
            if object == integer
              "%d" % integer
            else
              str = object.to_s
              if str.include?("e-")
                sign = str.start_with?("-") ? "-" : ""
                mantissa, exp = str.delete_prefix("-").split("e-", 2)
                digits = mantissa.delete(".").sub(/0+\z/, "")
                "#{sign}0.#{'0' * (exp.to_i - 1)}#{digits}"
              else
                str
              end
            end
          end
        else
          object.to_s
        end
      end
    end

    # A node-set is converted to a string by
    # returning the concatenation of the string-value
    # of each of the children of the node in the
    # node-set that is first in document order.
    # If the node-set is empty, an empty string is returned.
    def string_value( o )
      rv = ""
      o.children.each { |e|
        if e.node_type == :text
          rv << e.to_s
        elsif e.node_type == :element
          rv << string_value( e )
        end
      }
      rv
    end

    def concat( *objects )
      concatenated = ""
      objects.each do |object|
        concatenated << string(object)
      end
      concatenated
    end

    # Fixed by Mike Stok
    def starts_with( string, test )
      string(string).index(string(test)) == 0
    end

    # Fixed by Mike Stok
    def contains( string, test )
      string(string).include?(string(test))
    end

    # Kouhei fixed this
    def substring_before( string, test )
      ruby_string = string(string)
      ruby_index = ruby_string.index(string(test))
      if ruby_index.nil?
        ""
      else
        ruby_string[ 0...ruby_index ]
      end
    end

    # Kouhei fixed this too
    def substring_after( string, test )
      ruby_string = string(string)
      ruby_test = string(test)
      ruby_index = ruby_string.index(ruby_test)
      if ruby_index.nil?
        ""
      else
        ruby_string[(ruby_index + ruby_test.length)..-1]
      end
    end

    # Take equal portions of Mike Stok and Sean Russell; mix
    # vigorously, and pour into a tall, chilled glass.  Serves 10,000.
    def substring( string, start, length=nil )
      ruby_string = string(string)
      # The returned substring contains each character whose position p
      # satisfies: round(start) <= p < round(start) + round(length)
      first = round(start)
      last = if length.nil?
               Float::INFINITY
             else
               first + round(length)
             end
      # This is also false when first or last is NaN.
      return '' unless first < last

      ruby_start = first < 1 ? 0 : first - 1
      if last > ruby_string.length
        ruby_string[ruby_start..-1] || ''
      elsif last - 1 > ruby_start
        ruby_string[ruby_start...(last - 1)]
      else
        ''
      end
    end

    def string_length( object=@context[:node] )
      string(object).length
    end

    def normalize_space( object=@context[:node] )
      string(object).strip.gsub(/\s+/um, ' ')
    end

    # This is entirely Mike Stok's beast
    def translate( string, tr1, tr2 )
      from = string(tr1)
      to = string(tr2)

      # the map is our translation table.
      #
      # if a character occurs more than once in the
      # from string then we ignore the second &
      # subsequent mappings
      #
      # if a character maps to nil then we delete it
      # in the output.  This happens if the from
      # string is longer than the to string
      #
      # there's nothing about - or ^ being special in
      # http://www.w3.org/TR/xpath#function-translate
      # so we don't build ranges or negated classes

      map = Hash.new
      0.upto(from.length - 1) { |pos|
        from_char = from[pos]
        unless map.has_key? from_char
          map[from_char] =
          if pos < to.length
            to[pos]
          else
            nil
          end
        end
      }

      if ''.respond_to? :chars
        string(string).chars.collect { |c|
          if map.has_key? c then map[c] else c end
        }.compact.join
      else
        string(string).unpack('U*').collect { |c|
          if map.has_key? c then map[c] else c end
        }.compact.pack('U*')
      end
    end

    def boolean(object=@context[:node])
      case object
      when true, false
        object
      when Float
        return false if object.zero?
        return false if object.nan?
        true
      when Numeric
        not object.zero?
      when String
        not object.empty?
      when Array
        not object.empty?
      else
        object ? true : false
      end
    end

    # UNTESTED
    def not( object )
      not boolean( object )
    end

    # UNTESTED
    def true( )
      true
    end

    # UNTESTED
    def false(  )
      false
    end

    # UNTESTED
    def lang( language )
      lang = false
      node = @context[:node]
      attr = nil
      until node.nil?
        if node.node_type == :element
          attr = node.attributes["xml:lang"]
          unless attr.nil?
            lang = compare_language(string(language), attr)
            break
          else
          end
        end
        node = node.parent
      end
      lang
    end

    def compare_language lang1, lang2
      lang1 = lang1.downcase
      lang2 = lang2.downcase
      lang2 == lang1 or lang2.start_with?("#{lang1}-")
    end

    # a string that consists of optional whitespace followed by an optional
    # minus sign followed by a Number followed by whitespace is converted to
    # the IEEE 754 number that is nearest (according to the IEEE 754
    # round-to-nearest rule) to the mathematical value represented by the
    # string; any other string is converted to NaN
    #
    # boolean true is converted to 1; boolean false is converted to 0
    #
    # a node-set is first converted to a string as if by a call to the string
    # function and then converted in the same way as a string argument
    #
    # an object of a type other than the four basic types is converted to a
    # number in a way that is dependent on that type
    def number(object=@context[:node])
      case object
      when true
        Float(1)
      when false
        Float(0)
      when Array
        number(string(object))
      when Numeric
        object.to_f
      else
        str = string(object)
        case str.strip
        when /\A\s*(-?(?:\d+(?:\.\d*)?|\.\d+))\s*\z/
          $1.to_f
        else
          Float::NAN
        end
      end
    end

    def sum( nodes )
      nodes = require_node_set("sum", nodes)
      nodes.inject(0) { |r,n| r + number(string(n)) }
    end

    def require_node_set(function_name, value, optional: false)
      return nil if optional && value.nil?
      return value if value.is_a?(Array)
      return [value] if value.is_a?(REXML::Node)
      raise TypeError,
            "#{function_name}() expected a node-set, got a #{xpath_value_kind(value)}"
    end
    private :require_node_set

    def xpath_value_kind(value)
      case value
      when String then "string"
      when Numeric then "number"
      when true, false then "boolean"
      else value.class.name
      end
    end
    private :xpath_value_kind

    def floor( number )
      number = number(number)
      begin
        number.floor
      rescue FloatDomainError
        number
      end
    end

    def ceiling( number )
      number = number(number)
      begin
        number.ceil
      rescue FloatDomainError
        number
      end
    end

    def round( number )
      number = number(number)
      return number if number.nan? or number.infinite?
      # If there are two integers closest to the number, the one that is
      # closest to positive infinity is returned. If the number is less than
      # zero but greater than or equal to -0.5, negative zero is returned.
      return -0.0 if number < 0 and number >= -0.5
      rounded = number.floor
      rounded += 1 if number - rounded >= 0.5
      rounded
    end

    def call(name, args:, fallback: nil)
      name = name.to_s
      if AVAILABLE_FUNCTIONS.include?(name)
        __send__(name.tr('-', '_'), *args)
      elsif fallback.nil?
        raise ArgumentError, "Unknown XPath function: #{name}"
      else
        fallback
      end
    end

    # For compatibility. Use `call` instead.
    def send(name, *args)
      call(name.to_s.tr('_', '-'), args: args, fallback: [])
    end
  end

  # Using this singleton instance may cause thread-safety issues.
  # Consider instantiating your own FunctionsClass object.
  Functions = FunctionsClass.new # :nodoc:
end
