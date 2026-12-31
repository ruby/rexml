# frozen_string_literal: false

module REXMLTests
  class TestXPathAxisFromAttribute < Test::Unit::TestCase
    def setup
      @doc = REXML::Document.new(<<-XML)
<root><a/><b id="1" name="x"><c/></b><d/></root>
      XML
      @root = @doc.root
      @a, @b, @d = @root.elements.to_a
      @c = @b.elements["c"]
      @id = @b.attributes.get_attribute("id")
    end

    def test_ancestor
      assert_equal([@root, @b],
                   REXML::XPath.match(@doc, "//@id/ancestor::*"))
      assert_equal([@b],
                   REXML::XPath.match(@doc, "//@id/ancestor::*[1]"))
      assert_equal([@doc, @root, @b],
                   REXML::XPath.match(@id, "ancestor::node()"))
    end

    def test_ancestor_or_self
      assert_equal([@root, @b, @id],
                   REXML::XPath.match(@root, "//@id/ancestor-or-self::node()[position() < last()]"))
      assert_equal([@id],
                   REXML::XPath.match(@doc, "//@id/ancestor-or-self::node()[1]"))
    end

    def test_ancestor_or_self_document
      assert_equal([@doc],
                   REXML::XPath.match(@doc, "/ancestor-or-self::node()"))
    end

    def test_preceding
      assert_equal([@a],
                   REXML::XPath.match(@doc, "//@id/preceding::*"))
    end

    # The children of an element come after its attributes
    def test_following
      assert_equal([@c, @d],
                   REXML::XPath.match(@doc, "//@id/following::*"))
      assert_equal([@c],
                   REXML::XPath.match(@doc, "//b/@*/following::*[1]"))
      assert_equal([@d],
                   REXML::XPath.match(@doc, "//@id/following::*[2]"))
    end

    def test_sibling
      assert_equal([],
                   REXML::XPath.match(@doc, "//@id/following-sibling::node()"))
      assert_equal([],
                   REXML::XPath.match(@doc, "//@id/preceding-sibling::node()"))
    end

    def test_no_document
      element = REXML::Element.new("a")
      element.add_attribute("id", "1")
      child = element.add_element("b")
      attribute = element.attributes.get_attribute("id")
      assert_equal([element], REXML::XPath.match(attribute, "ancestor::*"))
      assert_equal([child], REXML::XPath.match(attribute, "following::*"))
      assert_equal([], REXML::XPath.match(attribute, "preceding::*"))
    end

    def test_no_element
      attribute = REXML::Attribute.new("id", "1")
      assert_equal([], REXML::XPath.match(attribute, "ancestor::*"))
      assert_equal([], REXML::XPath.match(attribute, "following::*"))
      assert_equal([], REXML::XPath.match(attribute, "preceding::*"))
    end
  end
end
