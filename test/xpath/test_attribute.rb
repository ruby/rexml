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
