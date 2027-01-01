require "test/unit"
require "core_assertions"

require "rexml/document"

module REXMLTests
  class TestParseElement < Test::Unit::TestCase
    include Test::Unit::CoreAssertions

    def parse(xml)
      REXML::Document.new(xml)
    end

    class TestInvalid < self
      def test_top_level_no_tag
        exception = assert_raise(REXML::ParseException) do
          parse(" ")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Malformed XML: No root element
Line: 1
Position: 1
Last 80 unconsumed characters:

        DETAIL
      end

      def test_top_level_no_tag_with_xml_declaration
        exception = assert_raise(REXML::ParseException) do
          parse("<?xml version='1.0'?>")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Malformed XML: No root element
Line: 1
Position: 21
Last 80 unconsumed characters:

        DETAIL
      end

      def test_top_level_no_tag_with_comment
        exception = assert_raise(REXML::ParseException) do
          parse("<!-- comment -->")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Malformed XML: No root element
Line: 1
Position: 16
Last 80 unconsumed characters:

        DETAIL
      end

      def test_top_level_end_tag
        exception = assert_raise(REXML::ParseException) do
          parse("</a>")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Unexpected top-level end tag (got 'a')
Line: 1
Position: 4
Last 80 unconsumed characters:

        DETAIL
      end

      def test_missing_whitespace_between_attributes
        exception = assert_raise(REXML::ParseException) do
          parse("<a b='1'c='2'/>")
        end
        assert_equal(<<~DETAIL.chomp, exception.to_s)
          Missing whitespace before attribute: <c>
          Line: 1
          Position: 15
          Last 80 unconsumed characters:
          c='2'/>
        DETAIL
      end

      def test_no_end_tag
        exception = assert_raise(REXML::ParseException) do
          parse("<a></")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Missing end tag for 'a'
Line: 1
Position: 5
Last 80 unconsumed characters:
</
        DETAIL
      end

      def test_empty_namespace_attribute_name
        exception = assert_raise(REXML::ParseException) do
          parse("<x :a=\"\"></x>")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Invalid attribute name: <:a="">
Line: 1
Position: 13
Last 80 unconsumed characters:
:a=""></x>
        DETAIL
      end

      def test_empty_namespace_attribute_name_with_utf8_character
        exception = assert_raise(REXML::ParseException) do
          parse("<x :\xE2\x80\x8B>") # U+200B ZERO WIDTH SPACE
        end
        assert_equal(<<-DETAIL.chomp.force_encoding("ASCII-8BIT"), exception.to_s)
Invalid attribute name: <:\xE2\x80\x8B>
Line: 1
Position: 8
Last 80 unconsumed characters:
:\xE2\x80\x8B>
        DETAIL
      end

      def test_garbage_less_than_before_root_element_at_line_start
        exception = assert_raise(REXML::ParseException) do
          parse("<\n<x/>")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
malformed XML: missing tag start
Line: 2
Position: 6
Last 80 unconsumed characters:
< <x/>
        DETAIL
      end

      def test_garbage_less_than_slash_before_end_tag_at_line_start
        exception = assert_raise(REXML::ParseException) do
          parse("<x></\n</x>")
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Missing end tag for 'x'
Line: 2
Position: 10
Last 80 unconsumed characters:
</ </x>
        DETAIL
      end

      def test_after_root
        exception = assert_raise(REXML::ParseException) do
          parser = REXML::Parsers::BaseParser.new('<a></a><b>')
          while parser.has_next?
            parser.pull
          end
        end

        assert_equal(<<~DETAIL.chomp, exception.to_s)
          Malformed XML: Extra tag at the end of the document (got '<b')
          Line: 1
          Position: 10
          Last 80 unconsumed characters:

        DETAIL
      end

      def test_after_empty_element_tag_root
        exception = assert_raise(REXML::ParseException) do
          parser = REXML::Parsers::BaseParser.new('<a/><b>')
          while parser.has_next?
            parser.pull
          end
        end

        assert_equal(<<~DETAIL.chomp, exception.to_s)
          Malformed XML: Extra tag at the end of the document (got '<b')
          Line: 1
          Position: 7
          Last 80 unconsumed characters:

        DETAIL
      end

      def test_undefined_prefix_after_end_tag
        exception = assert_raise(REXML::UndefinedNamespaceException) do
          parse("<a><b xmlns:x='ns-uri'></b><x:c/></a>")
        end
        assert_equal("Undefined prefix x found", exception.to_s)
      end

      def test_other_prefix_bound_to_xml_namespace
        exception = assert_raise(REXML::ParseException) do
          parse('<a xmlns:x="http://www.w3.org/XML/1998/namespace"/>')
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
Only the 'xml' prefix may be bound to the XML namespace (http://www.w3.org/TR/REC-xml-names/#ns-decl)
Line: 1
Position: 51
Last 80 unconsumed characters:
/>
        DETAIL
      end

      def test_prefix_bound_to_xmlns_namespace
        exception = assert_raise(REXML::ParseException) do
          parse('<a xmlns:x="http://www.w3.org/2000/xmlns/"/>')
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
No prefix may be bound to the 'xmlns' namespace (http://www.w3.org/TR/REC-xml-names/#ns-decl)
Line: 1
Position: 44
Last 80 unconsumed characters:
/>
        DETAIL
      end

      def test_default_namespace_bound_to_xml_namespace
        exception = assert_raise(REXML::ParseException) do
          parse('<a xmlns="http://www.w3.org/XML/1998/namespace"/>')
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
The default namespace must not be bound to http://www.w3.org/XML/1998/namespace (http://www.w3.org/TR/REC-xml-names/#ns-decl)
Line: 1
Position: 49
Last 80 unconsumed characters:
/>
        DETAIL
      end

      def test_default_namespace_bound_to_xmlns_namespace
        exception = assert_raise(REXML::ParseException) do
          parse('<a xmlns="http://www.w3.org/2000/xmlns/"/>')
        end
        assert_equal(<<-DETAIL.chomp, exception.to_s)
The default namespace must not be bound to http://www.w3.org/2000/xmlns/ (http://www.w3.org/TR/REC-xml-names/#ns-decl)
Line: 1
Position: 42
Last 80 unconsumed characters:
/>
        DETAIL
      end
    end

    def test_attributes_with_valid_spacing
      assert_equal("1", parse("<a b='1'/>").root.attributes["b"])
      assert_equal("2", parse("<a b='1' c='2'></a>").root.attributes["c"])
      assert_equal("1", parse("<a b='1' ></a>").root.attributes["b"])
    end

    def test_restore_namespace_after_end_tag
      document = parse(<<~XML)
        <a xmlns:x="ns-uri-x" xmlns:y="ns-uri-y">
          <b xmlns:x="ns-uri-y"></b>
          <c x:d="1" y:d="2"/>
        </a>
      XML
      attributes = document.root.elements["c"].attributes
      assert_equal("1", attributes["x:d"])
      assert_equal("2", attributes["y:d"])
    end

    def test_combining_character_in_name
      # U+0301 COMBINING ACUTE ACCENT
      document = parse("<cafe\u0301 e\u0301t\u0301e\u0301=\"1\"/>")
      assert_equal(["cafe\u0301", "1"],
                   [document.root.name,
                    document.root.attributes["e\u0301t\u0301e\u0301"]])
    end

    def test_extender_in_name
      # U+00B7 MIDDLE DOT
      document = parse("<col\u00B7leccio/>")
      assert_equal("col\u00B7leccio", document.root.name)
    end

    def test_linear_performance_attribute_value_gt
      seq = [10000, 50000, 100000, 150000, 200000]
      assert_linear_performance(seq, rehearsal: 10) do |n|
        REXML::Document.new('<test testing="' + ">" * n + '"></test>')
      end
    end

    def test_linear_performance_deep_same_name_attributes
      omit("This is fragile on JRuby") if RUBY_ENGINE == "jruby"
      seq = [100, 500, 1000, 1500, 2000]
      assert_linear_performance(seq, rehearsal: 10) do |n|
        xml = <<-XML
<?xml version="1.0"?>
<root xmlns:ns="ns-uri">
#{"<x ns:name='ns-value' name='value'>\n" * n}
#{"</x>\n" * n}
</root>
        XML
        REXML::Document.new(xml)
      end
    end
  end
end
