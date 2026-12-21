# frozen_string_literal: false

module REXMLTests
  class TestAttributes < Test::Unit::TestCase
    def setup
      @ns_a = "urn:x-test:a"
      @ns_b = "urn:x-test:b"
      @ns_default = "urn:x-test:default"
      element_string = <<-"XMLEND"
      <test xmlns="#{@ns_default}"
            xmlns:a="#{@ns_a}"
            xmlns:b="#{@ns_b}"
            a = "1"
            b = '2'
            a:c = "3"
            a:d = '4'
            a:e = "5"
            b:f = "6"/>
      XMLEND
      @attributes = REXML::Document.new(element_string).root.attributes
    end

    def test_get_attribute_ns
      assert_equal("1", @attributes.get_attribute_ns("", "a").value)
      assert_equal("2", @attributes.get_attribute_ns("", "b").value)
      assert_equal("3", @attributes.get_attribute_ns(@ns_a, "c").value)
      assert_equal("4", @attributes.get_attribute_ns(@ns_a, "d").value)
      assert_equal("5", @attributes.get_attribute_ns(@ns_a, "e").value)
      assert_equal("6", @attributes.get_attribute_ns(@ns_b, "f").value)
      assert_nil(@attributes.get_attribute_ns(@ns_default, "a"))
      assert_nil(@attributes.get_attribute_ns("", "xmlns"))
    end

    def test_get_attribute_ns_with_attlist
      xml = <<~XML
        <!DOCTYPE test [
          <!ATTLIST test
            xmlns:a CDATA "urn:dtd:a"
            a:x CDATA "dtd-x"
            a:y CDATA "dtd-y">
        ]>
        <test xmlns:a="urn:own:a" a:x="own-x"/>
      XML
      attrs = REXML::Document.new(xml).root.attributes
      assert_equal("own-x", attrs.get_attribute_ns("urn:own:a", "x").value)
      assert_equal("dtd-y", attrs.get_attribute_ns("urn:own:a", "y").value)
      assert_equal({ "a" => "urn:own:a" }, attrs.namespaces)
    end

    def test_attlist_implied_attributes
      xml = <<~XML
        <!DOCTYPE root [
          <!ATTLIST a xmlns CDATA #IMPLIED x CDATA #IMPLIED>
        ]>
        <root xmlns="urn:1"><a/></root>
      XML
      a = REXML::Document.new(xml).root.elements[1]
      assert_equal("urn:1", a.namespace)
      assert_equal({ "xmlns" => "urn:1" }, a.namespaces)
      assert_nil(a.attributes["x"])
      assert_nil(a.attributes.get_attribute_ns("", "x"))
    end
  end
end
