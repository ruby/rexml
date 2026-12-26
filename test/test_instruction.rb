module REXMLTests
  class InstructionTest < Test::Unit::TestCase
    def test_target_nil
      error = assert_raise(ArgumentError) do
        REXML::Instruction.new(nil)
      end
      assert_equal("processing instruction target must be String or " +
                   "REXML::Instruction: <nil>",
                   error.message)
    end

    def test_content_frozen
      content = " href='style.xsl' ".freeze
      instruction = REXML::Instruction.new("xml-stylesheet", content)
      assert_equal("href='style.xsl'", instruction.content)
    end
  end
end
