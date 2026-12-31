module REXMLTests
  class DefaultFormatterTest < Test::Unit::TestCase
    def format(node)
      formatter = REXML::Formatters::Default.new
      output = +""
      formatter.write(node, output)
      output
    end

    class InstructionTest < self
      def test_content_nil
        instruction = REXML::Instruction.new("target")
        assert_equal("<?target?>", format(instruction))
      end
    end

    class CDataTest < self
      def test_end_marker
        cdata = REXML::CData.new("a]]>b")
        assert_equal("<![CDATA[a]]]]><![CDATA[>b]]>", format(cdata))
      end

      def test_multiple_end_markers
        cdata = REXML::CData.new("]]>]]]>>")
        assert_equal("<![CDATA[]]]]><![CDATA[>]]]]]><![CDATA[>>]]>",
                     format(cdata))
      end

      def test_round_trip
        element = REXML::Element.new("a")
        element.add(REXML::CData.new("if (x[y[0]]>1) {}"))
        document = REXML::Document.new(format(element))
        assert_equal("if (x[y[0]]>1) {}",
                     document.root.cdatas.collect(&:value).join)
      end

      def test_value_is_not_modified
        cdata = REXML::CData.new("a]]>b")
        format(cdata)
        assert_equal("a]]>b", cdata.value)
      end
    end
  end
end
