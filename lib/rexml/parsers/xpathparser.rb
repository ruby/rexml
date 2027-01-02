# frozen_string_literal: false

require_relative '../namespace'
require_relative '../xmltokens'

module REXML
  module Parsers
    # You don't want to use this class.  Really.  Use XPath, which is a wrapper
    # for this class.  Believe me.  You don't want to poke around in here.
    # There is strange, dark magic at work in this code.  Beware.  Go back!  Go
    # back while you still can!
    class XPathParser # :nodoc:
      include XMLTokens

      # Use String#start_with? instead of Regexp#=~ to match the head of the
      # rest of an expression. Regexp#=~ may scan the whole string for a
      # required character such as "+" even when the pattern starts with \A.

      LITERAL    = /\A'([^']*)'|\A"([^"]*)"/u

      def namespaces=( namespaces )
        @namespaces = namespaces
      end

      def parse path
        parsed = []
        rest = OrExpr(path, parsed)
        if rest
          unless rest.strip.empty?
            raise ParseException.new("Garbage component exists at the end: " +
                                     "<#{rest}>: <#{path}>")
          end
        end
        parsed
      end

      def predicate path
        parsed = []
        Predicate( "[#{path}]", parsed )
        parsed
      end

      def abbreviate(path_or_parsed)
        if path_or_parsed.kind_of?(String)
          parsed = parse(path_or_parsed)
        else
          parsed = path_or_parsed
        end
        components = []
        component = nil
        while parsed.size > 0
          op = parsed.shift
          case op
          when :node
            component << "node()"
          when :attribute
            component = "@"
            components << component
          when :child
            component = ""
            components << component
          when :descendant_or_self
            next_op = parsed[0]
            if next_op == :node
              parsed.shift
              component = ""
              components << component
            else
              component = "descendant-or-self::"
              components << component
            end
          when :self
            next_op = parsed[0]
            if next_op == :node
              parsed.shift
              components << "."
            else
              component = "self::"
              components << component
            end
          when :parent
            next_op = parsed[0]
            if next_op == :node
              parsed.shift
              components << ".."
            else
              component = "parent::"
              components << component
            end
          when :any
            component << "*"
          when :text
            component << "text()"
          when :following, :following_sibling,
                :ancestor, :ancestor_or_self, :descendant,
                :namespace, :preceding, :preceding_sibling
            component = op.to_s.tr("_", "-") << "::"
            components << component
          when :qname
            prefix = parsed.shift
            name = parsed.shift
            component << prefix+":" if prefix.size > 0
            component << name
          when :predicate
            component << '['
            component << predicate_to_path(parsed.shift) {|x| abbreviate(x)}
            component << ']'
          when :document
            components << ""
          when :function, :literal, :group, :neg, :and, :or, :mult, :plus, :minus, :neq, :eq, :lt, :gt, :lteq, :gteq, :div, :mod, :union
            component = ''
            components << component
            parsed.unshift(op)
            component << predicate_to_path(parsed) {|x| abbreviate(x)}
          else
            unless component
              component = ''
              components << component
            end
            component << "UNKNOWN("
            component << op.inspect
            component << ")"
          end
        end
        case components
        when [""]
          "/"
        when ["", ""]
          "//"
        else
          components.join("/")
        end
      end

      def expand(path_or_parsed)
        if path_or_parsed.kind_of?(String)
          parsed = parse(path_or_parsed)
        else
          parsed = path_or_parsed
        end
        path = ""
        document = false
        while parsed.size > 0
          op = parsed.shift
          case op
          when :node
            path << "node()"
          when :attribute, :child, :following, :following_sibling,
                :ancestor, :ancestor_or_self, :descendant, :descendant_or_self,
                :namespace, :preceding, :preceding_sibling, :self, :parent
            path << "/" unless path.size == 0
            path << op.to_s.tr("_", "-")
            path << "::"
          when :any
            path << "*"
          when :qname
            prefix = parsed.shift
            name = parsed.shift
            path << prefix+":" if prefix.size > 0
            path << name
          when :predicate
            path << '['
            path << predicate_to_path( parsed.shift ) { |x| expand(x) }
            path << ']'
          when :document
            document = true
          else
            path << "UNKNOWN("
            path << op.inspect
            path << ")"
          end
        end
        path = "/"+path if document
        path
      end

      def predicate_to_path(parsed, &block)
        path = ""
        case parsed[0]
        when :and, :or, :mult, :plus, :minus, :neq, :eq, :lt, :gt, :lteq, :gteq, :div, :mod, :union
          op = parsed.shift
          case op
          when :eq
            op = "="
          when :lt
            op = "<"
          when :gt
            op = ">"
          when :lteq
            op = "<="
          when :gteq
            op = ">="
          when :neq
            op = "!="
          when :union
            op = "|"
          when :plus
            op = "+"
          when :minus
            op = "-"
          when :mult
            op = "*"
          end
          left = predicate_to_path( parsed.shift, &block )
          right = predicate_to_path( parsed.shift, &block )
          path << left
          path << " "
          path << op.to_s
          path << " "
          path << right
        when :neg
          parsed.shift
          path << "-"
          path << predicate_to_path( parsed, &block )
        when :function
          parsed.shift
          name = parsed.shift
          path << name
          path << "("
          parsed.shift.each_with_index do |argument, i|
            path << ", " if i > 0
            path << predicate_to_path(argument, &block)
          end
          path << ")"
        when :literal
          parsed.shift
          path << quote_literal(parsed.shift)
        when :group
          parsed.shift
          path << "("
          path << yield(parsed.shift)
          path << ")"
        else
          path << yield( parsed )
        end
        path.squeeze(" ")
      end
      # For backward compatibility
      alias_method :preciate_to_string, :predicate_to_path

      private
      def quote_literal( literal )
        case literal
        when String
          # XPath 1.0 does not support escape characters.
          # Assumes literal does not contain both single and double quotes.
          if literal.include?("'")
            "\"#{literal}\""
          else
            "'#{literal}'"
          end
        else
          literal.inspect
        end
      end

      #LocationPath
      #  | RelativeLocationPath
      #  | '/' RelativeLocationPath?
      #  | '//' RelativeLocationPath
      def LocationPath path, parsed
        path = path.lstrip
        if path[0] == ?/
          parsed << :document
          if path[1] == ?/
            parsed << :descendant_or_self
            parsed << :node
            path = path[2..-1]
          else
            path = path[1..-1]
          end
        end
        RelativeLocationPath( path, parsed )
      end

      #RelativeLocationPath
      #  |                                                    Step
      #    | (AXIS_NAME '::' | '@' | '')                     AxisSpecifier
      #      NodeTest
      #        Predicate
      #    | '.' | '..'                                      AbbreviatedStep
      #  |  RelativeLocationPath '/' Step
      #  | RelativeLocationPath '//' Step
      AXIS = /\A(ancestor|ancestor-or-self|attribute|child|descendant|descendant-or-self|following|following-sibling|namespace|parent|preceding|preceding-sibling|self)::/
      def RelativeLocationPath path, parsed
        loop do
          original_path = path
          path = path.lstrip

          return original_path if path.empty?

          # (axis or @ or <child::>) nodetest predicate  >
          # OR                                          >  / Step
          # (. or ..)                                    >
          if path[0] == ?.
            if path[1] == ?.
              parsed << :parent
              parsed << :node
              path = path[2..-1]
            else
              parsed << :self
              parsed << :node
              path = path[1..-1]
            end
          else
            path_before_axis_specifier = path
            parsed_not_abberviated = []
            if path[0] == ?@
              parsed_not_abberviated << :attribute
              path = path[1..-1]
              # Goto Nodetest
            elsif path.start_with?(AXIS)
              parsed_not_abberviated << $1.tr('-','_').intern
              path = $'
              # Goto Nodetest
            else
              parsed_not_abberviated << :child
            end

            path_before_node_test = path
            path = NodeTest(path, parsed_not_abberviated)
            if path == path_before_node_test
              return path_before_axis_specifier
            end
            path = Predicate(path, parsed_not_abberviated)

            parsed.concat(parsed_not_abberviated)
          end

          original_path = path
          path = path.lstrip
          return original_path if path.empty?

          return original_path if path[0] != ?/

          if path[1] == ?/
            parsed << :descendant_or_self
            parsed << :node
            path = path[2..-1]
          else
            path = path[1..-1]
          end
        end
      end

      # Returns a 1-1 map of the nodeset
      # The contents of the resulting array are either:
      #   true/false, if a positive match
      #   String, if a name match
      #NodeTest
      #  | ('*' | NCNAME ':' '*' | QNAME)                NameTest
      #  | '*' ':' NCNAME                                NameTest since XPath 2.0
      #  | NODE_TYPE '(' ')'                             NodeType
      #  | PI '(' LITERAL ')'                            PI
      #    | '[' expr ']'                                Predicate
      PREFIX_WILDCARD = /\A\*:(#{NCNAME_STR})/u
      LOCAL_NAME_WILDCARD = /\A(#{NCNAME_STR}):\*/u
      QNAME     = Namespace::NAMESPLIT
      NODE_TYPE  = /\A(comment|text|node)\(\s*\)/m
      PI        = /\Aprocessing-instruction\(/
      def NodeTest path, parsed
        original_path = path
        path = path.lstrip
        case
        when path.start_with?(PREFIX_WILDCARD)
          prefix = nil
          name = $1
          path = $'
          parsed << :qname
          parsed << prefix
          parsed << name
        when path.start_with?("*")
          path = path[1..-1]
          parsed << :any
        when path.start_with?(NODE_TYPE)
          type = $1
          path = $'
          parsed << type.tr('-', '_').intern
        when path.start_with?(PI)
          path = $'.lstrip
          if path.start_with?(')')
            literal = nil
          elsif path.start_with?(LITERAL)
            literal = $1 || $2
            path = $'.lstrip
          elsif !path.empty?
            raise ParseException.new("Invalid literal in processing instruction: <#{path}>")
          end
          unless path.start_with?(')')
            raise ParseException.new("Missing ')' after processing instruction")
          end
          path = path[1..-1]
          parsed << :processing_instruction
          parsed << literal
        when path.start_with?(LOCAL_NAME_WILDCARD)
          prefix = $1
          path = $'
          parsed << :namespace
          parsed << prefix
        when path.start_with?(QNAME)
          prefix = $1
          name = $2
          path = $'
          prefix = "" unless prefix
          parsed << :qname
          parsed << prefix
          parsed << name
        else
          path = original_path
        end
        path
      end

      # Filters the supplied nodeset on the predicate(s)
      def Predicate path, parsed
        original_path = path
        path = path.lstrip
        return original_path unless path[0] == ?[
        predicates = []
        while path[0] == ?[
          path, expr = get_group(path)
          predicates << expr[1..-2] if expr
          stripped_path = path.lstrip
          path = stripped_path if stripped_path.start_with?("[")
        end
        predicates.each{ |pred|
          preds = []
          parsed << :predicate
          parsed << preds
          OrExpr(pred, preds)
        }
        path
      end

      # The following return arrays of true/false, a 1-1 mapping of the
      # supplied nodeset, except for axe(), which returns a filtered
      # nodeset

      #| OrExpr S 'or' S AndExpr
      #| AndExpr
      def OrExpr path, parsed
        n = []
        rest = AndExpr( path, n )
        if rest != path
          while rest.start_with?(/\s+(or)\s+/)
            n = [ :or, n, [] ]
            rest = AndExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| AndExpr S 'and' S EqualityExpr
      #| EqualityExpr
      def AndExpr path, parsed
        n = []
        rest = EqualityExpr( path, n )
        if rest != path
          while rest.start_with?(/\s+(and)\s+/)
            n = [ :and, n, [] ]
            rest = EqualityExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| EqualityExpr ('=' | '!=')  RelationalExpr
      #| RelationalExpr
      def EqualityExpr path, parsed
        n = []
        rest = RelationalExpr( path, n )
        if rest != path
          while rest.start_with?(/\s*(!?=)\s*/)
            if $1[0] == ?!
              n = [ :neq, n, [] ]
            else
              n = [ :eq, n, [] ]
            end
            rest = RelationalExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| RelationalExpr ('<' | '>' | '<=' | '>=') AdditiveExpr
      #| AdditiveExpr
      def RelationalExpr path, parsed
        n = []
        rest = AdditiveExpr( path, n )
        if rest != path
          while rest.start_with?(/\s*([<>]=?)\s*/)
            if $1[0] == ?<
              sym = "lt"
            else
              sym = "gt"
            end
            sym << "eq" if $1[-1] == ?=
            n = [ sym.intern, n, [] ]
            rest = AdditiveExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| AdditiveExpr ('+' | '-') MultiplicativeExpr
      #| MultiplicativeExpr
      def AdditiveExpr path, parsed
        n = []
        rest = MultiplicativeExpr( path, n )
        if rest != path
          while rest.start_with?(/\s*(\+|-)\s*/)
            if $1[0] == ?+
              n = [ :plus, n, [] ]
            else
              n = [ :minus, n, [] ]
            end
            rest = MultiplicativeExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| MultiplicativeExpr ('*' | S ('div' | 'mod') S) UnaryExpr
      #| UnaryExpr
      def MultiplicativeExpr path, parsed
        n = []
        rest = UnaryExpr( path, n )
        if rest != path
          while rest.start_with?(/\s*(\*|\s(?:div|mod)\s)\s*/)
            if $1[0] == ?*
              n = [ :mult, n, [] ]
            elsif $1.include?( "div" )
              n = [ :div, n, [] ]
            else
              n = [ :mod, n, [] ]
            end
            rest = UnaryExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace(n)
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| '-' UnaryExpr
      #| UnionExpr
      def UnaryExpr path, parsed
        original_path = path
        path = path.lstrip
        match_data = /\A((?:-\s*)*)/.match(path)
        negative = match_data[1].count("-").odd?
        path = match_data.post_match

        n = []
        rest = UnionExpr( path, n )
        return original_path if rest == path
        parsed << :neg if negative
        parsed.concat( n )
        rest
      end

      #| UnionExpr '|' PathExpr
      #| PathExpr
      def UnionExpr path, parsed
        n = []
        rest = PathExpr( path, n )
        if rest != path
          while rest.start_with?(/\s*(\|)\s*/)
            n = [ :union, n, [] ]
            rest = PathExpr( $', n[-1] )
          end
        end
        if parsed.size == 0 and n.size != 0
          parsed.replace( n )
        elsif n.size > 0
          parsed << n
        end
        rest
      end

      #| LocationPath
      #| FilterExpr ('/' | '//') RelativeLocationPath
      def PathExpr path, parsed
        original_path = path
        path = path.lstrip
        n = []
        rest = FilterExpr( path, n )
        if rest == path
          rest = LocationPath(rest, n)
          return original_path if rest == path
        else
          if rest.start_with?(/\s*\//)
            rest = rest.lstrip
            if rest.start_with?('//')
              n << :descendant_or_self
              n << :node
              rest = rest[2..-1]
            else # starts with '/'
              rest = rest[1..-1]
            end
            rest = RelativeLocationPath(rest, n)
          end
        end
        parsed.concat(n)
        rest
      end

      #| FilterExpr Predicate
      #| PrimaryExpr
      def FilterExpr path, parsed
        n = []
        path_before_primary_expr = path
        path = PrimaryExpr(path, n)
        return path_before_primary_expr if path == path_before_primary_expr
        path = Predicate(path, n)
        parsed.concat(n)
        path
      end

      #| VARIABLE_REFERENCE
      #| '(' expr ')'
      #| LITERAL
      #| NUMBER
      #| FunctionCall
      VARIABLE_REFERENCE  = /\A\$(#{NAME_STR})/u
      NUMBER              = /\A(\d*\.?\d+)/
      NT        = /\A(?:comment|text|processing-instruction|node)\z/
      def PrimaryExpr path, parsed
        case
        when path.start_with?(VARIABLE_REFERENCE)
          varname = $1
          path = $'
          parsed << :variable
          parsed << varname
          #arry << @variables[ varname ]
        # A name may contain "-", but "5-floor(3)" is a subtraction.
        when path.start_with?(/(#{NAME_STR}|\d[.\d]*(?:#{NCNAME_STR})?)\s*\(/uo)
          fname = $1
          tmp = $'
          return path if fname =~ NT
          path = tmp
          parsed << :function
          parsed << fname
          path = FunctionCall(path, parsed)
        when path.start_with?(NUMBER)
          varname = $1.nil? ? $2 : $1
          path = $'
          parsed << :literal
          parsed << (varname.include?('.') ? varname.to_f : varname.to_i)
        when path.start_with?(LITERAL)
          varname = $1.nil? ? $2 : $1
          path = $'
          parsed << :literal
          parsed << varname
        when path.start_with?("(")
          path, contents = get_group(path)
          contents = contents[1..-2]
          n = []
          OrExpr( contents, n )
          parsed.push(:group, n)
        end
        path
      end

      #| FUNCTION_NAME '(' ( expr ( ',' expr )* )? ')'
      def FunctionCall rest, parsed
        path, arguments = parse_args(rest)
        argset = []
        for argument in arguments
          args = []
          OrExpr( argument, args )
          argset << args
        end
        parsed << argset
        path
      end

      # get_group( '[foo]bar' ) -> ['bar', '[foo]']
      def get_group string
        ind = 0
        depth = 0
        st = string[0,1]
        en = (st == "(" ? ")" : "]")
        quote = nil
        begin
          if quote
            # ignore () [] inside quotes
            quote = nil if string[ind] == quote
          else
            case string[ind]
            when st
              depth += 1
            when en
              depth -= 1
            when '"', "'"
              quote = string[ind]
            end
          end
          ind += 1
        end while depth > 0 and ind < string.length
        unless depth==0
          raise ParseException.new("Unbalanced #{st}#{en} in XPath: <#{string}>")
        end
        [string[ind..-1], string[0..ind-1]]
      end

      def parse_args( string )
        arguments = []
        ind = 0
        inquot = false
        inapos = false
        depth = 1
        begin
          case string[ind]
          when ?"
            inquot = !inquot unless inapos
          when ?'
            inapos = !inapos unless inquot
          else
            unless inquot or inapos
              case string[ind]
              when ?(
                depth += 1
                if depth == 1
                  string = string[1..-1]
                  ind -= 1
                end
              when ?)
                depth -= 1
                if depth == 0
                  s = string[0,ind].strip
                  arguments << s unless s == ""
                  string = string[ind+1..-1]
                end
              when ?,
                if depth == 1
                  s = string[0,ind].strip
                  arguments << s unless s == ""
                  string = string[ind+1..-1]
                  ind = -1
                end
              end
            end
          end
          ind += 1
        end while depth > 0 and ind < string.length
        unless depth==0
          raise ParseException.new("Unbalanced () in XPath function call: <#{string}>")
        end
        [string,arguments]
      end
    end
  end
end
