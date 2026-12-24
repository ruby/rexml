require "test/unit"
require "core_assertions"

require "rexml/document"

module REXMLTests
  class TestParseAttributeListDeclaration < Test::Unit::TestCase
    include Test::Unit::CoreAssertions

    private def default_value(attribute_definition)
      xml = "<!DOCTYPE root [<!ATTLIST root #{attribute_definition}>]><root/>"
      REXML::Document.new(xml).root.attributes["a"]
    end

    def test_default_value
      assert_equal("value", default_value("a CDATA \"value\""))
      assert_equal("value", default_value("a CDATA 'value'"))
      assert_nil(default_value("a CDATA #IMPLIED"))
    end

    def test_default_value_fixed
      assert_equal("value", default_value("a CDATA #FIXED \"value\""))
      assert_equal("value", default_value("a CDATA #FIXED 'value'"))
    end

    def test_default_value_fixed_multiple_spaces
      assert_equal("value", default_value("a CDATA #FIXED  \"value\""))
      assert_equal("value", default_value("a CDATA #FIXED  'value'"))
    end

    def test_default_value_notation
      assert_equal("gif", default_value("a NOTATION (gif|png) \"gif\""))
      assert_nil(default_value("a NOTATION (gif|png) #IMPLIED"))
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
