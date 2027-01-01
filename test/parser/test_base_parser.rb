# frozen_string_literal: false

require 'rexml/parsers/baseparser'

module REXMLTests
  class BaseParserTester < Test::Unit::TestCase
    def test_xml_declaration_after_stream_change
      parser = REXML::Parsers::BaseParser.new('<?xml version="1.0"?><first/>')
      parser.pull while parser.has_next?

      parser.stream = '<?xml version="1.1"?><second/>'
      assert_equal([:xmldecl, "1.1", nil, nil], parser.pull)
      assert_equal([:start_element, "second", {}], parser.pull)
    end

    def test_large_xml
      large_text = "a" * 100_000
      xml = <<-XML
        <?xml version="1.0"?>
        <root>
          <child>#{large_text}</child>
          <child>#{large_text}</child>
        </root>
      XML

      parser = REXML::Parsers::BaseParser.new(xml)
      while parser.has_next?
        parser.pull
      end

      assert do
        parser.position < xml.bytesize
      end
    end

    def test_attribute_prefixed_by_xml
      xml = <<-XML
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE html>
        <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en" lang="en">
          <head>
            <title>XHTML Document</title>
          </head>
          <body>
            <h1>XHTML Document</h1>
            <p xml:lang="ja" lang="ja">For Japanese</p>
          </body>
        </html>
      XML

      parser = REXML::Parsers::BaseParser.new(xml)
      5.times {parser.pull}

      html = parser.pull
      assert_equal([:start_element,
                    "html",
                    {"xmlns" => "http://www.w3.org/1999/xhtml",
                     "xml:lang" => "en",
                     "lang" => "en"}],
                   html)

      15.times {parser.pull}

      p = parser.pull
      assert_equal([:start_element,
                    "p",
                    {"xml:lang" => "ja", "lang" => "ja"}],
                   p)
    end

    def test_invalid_byte_sequence_in_processing_instruction
      parser = REXML::Parsers::BaseParser.new("<?p \xFF?><a/>")
      error = assert_raise(REXML::ParseException) do
        parser.pull
      end
      assert_kind_of(ArgumentError, error.continued_exception)
    end

    def test_invalid_byte_sequence_in_comment
      parser = REXML::Parsers::BaseParser.new("<!--\xFF--><a/>")
      assert_raise(REXML::ParseException) do
        parser.pull
      end
    end

    def test_unknown_encoding_name
      source = "<?xml version='1.0' encoding='unknown'?><a/>"
      parser = REXML::Parsers::BaseParser.new(source)
      error = assert_raise(REXML::ParseException) do
        parser.pull
      end
      assert_equal("Bad encoding name unknown",
                   error.continued_exception.message)
    end
  end
end
