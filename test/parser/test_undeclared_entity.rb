require_relative "../helper"

module REXMLTests
  class UndeclaredEntityTest < Test::Unit::TestCase
    include REXML

    def test_undeclared_reference_in_text_without_doctype
      assert_raise(ParseException) do
        Document.new("<a>&foo;</a>")
      end
    end

    def test_undeclared_reference_in_attribute_without_doctype
      assert_raise(ParseException) do
        Document.new("<a b='&foo;'/>")
      end
    end

    def test_predefined_entities_without_doctype
      doc = Document.new("<a b='&amp;&lt;&gt;&quot;&apos;'>&amp;&lt;&gt;&quot;&apos;</a>")
      assert_equal("&<>\"'", doc.root.attributes["b"])
    end

    def test_character_reference_without_doctype
      doc = Document.new("<a>&#65;</a>")
      assert_equal("A", doc.root.text)
    end

    def test_declared_entity_still_expands
      doc = Document.new("<!DOCTYPE a [<!ENTITY foo 'x'>]><a>&foo;</a>")
      assert_equal("x", doc.root.text)
    end
  end
end
