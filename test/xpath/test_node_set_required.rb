# frozen_string_literal: false

require "test-unit"
require "rexml/document"
require "rexml/xpath"

module REXMLTests
  class TestXPathNodeSetRequired < Test::Unit::TestCase
    include REXML

    def setup
      @doc = Document.new('<a id="a"><b>3</b><b>4</b></a>')
    end

    def test_function_argument_must_be_a_node_set
      assert_type_error("local-name() expected a node-set, got a number") do
        XPath.match(@doc, "local-name(1)")
      end
      assert_type_error("sum() expected a node-set, got a string") do
        XPath.match(@doc, 'sum("string")')
      end
      assert_type_error("count() expected a node-set, got a boolean") do
        XPath.match(@doc, "count(1 < 2)")
      end
      assert_type_error("name() expected a node-set, got a number") do
        XPath.match(@doc, "name(1)")
      end
      assert_type_error("namespace-uri() expected a node-set, got a string") do
        XPath.match(@doc, 'namespace-uri("x")')
      end
    end

    def test_step_after_a_non_node_set
      [
        "string(a/b)[1]",
        "string(a/b)/c",
        '"string"[1]',
        "42/path",
        "-number(a)[1]",
        "-number(a)/b",
        "(1)[1]",
        "(1)/a",
      ].each do |xpath|
        assert_type_error("expected a node-set", xpath) do
          XPath.match(@doc, xpath)
        end
      end
    end

    def test_variable_step_follows_the_value_type
      assert_type_error("expected a node-set, got a string") do
        XPath.match(@doc, "$x[1]", {}, { "x" => "hello" })
      end
      assert_type_error("expected a node-set, got a string") do
        XPath.match(@doc, "$x/a", {}, { "x" => "hello" })
      end
      node = @doc.root
      assert_equal([node], XPath.match(@doc, "$n[1]", {}, { "n" => node }))
      assert_equal(node.elements.to_a("b"),
                   XPath.match(@doc, "$n/b", {}, { "n" => node }))
    end

    def test_node_set_values_still_evaluate
      assert_equal(["a"], XPath.match(@doc.root, "local-name()"))
      assert_equal([2], XPath.match(@doc.root, "count(b)"))
      assert_equal([7], XPath.match(@doc.root, "sum(b)"))
      assert_equal([], XPath.match(@doc, 'id("a")[1]'))
      assert_equal([], XPath.match(@doc, 'id("a")/b'))
      assert_equal(["3"], XPath.match(@doc.root, "string(b)"))
      assert_equal([1], XPath.match(@doc, "(1)"))
      assert_equal(["string"], XPath.match(@doc, '"string"'))
    end

    def assert_type_error(message, label = nil)
      error = assert_raise(TypeError) { yield }
      assert_include(error.message, message, label)
    end
  end
end
