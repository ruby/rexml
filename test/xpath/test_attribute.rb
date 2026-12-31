# frozen_string_literal: false

module REXMLTests
  class TestXPathAttribute < Test::Unit::TestCase
    def setup
      @xml = <<-XML
<?xml version="1.0" encoding="UTF-8"?>
<root xmlns="http://example.com/">
  <child name="one">child1</child>
  <child name="two">child2</child>
  <child name="three">child3</child>
</root>
      XML
      @document = REXML::Document.new(@xml)
    end

    def test_elements
      root = @document.elements["root"]
      second_child = root.elements["child[@name='two']"]
      assert_equal("child2", second_child.text)
    end

    def test_xpath_each
      children = REXML::XPath.each(@document, "/root/child[@name='two']")
      assert_equal(["child2"], children.collect(&:text))
    end

    def test_predefined_xml_namespace
      doc = REXML::Document.new('<r lang="other" xml:lang="en"/>')
      uri = "http://www.w3.org/XML/1998/namespace"
      attribute = doc.root.attributes.get_attribute("xml:lang")

      assert_equal([attribute], REXML::XPath.match(doc, "//@xml:*", "xml" => uri))
      assert_equal([attribute], REXML::XPath.match(doc, "//@xml:*"))
      assert_equal([attribute], REXML::XPath.match(doc, "//@x:lang", "x" => uri))
      assert_equal([attribute], REXML::XPath.match(doc, "//@xml:lang", {}))
      assert_equal([uri], REXML::XPath.match(doc, "namespace-uri(//@xml:lang)"))
    end

    def test_namespace_declaration
      doc = REXML::Document.new(<<-XML)
<root xmlns="http://example.com/" xmlns:x="http://example.com/x">
  <child xmlns:y="http://example.com/y" name="one" x:id="1"/>
</root>
      XML
      root = doc.root
      child = root.elements[1]
      attributes = [
        root.attributes.get_attribute("xmlns"),
        root.attributes.get_attribute("xmlns:x"),
        child.attributes.get_attribute("xmlns:y"),
        child.attributes.get_attribute("name"),
        child.attributes.get_attribute("x:id"),
      ]

      assert_equal(attributes, REXML::XPath.match(doc, "//@*"))
      assert_equal(attributes, REXML::XPath.match(doc, "//attribute::node()"))
      assert_equal([5], REXML::XPath.match(doc, "count(//@*)"))
      assert_equal([root, child], REXML::XPath.match(doc, "//*[@*]"))
      assert_equal([], REXML::XPath.match(doc, "//*[not(@*)]"))
      assert_equal([attributes[0]], REXML::XPath.match(doc, "//@xmlns"))
    end

    def test_namespace_declaration_in_strict_mode
      doc = REXML::Document.new(<<-XML)
<root xmlns="http://example.com/" xmlns:x="http://example.com/x">
  <child xmlns:y="http://example.com/y" name="one" x:id="1"/>
</root>
      XML
      root = doc.root
      child = root.elements[1]
      attributes = [
        child.attributes.get_attribute("name"),
        child.attributes.get_attribute("x:id"),
      ]

      assert_equal(attributes, REXML::XPath.match(doc, "//@*", nil, {}, strict: true))
      assert_equal(attributes, REXML::XPath.match(doc, "//attribute::node()", nil, {}, strict: true))
      assert_equal([2], REXML::XPath.match(doc, "count(//@*)", nil, {}, strict: true))
      assert_equal([child], REXML::XPath.match(doc, "//*[@*]", nil, {}, strict: true))
      assert_equal([root], REXML::XPath.match(doc, "//*[not(@*)]", nil, {}, strict: true))
      assert_equal([], REXML::XPath.match(doc, "//@xmlns", nil, {}, strict: true))
    end

    def match_attributes(xml, xpath, namespaces=nil, **options)
      doc = REXML::Document.new(xml)
      REXML::XPath.match(doc, xpath, namespaces, {}, **options).map(&:to_string)
    end

    def test_unprefixed_name_does_not_match_prefixed_namespace_declaration
      xml = '<a xmlns:hoge="urn:hoge"/>'
      assert_equal([], match_attributes(xml, "//@hoge"))
      assert_equal([], match_attributes(xml, "//@hoge", {}))
      assert_equal([], REXML::XPath.match(REXML::Document.new(xml), "//*[@hoge]"))

      xml = '<a xmlns:hoge="urn:hoge" xmlns:p="urn:p" hoge="plain" p:hoge="prefixed"/>'
      assert_equal(["hoge='plain'"], match_attributes(xml, "//@hoge"))
      assert_equal(["hoge='plain'"], match_attributes(xml, "//@hoge", {}))
    end

    def test_xmlns_matches_only_default_namespace_declaration
      xml = '<a xmlns="urn:default" xmlns:hoge="urn:hoge" hoge="plain"/>'
      assert_equal(["xmlns='urn:default'"], match_attributes(xml, "//@xmlns"))
      assert_equal(["xmlns='urn:default'"], match_attributes(xml, "//@xmlns", {}))
      assert_equal([], match_attributes(xml, "//@xmlns:xmlns"))
      assert_equal([], match_attributes(xml, "//@xmlns:xmlns", {}))
    end

    data("without default namespace", '')
    data("with default namespace", 'xmlns="urn:default"')
    data("default namespace is the same as a prefixed one", 'xmlns="urn:p"')
    def test_xmlns_prefix_matches_only_prefixed_namespace_declaration(default_namespace)
      xml = "<a #{default_namespace} xmlns:hoge='urn:hoge' xmlns:p='urn:p' hoge='plain' p:hoge='prefixed'/>"
      [nil, {}, {"p" => "urn:p"}].each do |namespaces|
        assert_equal(["xmlns:hoge='urn:hoge'"], match_attributes(xml, "//@xmlns:hoge", namespaces))
        assert_equal(["xmlns:hoge='urn:hoge'", "xmlns:p='urn:p'"], match_attributes(xml, "//@xmlns:*", namespaces))
        assert_equal([], match_attributes(xml, "//@xmlns:hoge", namespaces, strict: true))
        assert_equal([], match_attributes(xml, "//@xmlns:*", namespaces, strict: true))
      end
    end

    data("without default namespace", '')
    data("with default namespace", 'xmlns="urn:default"')
    data("default namespace is the same as a prefixed one", 'xmlns="urn:p"')
    def test_xmlns_prefix_bound_by_caller_is_an_ordinary_prefix(default_namespace)
      xml = "<a #{default_namespace} xmlns:hoge='urn:hoge' xmlns:p='urn:p' hoge='plain' p:hoge='prefixed'/>"
      namespaces = {"xmlns" => "urn:p"}
      [false, true].each do |strict|
        assert_equal(["p:hoge='prefixed'"], match_attributes(xml, "//@xmlns:hoge", namespaces, strict: strict))
        assert_equal(["p:hoge='prefixed'"], match_attributes(xml, "//@xmlns:*", namespaces, strict: strict))
      end
    end

    def test_prefix_of_default_namespace_uri_does_not_match_namespace_declaration
      xml = '<a xmlns="urn:p" xmlns:p="urn:p" xmlns:hoge="urn:hoge" hoge="plain" p:hoge="prefixed"/>'
      [nil, {"p" => "urn:p"}].each do |namespaces|
        assert_equal(["p:hoge='prefixed'"], match_attributes(xml, "//@p:hoge", namespaces))
        assert_equal(["p:hoge='prefixed'"], match_attributes(xml, "//@p:*", namespaces))
      end
    end

    def test_any_prefix_matches_namespace_declaration
      xml = '<a xmlns:hoge="urn:hoge" xmlns:p="urn:p" hoge="plain" p:hoge="prefixed"/>'
      assert_equal(["xmlns:hoge='urn:hoge'", "hoge='plain'", "p:hoge='prefixed'"],
                   match_attributes(xml, "//@*:hoge"))
      assert_equal(["hoge='plain'", "p:hoge='prefixed'"],
                   match_attributes(xml, "//@*:hoge", strict: true))
    end

    def test_no_namespace
      children = REXML::XPath.match(@document,
                                    "/root/child[@nothing:name='two']",
                                    "" => "http://example.com/",
                                    "nothing" => "")
      assert_equal(["child2"], children.collect(&:text))
    end

    def test_attribute_axis_with_other_axes_does_not_raise
      # Some of those are not yet supported in REXML, but at least it shouldn't raise an error
      assert_nothing_raised do
        REXML::XPath.match(@document, '//attribute::*/parent::*')
        REXML::XPath.match(@document, '//attribute::*/preceding::*')
        REXML::XPath.match(@document, '//attribute::*/following::*')
        REXML::XPath.match(@document, '//attribute::*/preceding-sibling::*')
        REXML::XPath.match(@document, '//attribute::*/following-sibling::*')
        REXML::XPath.match(@document, '//attribute::*/ancestor::*')
        REXML::XPath.match(@document, '//attribute::*/descendant::*')
        REXML::XPath.match(@document, '//attribute::*/ancestor-or-self::*')
        REXML::XPath.match(@document, '//attribute::*/descendant-or-self::*')
      end
    end
  end
end
