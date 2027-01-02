# frozen_string_literal: false

require "pp"
require "set"

require_relative 'namespace'
require_relative 'xmltokens'
require_relative 'attribute'
require_relative 'parsers/xpathparser'

module REXML
  module DClonable
    refine Object do
      # provides a unified +clone+ operation, for REXML::XPathParser
      # to use across multiple Object types
      def dclone
        clone
      end
    end
    refine Symbol do
      # provides a unified +clone+ operation, for REXML::XPathParser
      # to use across multiple Object types
      def dclone ; self ; end
    end
    refine Integer do
      # provides a unified +clone+ operation, for REXML::XPathParser
      # to use across multiple Object types
      def dclone ; self ; end
    end
    refine Float do
      # provides a unified +clone+ operation, for REXML::XPathParser
      # to use across multiple Object types
      def dclone ; self ; end
    end
    refine Array do
      # provides a unified +clone+ operation, for REXML::XPathParser
      # to use across multiple Object+ types
      def dclone
        klone = self.clone
        klone.clear
        self.each{|v| klone << v.dclone}
        klone
      end
    end
  end
end

using REXML::DClonable

module REXML
  # You don't want to use this class.  Really.  Use XPath, which is a wrapper
  # for this class.  Believe me.  You don't want to poke around in here.
  # There is strange, dark magic at work in this code.  Beware.  Go back!  Go
  # back while you still can!
  class XPathParser
    include XMLTokens
    LITERAL    = /^'([^']*)'|^"([^"]*)"/u

    DEBUG = (ENV["REXML_XPATH_PARSER_DEBUG"] == "true")

    def initialize(strict: false)
      @debug = DEBUG
      @parser = REXML::Parsers::XPathParser.new
      @namespaces = nil
      @variables = {}
      @functions = FunctionsClass.new
      @attlist_mappings = nil
      @document = nil
      @element_namespaces_cache = {}
      @nest = 0
      @strict = strict
    end

    def namespaces=( namespaces={} )
      @namespaces = namespaces
    end

    def variables=(vars)
      @variables = vars.transform_values { |v| coerce_variable(v) }
    end

    def parse path, node
      path_stack = parse_path(path)
      if node.is_a?(Array)
        Kernel.warn("REXML::XPath.each, REXML::XPath.first, REXML::XPath.match dropped support for nodeset...", uplevel: 1)
        return [] if node.empty?
        node = node.first
      end

      match(path_stack, node)
    end

    def get_first path, node
      path_stack = parse_path(path)
      @document = node.document
      first( path_stack, node )
    end

    def predicate path, node
      path_stack = parse_path(path)
      match( path_stack, node )
    end

    def []=( variable_name, value )
      @variables[variable_name] = coerce_variable(value)
    end


    # Performs a depth-first (document order) XPath search, and returns the
    # first match.  This is the fastest, lightest way to return a single result.
    #
    # FIXME: This method is incomplete!
    def first( path_stack, node )
      return nil if path.size == 0

      case path[0]
      when :document
        # do nothing
        first( path[1..-1], node )
      when :child
        for c in node.children
          r = first( path[1..-1], c )
          return r if r
        end
      when :qname
        name = path[2]
        if node.name == name
          return node if path.size == 3
          first( path[3..-1], node )
        else
          nil
        end
      when :descendant_or_self
        r = first( path[1..-1], node )
        return r if r
        for c in node.children
          r = first( path, c )
          return r if r
        end
      when :node
        first( path[1..-1], node )
      when :any
        first( path[1..-1], node )
      else
        nil
      end
    end


    def match(path_stack, node)
      @document = node.document
      nodeset = [node]
      result = expr(path_stack, nodeset)
      case result
      when Array # nodeset
        XPathParser.sort(result)
      else
        [result]
      end
    end

    private
    def strict?
      @strict
    end

    def parse_path(path)
      path_stack = @parser.parse(path)
      validate_function_names(path_stack, path)
      path_stack
    end

    # Rejects an unknown function before evaluation, so that the error does
    # not depend on whether the document reaches the call.  Iterative, as
    # long "|", "or" and "and" chains are nested one level per operand.
    def validate_function_names(path_stack, path)
      stacks = [path_stack]
      while (stack = stacks.pop)
        stack.each_with_index do |item, i|
          case item
          when Array
            stacks << item
          when :function
            validate_function_name(stack[i + 1], path)
          end
        end
      end
    end

    def validate_function_name(name, path=nil)
      return if FunctionsClass::AVAILABLE_FUNCTIONS.include?(function_name(name))

      message = "Unknown XPath function: <#{name}>"
      message << ": <#{path}>" if path
      raise ParseException.new(message)
    end

    def function_name(name)
      # Accept "local_name" for "local-name" for compatibility.
      name = name.to_s
      strict? ? name : name.tr('_', '-')
    end

    # Returns a String namespace for a prefix used in xpath
    # The rules are:
    #
    #  1. Use the supplied namespace mapping first.
    #  2. If no mapping was supplied, use the context node to look up the namespace as a fallback.
    def get_xpath_namespace(node, prefix)
      if @namespaces
        Namespace.resolve_prefix(prefix, @namespaces) || ''
      elsif node.node_type == :element
        element_namespace_lookup(node, prefix)
      else
        ''
      end
    end

    # Returns attribute's namespace URI while caching the
    # intermediate result to speed up retrieval of namespaces
    def attribute_namespace(attribute)
      attribute.prefix == '' ? '' : element_namespace_lookup(attribute.element, attribute.prefix)
    end

    # Return element's namespace URI while caching the
    # intermediate result to speed up retrieval of namespaces
    def element_namespace(element)
      element_namespace_lookup(element, element.prefix)
    end

    # Returns namespace of the prefix in the context of the element,
    # while caching the intermediate result to speed up retrieval of namespaces
    def element_namespace_lookup(element, prefix, default_empty: true)
      @attlist_mappings ||= @document&.doctype&._attlist_mappings || {}
      element._namespace_lookup_internal(prefix, @element_namespaces_cache, @attlist_mappings, default_empty: default_empty)
    end

    # Returns the root of the tree that contains the node, which may be an
    # attribute or a leaf such as a text.
    def root_node(node)
      if node.node_type == :attribute
        return node if node.element.nil?
        node = node.element
      end
      while (parent = node.parent)
        node = parent
      end
      node
    end

    # Expr takes a stack of path elements and a set of nodes (either a Parent
    # or an Array and returns an Array of matching nodes
    def expr( path_stack, nodeset, context=nil )
      enter(:expr, path_stack, nodeset) if @debug
      return nodeset if path_stack.length == 0 || nodeset.length == 0
      while path_stack.length > 0
        trace(:while, path_stack, nodeset) if @debug
        if nodeset.length == 0
          path_stack.clear
          return []
        end
        op = path_stack.shift
        case op
        when :document
          nodeset = [root_node(nodeset.first)]
        when :self
          nodeset = step(path_stack) do
            [:iterate_nodesets, nodeset.map {|node| [node] }]
          end
        when :child
          nodeset = step(path_stack) do
            [:iterate_nodesets, child(nodeset)]
          end
        when :literal
          trace(:literal, path_stack, nodeset) if @debug
          return path_stack.shift
        when :attribute
          nodeset = step(path_stack, any_type: :attribute) do
            nodesets = nodeset.map do |node|
              next unless node.node_type == :element
              attributes = node.attributes
              next if attributes.empty?
              if strict?
                # XPath 1.0 has no attribute nodes for namespace declarations:
                # https://www.w3.org/TR/1999/REC-xpath-19991116/#attribute-nodes
                attributes.each_attribute.reject(&:namespace_declaration?)
              else
                attributes.each_attribute.to_a
              end
            end.compact
            [:iterate_nodesets, nodesets]
          end
        when :namespace
          warn 'Namespace axis is not supported in REXML::XPathParser', uplevel: 1
          # TODO: We need to create NamespaceNode class to support this feature
          nodeset = step(path_stack) { [:iterate_nodesets, []] }
        when :parent
          nodeset = step(path_stack) do
            parents = Set.new.compare_by_identity
            nodeset.each do |node|
              parent = parent_node(node)
              parents << parent if parent
            end
            [:iterate_nodesets, parents.map {|parent| [parent] }]
          end
        when :ancestor, :ancestor_or_self,
            :descendant, :descendant_or_self,
            :preceding, :preceding_sibling,
            :following, :following_sibling
          nodeset = step(path_stack) do
            [op, nodeset]
          end
        when :variable
          var_name = path_stack.shift
          value = @variables.key?(var_name) ? @variables[var_name] : ""
          return value if path_stack.empty?

          nodeset = apply_remaining_predicates(path_stack, value)
        when :eq, :neq, :lt, :lteq, :gt, :gteq
          left = expr( path_stack.shift, nodeset.dup, context )
          right = expr( path_stack.shift, nodeset.dup, context )
          res = equality_relational_compare( left, op, right )
          trace(op, left, right, res) if @debug
          return res

        when :or
          left = expr(path_stack.shift, nodeset.dup, context)
          return true if @functions.boolean(left)
          right = expr(path_stack.shift, nodeset.dup, context)
          return @functions.boolean(right)

        when :and
          left = expr(path_stack.shift, nodeset.dup, context)
          return false unless @functions.boolean(left)
          right = expr(path_stack.shift, nodeset.dup, context)
          return @functions.boolean(right)

        when :div, :mod, :mult, :plus, :minus
          left = expr(path_stack.shift, nodeset, context)
          right = expr(path_stack.shift, nodeset, context)
          left = @functions.number(left)
          right = @functions.number(right)
          case op
          when :div
            return left / right
          when :mod
            return Float::NAN if right.zero?
            return left.remainder(right)
          when :mult
            return left * right
          when :plus
            return left + right
          when :minus
            return left - right
          else
            raise "[BUG] Unexpected operator: <#{op.inspect}>"
          end
        when :union
          left = expr( path_stack.shift, nodeset, context )
          right = expr( path_stack.shift, nodeset, context )
          return (left | right)
        when :neg
          res = expr( path_stack, nodeset, context )
          return -@functions.number(res)
        when :not
        when :function
          func_name = path_stack.shift
          # A stack given straight to #match has not been through #parse_path.
          validate_function_name(func_name)
          arguments = path_stack.shift

          if nodeset.size != 1
            message = "[BUG] Node set size must be 1 for function call: "
            message += "<#{func_name}>: <#{nodeset.inspect}>: "
            message += "<#{arguments.inspect}>"
            raise message
          end

          node = nodeset.first
          if context
            target_context = context
          else
            target_context = {:size => nodeset.size}
            target_context[:node]  = node
            target_context[:position] = 1
          end
          args = arguments.dclone.collect do |arg|
            expr(arg, nodeset, target_context)
          end
          @functions.context = target_context

          result = @functions.call(function_name(func_name), args: args)

          return result if path_stack.empty?

          nodeset = apply_remaining_predicates(path_stack, result)
        when :group
          sub_expression = path_stack.shift
          result = expr(sub_expression, nodeset, context)
          return result if path_stack.empty?

          nodeset = apply_remaining_predicates(path_stack, result)
        else
          raise "[BUG] Unexpected path: <#{op.inspect}>: <#{path_stack.inspect}>"
        end
      end # while
      return nodeset
    ensure
      leave(:expr, path_stack, nodeset) if @debug
    end

    def apply_remaining_predicates(path_stack, value)
      value = [] unless value.is_a?(Array)
      path_stack.unshift(:node)
      step(path_stack) do
        [:iterate_nodesets, [XPathParser.sort(value)]]
      end
    end

    # Validates and coerces a variable value to a type that can be used in XPath expressions.
    def coerce_variable(value)
      case value
      when REXML::Node
        [value]
      when Array
        unless value.all?(REXML::Node)
          raise TypeError, 'Array variable must contain only REXML::Node objects'
        end
        value.uniq
      when Numeric, String, true, false
        value
      when nil
        # Convert to an empty string for backward compatibility
        ""
      else
        raise TypeError, "Unsupported variable type: #{value.class}"
      end
    end

    # Determines if a predicate expression is dependent on the position of nodes.
    # Returns false if the expression is guaranteed to be position-independent.
    # Returns true if the expression might be position-dependent.
    def position_dependent?(predicate_expr)
      # expressions that contain position-dependent functions are position-dependent.
      return true if calls_position_dependent_function?(predicate_expr)

      # Even if expression is followed by path steps, the analysis of
      # position dependency is the same as the expression itself.
      case predicate_expr[0]
      when :union, :or, :and, :eq, :neq, :lt, :lteq, :gt, :gteq, :not
        # Expressions that don't evaluate to a number are position independent
        # if it doesn't contain position-dependent functions.
        false
      when :div, :mod, :mult, :plus, :minus, :neg
        # expressions that return number. eg. `[@attr + 1]`
        true
      when :literal
        # Numeric literal is position dependent. String and boolean literal is useless
        # and not worth optimizing
        true
      when :variable
        # A variable could resolve to a number at runtime.
        # It's possible to optimize this by checking the actual value of the variable.
        true
      when :function
        # functions that return number is position dependent. eg. `[position() = string-length(@attr)]`
        %w[number ceiling round floor string-length sum count].include?(predicate_expr[1].to_s)
      when :group
        position_dependent?(predicate_expr[1])
      when :descendant, :descendant_or_self, :ancestor, :ancestor_or_self,
           :following, :following_sibling, :preceding, :preceding_sibling,
           :document, :child, :self, :parent, :attribute, :namespace
        # paths are position independent. `foo[path[1]]` doesn't depend on the position of `foo`
        false
      else
        # Every other unhandled expressions are treated position dependent for safety
        true
      end
    end

    # Recursively checks if the expression contains position-dependent functions such as position() or last()
    def calls_position_dependent_function?(expr)
      return false unless Array === expr
      return true if function_call?(expr, 'position') || function_call?(expr, 'last')
      expr.any? {|part| calls_position_dependent_function?(part) }
    end

    # Detects simple position-based predicates that can be optimized in axis scanning, such as [1], [position()=1], [position() < 2], [last()-3], etc.
    # Returns operators and values such as [:index_eq, 0], [:index_lt, 1], [:index_gt, 2], [:reverse_index_eq, 0], [:reverse_index_lt, 1], [:reverse_index_gt, 2]
    # Returns nil if the predicate is not a simple position-based predicate
    def position_operation(predicate_expr)
      return [:index_eq, predicate_expr[1] - 1] if predicate_expr[0] == :literal && predicate_expr[1].is_a?(Integer)

      reverse_index = last_minus_integer(predicate_expr)
      return [:reverse_index_eq, reverse_index] if reverse_index

      op, left, right = predicate_expr
      return unless op == :eq || op == :lt || op == :lteq || op == :gt || op == :gteq
      return unless function_call?(left, 'position', []) || function_call?(right, 'position', [])

      if function_call?(right, 'position', [])
        op = { eq: :eq, lt: :gt, lteq: :gteq, gt: :lt, gteq: :lteq }[op]
        left, right = right, left
      end

      index = right[1] - 1 if right[0] == :literal && right[1].is_a?(Integer)
      reverse_index = last_minus_integer(right)

      if index
        case op
        when :eq
          [:index_eq, index]
        when :lt
          [:index_lt, index]
        when :lteq
          [:index_lt, index + 1]
        when :gt
          [:index_gt, index]
        when :gteq
          [:index_gt, index - 1]
        end
      elsif reverse_index
        case op
        when :eq
          [:reverse_index_eq, reverse_index]
        when :lt
          [:reverse_index_gt, reverse_index]
        when :lteq
          [:reverse_index_gt, reverse_index - 1]
        when :gt
          [:reverse_index_lt, reverse_index]
        when :gteq
          [:reverse_index_lt, reverse_index + 1]
        end
      end
    end

    # If the expression is `last()-INTEGER` or `last()` (equivalent to `last()-0`), returns the integer part.
    # Otherwise, returns nil.
    def last_minus_integer(expr)
      if function_call?(expr, 'last', [])
        0
      elsif expr[0] == :minus && function_call?(expr[1], 'last', []) && expr[2][0] == :literal && expr[2][1].is_a?(Integer)
        expr[2][1]
      end
    end

    # Whether expr calls the function name (a Symbol name in a stack given
    # straight to #match counts too).  With arguments, expr must be exactly
    # that call, with nothing after it such as `last()[1]`.
    def function_call?(expr, name, arguments=nil)
      Array === expr && expr[0] == :function && function_name(expr[1]) == name &&
        (arguments.nil? || (expr.size == 3 && expr[2] == arguments))
    end

    # Pseudo scanner for axis scanning step that nodesets are already collected
    def iterate_nodesets(nodesets, tester, selector)
      non_optimized_nodesets_select(nodesets, tester, selector)
    end

    # Scanner for ancestor-or-self axis
    def ancestor_or_self(nodeset, tester, selector)
      ancestor(nodeset, tester, selector, include_self: true)
    end

    # Scanner for preceding-sibling axis
    def preceding_sibling(nodeset, tester, selector)
      preceding_following_sibling(nodeset, tester, selector, reverse: true)
    end

    # Scanner for following-sibling axis
    def following_sibling(nodeset, tester, selector)
      preceding_following_sibling(nodeset, tester, selector, reverse: false)
    end

    def preceding_following_sibling(nodeset, tester, selector, reverse:)
      nodeset = nodeset.select {|node| node.respond_to?(:parent) && node.parent }
      nodeset.group_by(&:parent).flat_map do |parent, sibling_nodes|
        anchors = Set.new.compare_by_identity.replace(sibling_nodes)
        children = parent.children
        children = children.reverse if reverse
        followings = children.drop_while {|child| !anchors.include?(child) }.drop(1)
        events = [:push]
        followings.each do |node|
          events << node if tester.call(node)
          events << :push if anchors.include?(node)
        end
        anchors.size.times { events << :pop }
        sequence_positional_scan(events, selector)
      end
    end

    # The parent of an attribute is the element that bears it
    def parent_node(node)
      node.node_type == :attribute ? node.element : node.parent
    end

    # Scanner for ancestor axis
    def ancestor(nodeset, tester, selector, include_self: false)
      case selector
      when :uniq
        ancestors = Set.new.compare_by_identity
        nodeset.each do |node|
          ancestors << node if include_self
          parent = parent_node(node)
          while parent
            break if ancestors.include?(parent)
            ancestors << parent
            parent = parent.parent
          end
        end
        ancestors.select(&tester)
      else
        # Slow path
        nodesets = nodeset.map do |node|
          ancestors = []
          ancestors << node if include_self
          parent = parent_node(node)
          while parent
            ancestors << parent
            parent = parent.parent
          end
          ancestors
        end
        non_optimized_nodesets_select(nodesets, tester, selector)
      end
    end

    # Scanner fallback step for axis that is not optimized for position-based predicates.
    def non_optimized_nodesets_select(nodesets, tester, selector)
      nodesets = nodesets.map do |nodeset|
        nodeset.select(&tester)
      end.reject(&:empty?)
      case selector
      when :nodesets
        nodesets
      when :uniq
        seen = Set.new.compare_by_identity
        nodesets.flatten.each {|node| seen << node }
        seen.to_a
      else
        operator, value = selector
        nodes =
          case operator
          when :index_eq
            nodesets.map {|nodeset| nodeset[value] if value >= 0 }.compact
          when :index_lt
            nodesets.flat_map {|nodeset| nodeset[0...value] if value >= 0 }.compact
          when :index_gt
            nodesets.flat_map {|nodeset| value < 0 ? nodeset : nodeset.drop(value + 1) }
          when :reverse_index_eq
            nodesets.map {|nodeset| nodeset[-(value + 1)] if value >= 0 }.compact
          when :reverse_index_lt
            nodesets.flat_map {|nodeset| nodeset.last(value) if value > 0 }.compact
          when :reverse_index_gt
            nodesets.flat_map {|nodeset| value < 0 ? nodeset : nodeset[0...-(value + 1)] }
          end
        seen = Set.new.compare_by_identity
        nodes.each {|node| seen << node }
        seen.to_a
      end
    end

    # Split predicates into several groups based on their dependency on the position of nodes
    # If there are no position-based predicates,
    # return [position_independent_predicates, nil, [], nil]
    # If there are only one simple position-based predicate,
    # return [position_independent_predicates, position_operator, post_position_independent_predicates, nil]
    # If there are multiple position-based predicates or complex position-based predicates,
    # return [position_independent_predicates, nil, nil, complex_predicates]
    def split_positional_predicates(predicates)
      pre_independent = predicates.take_while {|predicate| !position_dependent?(predicate) }
      predicates = predicates.drop(pre_independent.size)
      return [pre_independent, nil, [], nil] if predicates.empty?

      op = position_operation(predicates.first)
      if op && predicates[1..-1].all? {|predicate| !position_dependent?(predicate) }
        [pre_independent, op, predicates[1..-1], nil]
      else
        [pre_independent, nil, nil, predicates]
      end
    end

    # Performs an axis scanning step.
    # Returns an unordered non-duplicated nodeset of matching nodes.
    # The caller provides a scanner method and its argument, which determines the axis to scan and the nodes to scan from:
    #   step(path_stack) { [scanner_method, scanner_argument] }
    # Scanner methods are called with `(scanner_argument, tester_block, selector)`
    # selector is a flag for the scanner to determine how to return the scan result.
    # It can be: `:uniq`, `:nodesets` or `[position_comparator, value]`.
    # `:uniq` means the scanner should return unique nodes. Predicates are position-independent.
    # `:nodesets` means the scanner should return nodesets. Predicates are complex position queries that can't be optimized in axis scanning.
    # `[position_comparator, value]` means the scanner should return nodes matching the position comparator and value.
    # Each scanner method can implement optimized scanning strategy for each selector.

    def step(path_stack, any_type: :element)
      scanner, scanner_argument = yield
      begin
        enter(:step, path_stack, scanner, scanner_argument) if @debug
        tester = node_test(path_stack, any_type: any_type)
        predicates = []
        while path_stack.first == :predicate
          path_stack.shift
          predicates << path_stack.shift
        end
        pre_predicates, position_operator, post_predicates, complex_predicates = split_positional_predicates(predicates)

        if pre_predicates.any?
          original_tester = tester
          tester = -> (node) do
            original_tester.call(node) &&
            pre_predicates.all? do |predicate_expr|
              evaluate_predicate(predicate_expr.dclone, [[node]]).flatten.size == 1
            end
          end
        end
        if complex_predicates
          nodesets = send(scanner, scanner_argument, tester, :nodesets)
        elsif position_operator
          nodeset = send(scanner, scanner_argument, tester, position_operator)
          nodesets = [nodeset]
        else
          nodeset = send(scanner, scanner_argument, tester, :uniq)
          nodesets = [nodeset]
        end

        (complex_predicates || post_predicates).each do |predicate_expr|
          nodesets = evaluate_predicate(predicate_expr.dclone, nodesets)
        end
        nodes = Set.new.compare_by_identity
        nodesets.each do |nodeset|
          nodeset.each do |node|
            nodes << node
          end
        end
        new_nodeset = nodes.to_a
      ensure
        leave(:step, path_stack, new_nodeset) if @debug
      end
    end

    def node_test(path_stack, any_type: :element)
      enter(:node_test, path_stack) if @debug
      operator = path_stack.shift
      case operator
      when :qname
        prefix = path_stack.shift
        name = path_stack.shift
        ->(node) do
          case node.node_type
          when :element
            if prefix.nil?
              node.name == name
            elsif prefix.empty?
              if strict?
                node.name == name and element_namespace(node) == ""
              else
                node.name == name and element_namespace(node) == get_xpath_namespace(node, prefix)
              end
            else
              node.name == name and element_namespace(node) == get_xpath_namespace(node, prefix)
            end
          when :attribute
            if prefix.nil?
              node.name == name
            elsif prefix.empty?
              node.name == name and attribute_namespace(node) == ""
            else
              node.name == name and attribute_namespace(node) == get_xpath_namespace(node.element, prefix)
            end
          else
            false
          end
        end
      when :namespace
        prefix = path_stack.shift
        ->(node) do
          case node.node_type
          when :element
            expected = @namespaces ? Namespace.resolve_prefix(prefix, @namespaces) : element_namespace_lookup(node, prefix, default_empty: false)
            element_namespace(node) == expected
          when :attribute
            expected = @namespaces ? Namespace.resolve_prefix(prefix, @namespaces) : element_namespace_lookup(node.element, prefix, default_empty: false)
            attribute_namespace(node) == expected
          else
            false
          end
        end
      when :any
        ->(node) do
          node.node_type == any_type
        end
      when :comment
        ->(node) do
          node.node_type == :comment
        end
      when :text
        ->(node) do
          node.node_type == :text
        end
      when :processing_instruction
        target = path_stack.shift
        ->(node) do
          (node.node_type == :processing_instruction) and
            (target.nil? or (node.target == target))
        end
      when :node
        ->(_node) do
          true
        end
      else
        message = "[BUG] Unexpected node test: " +
          "<#{operator.inspect}>: <#{path_stack.inspect}>"
        raise message
      end
    ensure
      leave(:node_test, path_stack) if @debug
    end

    def evaluate_predicate(expression, nodesets)
      enter(:predicate, expression, nodesets) if @debug
      new_nodesets = nodesets.collect do |nodeset|
        new_nodeset = []
        subcontext = { :size => nodeset.size }
        nodeset.each.with_index(1) do |node, position|
          subcontext[:node] = node
          subcontext[:position] = position
          result = expr(expression.dclone, [node], subcontext)
          trace(:predicate_evaluate, expression, node, subcontext, result) if @debug
          if result.kind_of? Numeric
            if result == position
              new_nodeset << node
            end
          elsif @functions.boolean(result)
            new_nodeset << node
          end
        end
        new_nodeset
      end
      new_nodesets
    ensure
      leave(:predicate, new_nodesets) if @debug
    end

    def trace(*args)
      indent = "  " * @nest
      PP.pp(args, "").each_line do |line|
        puts("#{indent}#{line}")
      end
    end

    def enter(tag, *args)
      trace(:enter, tag, *args)
      @nest += 1
    end

    def leave(tag, *args)
      @nest -= 1
      trace(:leave, tag, *args)
    end

    # Reorders an array of nodes so that they are in document order.
    #
    # Node sets are built up as unordered sets by the axis scanners, so they
    # have to be put back into order here.
    # Builds the reduced tree spanning the nodes -- each node's walk toward
    # the root, cut off where it merges into another walk -- and reads the
    # nodes back off with a depth-first traversal, which meets them in
    # document order.  Nothing above the nodes' common ancestor is visited.
    #
    # The input must not contain the same node twice; an XPath node-set
    # never does, and the result for one that does is unspecified.
    def self.sort(array_of_nodes)
      return array_of_nodes if array_of_nodes.size <= 1
      nodeset = Set.new.compare_by_identity.merge(array_of_nodes)
      elements_with_attribute = nil
      # Keyed by every node of the reduced tree; the value lists the children
      # it has in that tree, or is nil while it has none.
      reduced_children = {}.compare_by_identity

      # Each attribute is folded onto its owner element: an attribute has no
      # place of its own in the child tree, so it is ordered by its element
      # and emitted right after it.
      walks = []
      array_of_nodes.each do |node|
        if node.node_type == :attribute
          node = node.element
          elements_with_attribute ||= Set.new.compare_by_identity
          elements_with_attribute << node
        end
        next if reduced_children.key?(node)
        reduced_children[node] = nil
        walks << node
      end

      # Walk up from all nodes in lockstep, linking each visited node under
      # its parent.  A walk ends by merging into a visited node or at a
      # parentless root.  Walks only ever vanish by merging, so a sole
      # surviving walk stands at a common ancestor of every node, and the
      # climb can stop there, well below the top of a large document.  The
      # early stop is sound only while no walk has ended at a parentless
      # root: after that, the survivor has to keep climbing until it merges,
      # or its subtree would be traversed beside that root's tree instead of
      # inside it.
      tree_roots = []
      until walks.empty? || (walks.size == 1 && tree_roots.empty?)
        next_walks = []
        walks.each do |node|
          parent = node.parent
          if parent.nil?
            tree_roots << node
          elsif reduced_children.key?(parent)
            (reduced_children[parent] ||= []) << node
          else
            reduced_children[parent] = [node]
            next_walks << parent
          end
        end
        walks = next_walks
      end

      # Depth-first traversal of the reduced tree, emitting nodes in document
      # order: each node, then its attributes, then its children.
      sorted = []
      stack = tree_roots.concat(walks).reverse!
      until stack.empty?
        node = stack.pop
        sorted << node if nodeset.include?(node)

        if elements_with_attribute&.include?(node)
          node.attributes.each_attribute do |attribute|
            sorted << attribute if nodeset.include?(attribute)
          end
        end

        children = reduced_children[node]
        next unless children
        if children.size == 1
          stack << children[0]
        else
          # Every node of the reduced tree is linked under its parent, so
          # being a key of reduced_children is enough to tell which of the
          # real children belong to it.
          in_document_order = []
          node.each do |child|
            next unless reduced_children.key?(child)
            in_document_order << child
            break if in_document_order.size == children.size
          end
          stack.concat(in_document_order.reverse!)
        end
      end
      sorted
    end

    # Scanner for descendant-or-self axis
    def descendant_or_self(nodeset, tester, selector)
      descendant(nodeset, tester, selector, include_self: true)
    end

    # Scanner for descendant axis
    def descendant(nodeset, tester, selector, include_self: false)
      # A node without children, such as an attribute or a text, still has itself.
      nodeset = nodeset.select {|node| node.respond_to?(:children) } unless include_self
      targets = Set.new.compare_by_identity.replace(nodeset)
      descendant_anchor_roots(nodeset).flat_map do |root|
        descendant_positional_scan(root, targets, tester, selector, include_self)
      end
    end

    def descendant_anchor_roots(nodes)
      seen = Set.new.compare_by_identity
      nodes.each do |node|
        descendant_traverse(node, include_self: false) do |n|
          if !seen.include?(n)
            seen << n
            true
          end
        end
      end
      nodes.reject {|node| seen.include?(node) }
    end

    def descendant_positional_scan(root, targets, tester, selector, include_self)
      events = []
      descendant_traverse_event(root) do |type, node|
        if type == :enter
          if include_self
            events << :push if targets.include?(node)
            events << node if tester.call(node)
          else
            events << node if !node.equal?(root) && tester.call(node)
            events << :push if targets.include?(node)
          end
        elsif type == :leave
          events << :pop if targets.include?(node)
        end
      end
      sequence_positional_scan(events, selector)
    end

    # Select nodes matching the positional predicate from a sequence of events.
    # Events are: :push, :pop, and node
    # push/pop is an event that pushes/pops an anchor of position-based predicate
    def sequence_positional_scan(events, selector)
      case selector
      when :uniq
        return events.grep_v(Symbol)
      when :nodesets
        nodes = []
        indexes = []
        nodesets = []
        last_range = nil
        events.each do |e|
          case e
          when :push
            indexes << nodes.size
          when :pop
            start_idx = indexes.pop
            range = start_idx...nodes.size
            nodesets << nodes[range] if last_range != range
            last_range = range
          else
            nodes << e
          end
        end
        return nodesets
      end

      operator, value = selector
      reverse = operator == :reverse_index_eq || operator == :reverse_index_lt || operator == :reverse_index_gt
      events = events.reverse_each if reverse
      start_event = reverse ? :pop : :push
      end_event = reverse ? :push : :pop
      anchor_indexes = []
      anchor_set = Set.new
      node_index = 0
      result = []
      events.each do |event|
        if event == start_event
          anchor_indexes << node_index
          anchor_set << node_index
        elsif event == end_event
          idx = anchor_indexes.pop
          anchor_set.delete(idx) if anchor_indexes.last != idx
        else # event is a node that passed the tester
          case operator
          when :index_eq, :reverse_index_eq
            result << event if anchor_set.include?(node_index - value)
          when :index_lt, :reverse_index_lt
            result << event if node_index - anchor_indexes.last < value
          when :index_gt, :reverse_index_gt
            result << event if node_index > value
          end
          node_index += 1
        end
      end
      result
    end

    # Scans the node and its descendants in document order
    # and dispatches two types of events: :enter and :leave for each node.
    def descendant_traverse_event(node)
      stack = [node]
      until stack.empty?
        if stack.last
          node = stack.last
          # Push nil as a mark that we are entering this node.
          # If we see this mark again, we know to pop the node and yield :leave
          stack << nil
          yield :enter, node
          node_type = node.node_type
          if node_type == :element or node_type == :document
            node.children.reverse_each do |child|
              stack << child if child.node_type != :xmldecl
            end
          end
        else
          stack.pop
          node = stack.pop
          yield :leave, node
        end
      end
    end

    # Scans the descendants of a node in document order and yields each node to the block.
    # If a block returns falsy value, the node's descendants are not traversed.
    def descendant_traverse(anchor_node, include_self:)
      stack = [anchor_node]
      until stack.empty?
        node = stack.pop
        if include_self || !node.equal?(anchor_node)
          next unless yield node
        end

        node_type = node.node_type
        if node_type == :element or node_type == :document
          node.children.reverse_each do |child|
            stack << child if child.node_type != :xmldecl
          end
        end
      end
    end

    # Scanner for preceding axis
    def preceding(nodeset, tester, selector)
      # What precedes an attribute is what precedes its element
      nodes = nodeset.map {|node| node.node_type == :attribute ? node.element : node }.compact
      nodesets = nodes.map {|node| preceding_nodes(node) }
      non_optimized_nodesets_select(nodesets, tester, selector)
    end

    # Builds a nodeset of all of the preceding nodes of the supplied node,
    # in reverse document order
    # preceding:: includes every element in the document that precedes this node,
    # except for ancestors
    def preceding_nodes(node)
      ancestors = []
      parent = node.parent
      while parent
        ancestors << parent
        parent = parent.parent
      end

      precedings = []
      preceding_node = preceding_node_of(node)
      while preceding_node
        if ancestors.include?(preceding_node)
          ancestors.delete(preceding_node)
        else
          precedings << preceding_node
        end
        preceding_node = preceding_node_of(preceding_node)
      end
      precedings
    end

    def preceding_node_of( node )
      psn = node.previous_sibling_node
      if psn.nil?
        if node.parent.nil? or node.parent.class == Document
          return nil
        end
        return node.parent
        #psn = preceding_node_of( node.parent )
      end
      while psn and psn.kind_of? Element and psn.children.size > 0
        psn = psn.children[-1]
      end
      psn
    end

    # Scanner for following axis
    def following(nodeset, tester, selector)
      attributes, nodes = nodeset.partition {|node| node.node_type == :attribute }
      anchors = Set.new.compare_by_identity.replace(nodes)
      # An attribute comes after its element but before the children of the element
      attribute_anchors = Set.new.compare_by_identity.replace(attributes.map(&:element).compact)
      first = anchors.first || attribute_anchors.first
      return [] unless first

      events = []
      descendant_traverse_event(first.document || first.root) do |type, node|
        events << :push if type == :leave && anchors.include?(node)
        events << node if !events.empty? && type == :enter && tester.call(node)
        events << :push if type == :enter && attribute_anchors.include?(node)
      end
      (anchors.size + attribute_anchors.size).times { events << :pop }
      sequence_positional_scan(events, selector)
    end

    def child(nodeset)
      nodesets = []
      nodeset.each do |node|
        node_type = node.node_type
        # trace(:child, node_type, node)
        case node_type
        when :element
          nodesets << node.children
        when :document
          new_nodeset = node.children.reject do |child|
            case child
            when XMLDecl, Text
              true # Ignore
            end
          end
          nodesets << new_nodeset unless new_nodeset.empty?
        end
      end
      nodesets
    end

    def norm b
      case b
      when true, false
        b
      when 'true', 'false'
        @functions.boolean( b )
      when /^\d+(\.\d+)?$/, Numeric
        @functions.number( b )
      else
        @functions.string( b )
      end
    end

    def equality_relational_compare(set1, op, set2)
      if set1.kind_of? Array and set2.kind_of? Array
        # If both objects to be compared are node-sets, then the
        # comparison will be true if and only if there is a node in the
        # first node-set and a node in the second node-set such that the
        # result of performing the comparison on the string-values of
        # the two nodes is true.
        set1.product(set2).any? do |node1, node2|
          node_string1 = @functions.string(node1)
          node_string2 = @functions.string(node2)
          compare(node_string1, op, node_string2)
        end
      elsif set1.kind_of? Array or set2.kind_of? Array
        if set1 == true or set1 == false or set2 == true or set2 == false
          # If one object to be compared is a node-set and the other is
          # a boolean, then the comparison will be true if and only if
          # the result of performing the comparison on the boolean and
          # on the result of converting the node-set to a boolean using
          # the boolean function is true.
          compare(@functions.boolean(set1), op, @functions.boolean(set2))
        elsif set1.kind_of? Array
          # If one object to be compared is a node-set and the other is
          # a number (string), then the comparison will be true if and
          # only if there is a node in the node-set such that the result
          # of performing the comparison on the number to be compared
          # and on the result of converting the string-value of that
          # node to a number using the number function (on the
          # string-value of the node and the other string) is true.
          set1.any? do |node|
            compare(node_set_item_value(node, set2), op, set2)
          end
        else
          # Keep the operand order: "1 < @n" is not "@n < 1".
          set2.any? do |node|
            compare(set1, op, node_set_item_value(node, set1))
          end
        end
      else
        # If neither is nodeset,
        #   If op is = or !=
        #     If either boolean, convert to boolean
        #     If either number, convert to number
        #     Else, convert to string
        #   Else
        #     Convert both to numbers and compare
        compare(set1, op, set2)
      end
    end

    def node_set_item_value(node, other)
      if other.kind_of? Numeric
        @functions.number(node)
      else
        @functions.string(node)
      end
    end

    def value_type(value)
      case value
      when true, false
        :boolean
      when Numeric
        :number
      when String
        :string
      else
        raise "[BUG] Unexpected value type: <#{value.inspect}>"
      end
    end

    def normalize_compare_values(a, operator, b)
      a_type = value_type(a)
      b_type = value_type(b)
      case operator
      when :eq, :neq
        if a_type == :boolean or b_type == :boolean
          a = @functions.boolean(a) unless a_type == :boolean
          b = @functions.boolean(b) unless b_type == :boolean
        elsif a_type == :number or b_type == :number
          a = @functions.number(a) unless a_type == :number
          b = @functions.number(b) unless b_type == :number
        else
          a = @functions.string(a) unless a_type == :string
          b = @functions.string(b) unless b_type == :string
        end
      when :lt, :lteq, :gt, :gteq
        a = @functions.number(a) unless a_type == :number
        b = @functions.number(b) unless b_type == :number
      else
        message = "[BUG] Unexpected compare operator: " +
          "<#{operator.inspect}>: <#{a.inspect}>: <#{b.inspect}>"
        raise message
      end
      [a, b]
    end

    def compare(a, operator, b)
      a, b = normalize_compare_values(a, operator, b)
      case operator
      when :eq
        a == b
      when :neq
        a != b
      when :lt
        a < b
      when :lteq
        a <= b
      when :gt
        a > b
      when :gteq
        a >= b
      else
        message = "[BUG] Unexpected compare operator: " +
          "<#{operator.inspect}>: <#{a.inspect}>: <#{b.inspect}>"
        raise message
      end
    end
  end
end
