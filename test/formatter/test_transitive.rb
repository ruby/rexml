# frozen_string_literal: false

require "core_assertions"

module REXMLTests
  class TransitiveFormatterTest < Test::Unit::TestCase
    include Test::Unit::CoreAssertions

    def test_available_with_rexml_document
      omit("assert_separately is fragile on JRuby") if RUBY_ENGINE == "jruby"

      # In a separate process: other tests may have loaded the formatter.
      assert_separately(["-rrexml/document"], <<~RUBY)
        document = REXML::Document.new("<a>text<b/></a>")
        output = +""
        REXML::Formatters::Transitive.new.write(document, output)
        assert_equal(document.root.to_s, REXML::Document.new(output).root.to_s)
      RUBY
    end
  end
end
