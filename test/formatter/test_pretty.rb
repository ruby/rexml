module REXMLTests
  class PrettyFormatterTest < Test::Unit::TestCase
    def format(node, indentation=2, width: nil)
      formatter = REXML::Formatters::Pretty.new(indentation)
      formatter.width = width if width
      output = +""
      formatter.write(node, output)
      output
    end

    class InstructionTest < self
      def test_instruction_is_indented_like_comment
        document = REXML::Document.new("<a><?pi data?><!--c--><b/></a>")
        assert_equal("<a>\n  <?pi data?>\n  <!--c-->\n  <b/>\n</a>",
                     format(document))
      end
    end

    class TextTest < self
      def test_source_document_is_not_modified
        document = REXML::Document.new("<a><b>hello   world</b></a>")
        format(document)
        assert_equal("<a><b>hello   world</b></a>", document.to_s)
      end

      def test_raw_text_value_is_not_modified
        text = REXML::Text.new("hello   world", true, nil, true)
        format(text)
        assert_equal("hello   world", text.value)
      end

      def test_whitespace_is_replaced_with_space
        document = REXML::Document.new("<a><b>x\ty</b></a>")
        assert_equal("<a>\n  <b>\n    x y\n  </b>\n</a>", format(document))
      end

      def test_consecutive_spaces_are_squeezed
        document = REXML::Document.new("<a><b>x   y</b></a>")
        assert_equal("<a>\n  <b>\n    x y\n  </b>\n</a>", format(document))
      end

      def test_wrap_non_ascii
        document = REXML::Document.new("<r>こんにちは 世界 こんにちは 世界</r>")
        assert_equal("<r>\n  こんにちは 世界\n  こんにちは 世界\n</r>",
                     format(document, width: 12))
      end

      def test_wrap_unbreakable_word
        document = REXML::Document.new("<r>abcdefghi jkl mno</r>")
        assert_equal("<r>\n  abcdefghi jkl mno\n</r>",
                     format(document, width: 8))
      end

      def test_wrap_deep_nesting_negative_width
        document = REXML::Document.new("<a><b><c>hello world foo</c></b></a>")
        assert_equal("<a>\n  <b>\n    <c>\n      hello world foo\n    </c>\n  </b>\n</a>",
                     format(document, width: 4))
      end

      def test_wrap_infinite_width
        text = "hello world " * 10
        document = REXML::Document.new("<r>#{text}</r>")
        assert_equal("<r>\n  #{text}\n</r>",
                     format(document, width: Float::INFINITY))
      end

      def test_wrap_large_width
        prefix = "あ" + "a" * 99_999
        document = REXML::Document.new("<r>#{prefix} b c</r>")
        assert_equal("<r>\n  #{prefix} b\n  c\n</r>",
                     format(document, width: 100_005))
      end
    end

    class CDataTest < self
      def test_end_marker
        document = REXML::Document.new("<a/>")
        document.root.add(REXML::CData.new("a]]>b"))
        assert_equal("<a>\n  <![CDATA[a]]]]><![CDATA[>b]]>\n</a>",
                     format(document))
      end
    end
  end
end
