# frozen_string_literal: true
require 'set'
require_relative 'child'
require_relative 'parseexception'
require_relative 'source'
require_relative 'xmltokens'

module REXML
  class Entity < Child
    include XMLTokens
    PUBIDCHAR = "\x20\x0D\x0Aa-zA-Z0-9\\-()+,./:=?;!*@$_%#"
    SYSTEMLITERAL = %Q{((?:"[^"]*")|(?:'[^']*'))}
    PUBIDLITERAL = %Q{("[#{PUBIDCHAR}']*"|'[#{PUBIDCHAR}]*')}
    EXTERNALID = "(?:(?:(SYSTEM)\\s+#{SYSTEMLITERAL})|(?:(PUBLIC)\\s+#{PUBIDLITERAL}\\s+#{SYSTEMLITERAL}))"
    NDATADECL = "\\s+NDATA\\s+#{NAME}"
    PEREFERENCE = "%#{NAME};"
    PEREFERENCE_RE = /#{PEREFERENCE}/um
    ENTITYVALUE = %Q{((?:"(?:[^%&"]|#{PEREFERENCE}|#{REFERENCE})*")|(?:'([^%&']|#{PEREFERENCE}|#{REFERENCE})*'))}
    PEDEF = "(?:#{ENTITYVALUE}|#{EXTERNALID})"
    ENTITYDEF = "(?:#{ENTITYVALUE}|(?:#{EXTERNALID}(#{NDATADECL})?))"
    PEDECL = "<!ENTITY\\s+(%)\\s+#{NAME}\\s+#{PEDEF}\\s*>"
    GEDECL = "<!ENTITY\\s+#{NAME}\\s+#{ENTITYDEF}\\s*>"
    ENTITYDECL = /\s*(?:#{GEDECL})|(?:#{PEDECL})/um

    attr_reader :name, :external, :ref, :ndata, :pubid, :value

    # Creates an entity from a name (+stream+) and a +value+, or from an
    # +:entitydecl+ event (+stream+) that REXML::Parsers::BaseParser produced.
    #
    # A name and a value give an internal general entity, or a parameter
    # entity when +reference+ is true:
    #
    #  e = Entity.new( 'amp', '&' )
    #
    # The constructor treats a trailing <tt>"%"</tt> in an event as the
    # parameter entity marker, removes it from the array, and ignores
    # +reference+.
    #
    # +parent+, if given, is the node to add the entity to.
    #
    # The constructor does not check its arguments, so the output of #to_s
    # may not be well-formed XML.
    def initialize stream, value=nil, parent=nil, reference=false
      super(parent)
      @ndata = @pubid = @value = @external = nil
      if stream.kind_of? Array
        @name = stream[1]
        if stream[-1] == '%'
          @reference = true
          stream.pop
        else
          @reference = false
        end
        if stream.size > 3 and (stream[2] == 'SYSTEM' or stream[2] == 'PUBLIC')
          @external = stream[2]
          if @external == 'SYSTEM'
            @ref = stream[3]
            @ndata = stream[4] if stream.size == 5
          else
            @pubid = stream[3]
            @ref = stream[4]
            @ndata = stream[5] if stream.size == 6
          end
        else
          @value = stream[2]
        end
      else
        @reference = reference
        @external = nil
        @name = stream
        @value = value
      end
    end

    # Evaluates whether the given string matches an entity definition,
    # returning true if so, and false otherwise.
    def Entity::matches? string
      (ENTITYDECL =~ string) == 0
    end

    # Evaluates to the unnormalized value of this entity; that is, replacing
    # &ent; entities.
    def unnormalized(expanding: nil)
      document&.record_entity_expansion

      return nil if @value.nil?

      expanding ||= Set.new
      raise REXML::ParseException.new("Detected an entity reference loop: #{@name}") if expanding.include?(@name)

      expanding.add(@name)
      result = Text::unnormalize(@value, parent,
                                 entity_expansion_text_limit: document&.entity_expansion_text_limit,
                                 expanding: expanding)
      expanding.delete(@name)
      result
    end

    # Returns the value of this entity unprocessed -- raw.  This is the
    # normalized value; that is, with all %ent; and &ent; entities intact
    def normalized
      @value
    end

    # Write out a fully formed, correct entity definition (assuming the Entity
    # object itself is valid.)
    #
    # out::
    #   An object implementing <TT>&lt;&lt;</TT> to which the entity will be
    #   output
    # indent::
    #   *DEPRECATED* and ignored
    def write out, indent=-1
      out << '<!ENTITY '
      out << '% ' if @reference
      out << @name
      out << ' '
      if @external
        out << @external << ' '
        if @pubid
          q = @pubid.include?('"')?"'":'"'
          out << q << @pubid << q << ' '
        end
        q = @ref.include?('"')?"'":'"'
        out << q << @ref << q
        out << ' NDATA ' << @ndata if @ndata
      else
        q = @value.include?('"')?"'":'"'
        out << q << @value << q
      end
      out << '>'
    end

    # Returns this entity as a string.  See write().
    def to_s
      rv = +''
      write rv
      rv
    end
  end

  # This is a set of entity constants -- the ones defined in the XML
  # specification.  These are +gt+, +lt+, +amp+, +quot+ and +apos+.
  # CAUTION: these entities does not have parent and document
  module EntityConst
    # +>+
    GT = Entity.new( 'gt', '>' ).freeze
    # +<+
    LT = Entity.new( 'lt', '<' ).freeze
    # +&+
    AMP = Entity.new( 'amp', '&' ).freeze
    # +"+
    QUOT = Entity.new( 'quot', '"' ).freeze
    # +'+
    APOS = Entity.new( 'apos', "'" ).freeze
  end
end
