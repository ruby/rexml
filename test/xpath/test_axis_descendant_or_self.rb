# frozen_string_literal: false

module REXMLTests
  class TestXPathAxisDescendantOrSelf < Test::Unit::TestCase
    def setup
      @doc = REXML::Document.new(<<-XML)
<root><a id="1"/><b>text<!--comment--><?target content?></b></root>
      XML
    end

    data("attribute", "//@id")
    data("text", "//b/text()")
    data("comment", "//comment()")
    data("processing instruction", "//processing-instruction()")
    def test_node_without_children(xpath)
      nodes = REXML::XPath.match(@doc, xpath)
      assert_equal(1, nodes.size)
      assert_equal(nodes,
                   REXML::XPath.match(@doc, "#{xpath}/descendant-or-self::node()"))
      assert_equal(nodes,
                   REXML::XPath.match(@doc, "#{xpath}/descendant-or-self::node()[1]"))
      assert_equal([],
                   REXML::XPath.match(@doc, "#{xpath}/descendant-or-self::*"))
      assert_equal([],
                   REXML::XPath.match(@doc, "#{xpath}/descendant::node()"))
    end

    def test_abbreviated
      a = @doc.root.elements["a"]
      b = @doc.root.elements["b"]
      assert_equal([a], REXML::XPath.match(@doc, "//@id//.."))
      assert_equal([b], REXML::XPath.match(@doc, "//comment()//parent::b"))
      assert_equal([b.texts.first], REXML::XPath.match(@doc, "//text()//."))
    end
  end
end
