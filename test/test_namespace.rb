# frozen_string_literal: false
require "core_assertions"

module REXMLTests
  class TestNamespace < Test::Unit::TestCase
    include Test::Unit::CoreAssertions
    include Helper::Fixture
    include REXML

    def setup
      @xsa_source = <<-EOL
        <?xml version="1.0"?>
        <?xsl stylesheet="blah.xsl"?>
        <!-- The first line tests the XMLDecl, the second tests PI.
        The next line tests DocType. This line tests comments. -->
        <!DOCTYPE xsa PUBLIC
          "-//LM Garshol//DTD XML Software Autoupdate 1.0//EN//XML"
          "http://www.garshol.priv.no/download/xsa/xsa.dtd">

        <xsa>
          <vendor id="blah">
            <name>Lars Marius Garshol</name>
            <email>larsga@garshol.priv.no</email>
            <url>http://www.stud.ifi.uio.no/~lmariusg/</url>
          </vendor>
        </xsa>
      EOL
    end

    def test_xml_namespace
      xml = <<-XML
<?xml version="1.0" encoding="UTF-8"?>
<root xmlns:xml="http://www.w3.org/XML/1998/namespace" />
XML
      document = Document.new(xml)
      assert_equal("http://www.w3.org/XML/1998/namespace",
                   document.root.namespace("xml"))
    end

    def test_deep_element_namespace_linear
      omit('Recursion too deep on JRuby') if RUBY_ENGINE == "jruby"

      max_depth = 3000
      xml = <<~XML
        <root xmlns="one">#{'<a>' * max_depth + '</a>' * max_depth}</root>
      XML
      doc = Document.new(xml)
      prepare_element = ->(depth) do
        node = doc.root
        depth.times { node = node.first }
        node || raise
      end

      assert_linear_performance([30, 100, 300, 1000, 3000], rehearsal: 10) do |depth|
        elem = prepare_element.call(depth)
        elem.namespace
      end
    end

    def test_namespace_shadowing_and_attlist
      xml = <<~XML
        <!DOCTYPE root [
          <!ATTLIST root xmlns:d CDATA "urn:dtd">
          <!ATTLIST p:a xmlns:d CDATA "urn:dtd-a">
        ]>
        <root xmlns="urn:default" xmlns:p="urn:p0">
          <p:a xmlns="" xmlns:p="urn:p1">
            <b/>
            <p:c/>
            <d:e/>
          </p:a>
          <p:f/>
        </root>
      XML
      doc = Document.new(xml)
      root = doc.root
      a = root.elements[1]
      b = a.elements[1]
      c = a.elements[2]
      e = a.elements[3]
      f = root.elements[2]

      assert_equal("urn:default", root.namespace)
      assert_equal("urn:p1", a.namespace)
      assert_equal("", b.namespace)
      assert_equal("urn:p1", c.namespace)
      assert_equal("urn:dtd-a", e.namespace)
      assert_equal("urn:p0", f.namespace)
      assert_equal("urn:dtd", f.namespace("d"))
      assert_equal({ "xmlns" => "", "p" => "urn:p1", "d" => "urn:dtd-a" }, b.namespaces)
      assert_equal({ "xmlns" => "urn:default", "p" => "urn:p0", "d" => "urn:dtd" }, f.namespaces)
    end
  end
end
