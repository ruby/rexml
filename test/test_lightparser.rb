# frozen_string_literal: false

require 'rexml/parsers/lightparser'

module REXMLTests
  class LightParserTester < Test::Unit::TestCase
    include Helper::Fixture
    include REXML
    def test_parsing
      File.open(fixture_path("documentation.xml")) do |f|
        parser = REXML::Parsers::LightParser.new( f )
        parser.parse
        parser.rewind
        assert_equal(:xmldecl, parser.parse[1][0])
      end
    end
  end
end
