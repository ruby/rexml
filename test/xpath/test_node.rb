# -*- coding: utf-8 -*-
# frozen_string_literal: false

module REXMLTests
  class TestXPathNode < Test::Unit::TestCase
    def matches(xml, xpath)
      document = REXML::Document.new(xml)
      REXML::XPath.each(document, xpath).collect(&:to_s)
    end

    class TestQName < self
      def test_ascii
        xml = <<-XML
<?xml version="1.0" encoding="UTF-8"?>
<root>
  <ascii>
    <child>child</child>
  </ascii>
</root>
        XML
        assert_equal(["<child>child</child>"],
                     matches(xml, "/root/ascii/child"))
      end

      def test_non_ascii
        xml = <<-XML
<?xml version="1.0" encoding="UTF-8"?>
<root>
  <non-àscii>
    <child>child</child>
  </non-àscii>
</root>
        XML
        assert_equal(["<child>child</child>"],
                     matches(xml, "/root/non-àscii/child"))
      end
    end

    class TestAbsolutePath < self
      def setup
        @document = REXML::Document.new(<<-XML)
<root a="1"><!--comment--><?target content?>text<child/></root>
        XML
      end

      data("attribute", "/root/@a")
      data("comment", "/root/comment()")
      data("processing instruction", "/root/processing-instruction()")
      data("text", "/root/text()")
      def test_context(xpath)
        node = REXML::XPath.first(@document, xpath)
        assert_equal([@document.root.elements["child"]],
                     REXML::XPath.match(node, "/root/child"))
      end

      def test_predicate
        assert_equal(["text"],
                     REXML::XPath.match(@document, "//text()[/root/@a = 1]").collect(&:to_s))
        assert_equal([],
                     REXML::XPath.match(@document, "//text()[/root/@a = 2]"))
      end

      def test_without_document
        text = REXML::Text.new("text")
        assert_equal([text], REXML::XPath.match(text, "/."))

        attribute = REXML::Attribute.new("a", "1")
        assert_equal([attribute], REXML::XPath.match(attribute, "/."))

        element = REXML::Element.new("root")
        element.add_text(text)
        assert_equal([element], REXML::XPath.match(text, "/."))
      end
    end
  end
end
