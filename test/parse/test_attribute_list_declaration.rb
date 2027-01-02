require "test/unit"
require "core_assertions"

require "rexml/document"

module REXMLTests
  class TestParseAttributeListDeclaration < Test::Unit::TestCase
    include Test::Unit::CoreAssertions

    def parse(internal_subset)
      REXML::Document.new("<!DOCTYPE root [#{internal_subset}]><root/>")
    end

    def test_default_value
      assert_equal("value", parse('<!ATTLIST root a CDATA "value">').root.attributes["a"])
      assert_equal("value", parse("<!ATTLIST root a CDATA 'value'>").root.attributes["a"])
      assert_nil(parse("<!ATTLIST root a CDATA #IMPLIED>").root.attributes["a"])
    end

    def test_default_value_fixed
      assert_equal("value", parse('<!ATTLIST root a CDATA #FIXED "value">').root.attributes["a"])
      assert_equal("value", parse("<!ATTLIST root a CDATA #FIXED 'value'>").root.attributes["a"])
    end

    def test_default_value_literal_whitespace_normalized
      assert_equal("x y", parse("<!ATTLIST root a CDATA \"x\ny\">").root.attributes["a"])
      assert_equal("x\ny", parse('<!ATTLIST root a CDATA "x&#10;y">').root.attributes["a"])
    end

    def test_default_value_fixed_whitespace
      assert_equal("value", parse('<!ATTLIST root a CDATA #FIXED  "value">').root.attributes["a"])
      assert_equal("value", parse("<!ATTLIST root a CDATA #FIXED\n'value'>").root.attributes["a"])
    end

    def test_default_value_notation
      assert_equal("gif", parse('<!ATTLIST root a NOTATION (gif|png) "gif">').root.attributes["a"])
      assert_nil(parse("<!ATTLIST root a NOTATION (gif|png) #IMPLIED>").root.attributes["a"])
    end

    def test_linear_performance_space
      seq = [10000, 50000, 100000, 150000, 200000]
      assert_linear_performance(seq, rehearsal: 10) do |n|
        REXML::Document.new("<!DOCTYPE root SYSTEM \"foo.dtd\" [<!ATTLIST " +
                            " " * n +
                            " root v CDATA #FIXED \"test\">]><root/>")
      end
    end

    def test_linear_performance_tab_and_gt
      seq = [10000, 50000, 100000, 150000, 200000]
      assert_linear_performance(seq, rehearsal: 10) do |n|
        REXML::Document.new("<!DOCTYPE root [<!ATTLIST " +
                            "\t" * n +
                            "root value CDATA \"" +
                            ">" * n +
                            "\">]><root/>")
      end
    end
  end
end
