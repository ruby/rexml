# frozen_string_literal: false

require "test/unit"
require "core_assertions"

require "rexml/parsers/xpathparser"

module REXMLTests
  class TestParserXPathParser < Test::Unit::TestCase
    include Test::Unit::CoreAssertions

    sub_test_case("#abbreviate") do
      def abbreviate(xpath)
        parser = REXML::Parsers::XPathParser.new
        parser.abbreviate(xpath)
      end

      def test_document
        assert_equal("/",
                     abbreviate("/"))
      end

      def test_raw_literal
        assert_equal("1",
                     abbreviate("1"))
      end

      def test_unary_operator
        assert_equal("-1",
                     abbreviate("-1"))
        assert_equal("/a[-/b]",
                     abbreviate("/a[-/b]"))
      end

      def test_binary_operator
        assert_equal("1 * 2 + 3 - 4",
                     abbreviate("1 * 2 + 3 - 4"))
        assert_equal("/a | /b",
                     abbreviate("/a | /b"))
        assert_equal("/a[1 + /b * 2]",
                     abbreviate("/a[1 + /b * 2]"))
      end

      def test_operand_with_path
        assert_equal("/a/b + 1",
                     abbreviate("/a/b + 1"))
      end

      def test_paren
        assert_equal("(1 + 2) * 3",
                     abbreviate("(1 + 2) * 3"))
      end

      def test_predicate_paren
        assert_equal("/a[(b + c) * d]",
                      abbreviate("/a[(b + c) * d]"))
      end

      def test_path_paren
        assert_equal("(a/b)[2]",
                     abbreviate("(a/b)[2]"))
      end

      def test_unknown_not_infinitely_recursing
        assert_instance_of(String, abbreviate([:unknown]))
      end

      def test_function
        assert_equal("string-length(a/b[last()])",
                     abbreviate("string-length(a/b[last()])"))
      end

      def test_descendant_or_self_only
        assert_equal("//",
                     abbreviate("/descendant-or-self::node()/"))
      end

      def test_descendant_or_self_absolute
        assert_equal("//a/b",
                     abbreviate("/descendant-or-self::node()/a/b"))
      end

      def test_descendant_or_self_relative
        assert_equal("a//b",
                     abbreviate("a/descendant-or-self::node()/b"))
      end

      def test_descendant_or_self_not_node
        assert_equal("/descendant-or-self::text()",
                     abbreviate("/descendant-or-self::text()"))
      end

      def test_self_absolute
        assert_equal("/a/./b",
                     abbreviate("/a/self::node()/b"))
      end

      def test_self_relative
        assert_equal("a/./b",
                     abbreviate("a/self::node()/b"))
      end

      def test_self_not_node
        assert_equal("/self::text()",
                     abbreviate("/self::text()"))
      end

      def test_parent_absolute
        assert_equal("/a/../b",
                     abbreviate("/a/parent::node()/b"))
      end

      def test_parent_relative
        assert_equal("a/../b",
                     abbreviate("a/parent::node()/b"))
      end

      def test_parent_not_node
        assert_equal("/a/parent::text()",
                     abbreviate("/a/parent::text()"))
      end

      def test_any_absolute
        assert_equal("/*/a",
                     abbreviate("/*/a"))
      end

      def test_any_relative
        assert_equal("a/*/b",
                     abbreviate("a/*/b"))
      end

      def test_following_sibling_absolute
        assert_equal("/following-sibling::a/b",
                     abbreviate("/following-sibling::a/b"))
      end

      def test_following_sibling_relative
        assert_equal("a/following-sibling::b/c",
                     abbreviate("a/following-sibling::b/c"))
      end

      def test_predicate_index
        assert_equal("a[5]/b",
                     abbreviate("a[5]/b"))
      end

      def test_attribute_relative
        assert_equal("a/@b",
                     abbreviate("a/attribute::b"))
      end

      def test_filter_attribute
        assert_equal("a/b[@i = 1]/c",
                     abbreviate("a/b[attribute::i=1]/c"))
      end

      def test_filter_string_single_quote
        assert_equal("a/b[@name = \"single ' quote\"]/c",
                     abbreviate("a/b[attribute::name=\"single ' quote\"]/c"))
      end

      def test_filter_string_double_quote
        assert_equal("a/b[@name = 'double \" quote']/c",
                     abbreviate("a/b[attribute::name='double \" quote']/c"))
      end
    end

    def test_spaces_between_tokens
      # REXML doesn't support space between function-name and opening paren.
      # Spaces after `(` and spaces around `)`, `[`, `]` are tested here.
      parser = REXML::Parsers::XPathParser.new
      assert_equal(
        parser.parse('//a/b[c][d]/e'),
        parser.parse(' // a / b [ c ] [ d ] / e '),
      )
      assert_equal(
        parser.parse('/a/b[string-length("1")<(2+3)]/c'),
        parser.parse(' / a / b [ string-length( "1" ) < ( 2 + 3 ) ] / c '),
      )
      assert_equal(
        parser.parse('//processing-instruction("a")'),
        parser.parse('//processing-instruction( "a" )'),
      )
    end

    def test_line_breaks_between_tokens
      parser = REXML::Parsers::XPathParser.new
      assert_equal(
        parser.parse('//a[1]'),
        parser.parse("//a[\n1\n]"),
      )
      assert_equal(
        parser.parse('//a[count(b) > 1]'),
        parser.parse("//a[\ncount(b) > 1\n]"),
      )
      assert_equal(
        parser.parse('//a[@b = "c"]'),
        parser.parse("//a[@b =\n\"c\"]"),
      )
      assert_equal(
        parser.parse('//a[@b = $c]'),
        parser.parse("//a[@b =\n$c]"),
      )
      assert_equal(
        parser.parse('//a[ancestor::b]/*'),
        parser.parse("//a[\nancestor::b]/\n*"),
      )
      assert_equal(
        parser.parse('//a = (1 + 2)'),
        parser.parse("//a =\n(1 + 2)"),
      )
    end

    def test_line_breaks_in_literal
      parser = REXML::Parsers::XPathParser.new
      assert_equal([:literal, "a\n1"],
                   parser.parse("\"a\n1\""))
      assert_equal([:literal, "a\nb(c)"],
                   parser.parse("'a\nb(c)'"))
      assert_equal([:function, "concat", [[:literal, "a"], [:literal, "b\n$c"]]],
                   parser.parse("concat('a', 'b\n$c')"))
      assert_equal([:eq,
                    [:child, :qname, "", "a"],
                    [:literal, "b\n* c"]],
                   parser.parse("a = 'b\n* c'"))
      assert_equal([:eq,
                    [:child, :qname, "", "a"],
                    [:literal, "b\n| c"]],
                   parser.parse("a = 'b\n| c'"))
    end

    def test_qname_must_start_at_the_beginning_of_the_expression
      parser = REXML::Parsers::XPathParser.new
      assert_raise(REXML::ParseException) do
        parser.parse("//a/1\nb")
      end
      assert_raise(REXML::ParseException) do
        parser.parse("child::1\nb")
      end
      assert_equal([:child, :qname, "a", "b"], parser.parse("a:b"))
    end

    def test_word_operators_with_any_whitespace
      parser = REXML::Parsers::XPathParser.new
      # XPath 1.0 allows a space, tab, CR or LF around the operator names
      %w[and or div mod].each do |operator|
        expected = parser.parse("a #{operator} b")
        ["\t", "\n", "\r\n", " \t "].each do |space|
          assert_equal(expected,
                       parser.parse("a#{space}#{operator}#{space}b"),
                       "#{operator} separated by #{space.inspect}")
        end
      end
      assert_equal(parser.parse('//a[@b = 1 and @c = 2]'),
                   parser.parse("//a[@b = 1\nand\t@c = 2]"))
      assert_equal(parser.parse('3 div 2 mod 1'),
                   parser.parse("3\ndiv\n2\tmod\t1"))
    end

    def test_unary_minus_with_spaces
      parser = REXML::Parsers::XPathParser.new
      assert_equal(
        parser.parse('(-6) div -3'),
        parser.parse(' ( - 6 ) div - 3 '),
      )
      assert_equal(
        parser.parse('--6'),
        parser.parse(' - - 6 '),
      )
      assert_equal(
        parser.parse('-6'),
        parser.parse(' -6'),
      )
      assert_equal(
        parser.parse('//v[-1]'),
        parser.parse('//v[ -1 ]'),
      )
      assert_equal(
        parser.parse('//v[1] - --1'),
        parser.parse('//v[1] - - - 1'),
      )
    end

    def test_unary_minus_without_operand
      parser = REXML::Parsers::XPathParser.new
      assert_raise(REXML::ParseException) do
        parser.parse('-')
      end
      assert_raise(REXML::ParseException) do
        parser.parse(' - - ')
      end
    end

    def test_unbalanced_brackets
      parser = REXML::Parsers::XPathParser.new
      ["a[", "a/*[1", "//*[position()", "a/*[p*[x]", "(a", "(a/b", "a[(1]", "count(a"].each do |xpath|
        assert_raise(REXML::ParseException, xpath) do
          parser.parse(xpath)
        end
      end
    end

    def test_processing_instruction
      parser = REXML::Parsers::XPathParser.new
      assert_equal([:child, :processing_instruction, nil],
                   parser.parse("processing-instruction()"))
      assert_equal([:child, :processing_instruction, nil],
                   parser.parse("processing-instruction( \n )"))
      assert_equal([:child, :processing_instruction, "foo"],
                   parser.parse("processing-instruction('foo')"))
      assert_equal([:child, :processing_instruction, "foo"],
                   parser.parse('processing-instruction("foo")'))
      assert_equal([:child, :processing_instruction, "foo"],
                   parser.parse("processing-instruction( \n\"foo\"\n )"))
      assert_equal([:child, :processing_instruction, ""],
                   parser.parse("processing-instruction('')"))
      assert_equal([:child, :processing_instruction, ""],
                   parser.parse('processing-instruction("")'))
      assert_equal([:child, :processing_instruction, "a'b"],
                   parser.parse(%q{processing-instruction("a'b")}))
      assert_equal([:child, :processing_instruction, 'a"b'],
                   parser.parse(%q{processing-instruction('a"b')}))
    end

    def test_processing_instruction_invalid
      parser = REXML::Parsers::XPathParser.new
      [
        "processing-instruction(",
        "processing-instruction(   ",
        "processing-instruction(foo)",
        "processing-instruction(123)",
        'processing-instruction("foo)',
        "processing-instruction('foo)",
        'processing-instruction("foo"',
        'processing-instruction("foo" "bar")',
        'processing-instruction("foo", "bar")',
      ].each do |xpath|
        assert_raise(REXML::ParseException, xpath) do
          parser.parse(xpath)
        end
      end
    end

    def test_mult_asterisk_without_surrounding_spaces
      parser = REXML::Parsers::XPathParser.new
      assert_equal(parser.parse("1 * 2 * 3"), parser.parse("1*2*3"))
      assert_equal(parser.parse("a[( ( 1 + 2 ) * 3 + 4 * ( 5 + 6 ) ) * 7 < 8]"), parser.parse("a[((1+2)*3+4*(5+6))*7<8]"))
      # number(a/b) * 2
      assert_equal(parser.parse("(a/b) * 2"), parser.parse("(a/b)*2"))
      assert_equal(parser.parse("a/b * 2"), parser.parse("a/b*2"))
      # number(a/b/*) * 2
      assert_equal(parser.parse("a/b/* * 2"), parser.parse("a/b/**2"))
      # number(*) * number(*/*) * number(*)
      assert_equal(parser.parse("* * */* * *"), parser.parse("***/***"))
    end

    def test_linear_performance_binary_operators
      omit("This is fragile on JRuby") if RUBY_ENGINE == "jruby"
      parser = REXML::Parsers::XPathParser.new
      seq = [1000, 10000, 150000]
      ["=", " or b"].each do |operation|
        build = ->(n) { "a" + operation * n }
        assert_linear_performance(seq, rehearsal: 10, pre: build) do |xpath|
          parser.parse(xpath)
        end
      end
    end
  end
end
