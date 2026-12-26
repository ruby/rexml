# frozen_string_literal: false
require "test/unit/testcase"

require "rexml/document"

# TODO: Split me
module REXMLTests
  class FunctionsTester < Test::Unit::TestCase
    include REXML

    def setup
      super
      REXML::Functions.context = nil
    end

    def test_available_functions
      expected_functions = %w[
        boolean ceiling concat contains count false floor id lang last local-name
        name namespace-uri normalize-space not number position round starts-with
        string string-length substring substring-after substring-before sum translate true
      ]
      assert_equal expected_functions, REXML::FunctionsClass::AVAILABLE_FUNCTIONS.to_a.sort
      expected_functions.each do |name|
        assert do
          REXML::FunctionsClass.method_defined?(name.tr('-', '_'))
        end
      end
    end

    def test_functions
      # trivial text() test
      # confuse-a-function
      source = "<a>more <b id='1'/><b id='2'>dumb</b><b id='3'/><c/> text</a>"
      doc = Document.new source
      res = ""
      XPath::each(doc.root, "text()") {|val| res << val.to_s}
      assert_equal "more  text", res

      res = XPath::first(doc.root, "b[last()]")
      assert_equal '3', res.attributes['id']
      res = XPath::first(doc.root, "b[position()=2]")
      assert_equal '2', res.attributes['id']
      res = XPath::first(doc.root, "*[name()='c']")
      assert_equal "c", res.name
    end

    # Contributed by Mike Stok
    def test_starts_with
      source = <<-EOF
        <foo>
        <a href="mailto:a@b.c">a@b.c</a>
        <a href="http://www.foo.com">http://www.foo.com</a>
        </foo>
      EOF
      doc = Document.new source
      mailtos = doc.elements.to_a("//a[starts-with(@href, 'mailto:')]")
      assert_equal 1, mailtos.size
      assert_equal "mailto:a@b.c", mailtos[0].attributes['href']

      ailtos = doc.elements.to_a("//a[starts-with(@href, 'ailto:')]")
      assert_equal 0, ailtos.size
    end

    def test_string_length
      doc = Document.new <<-EOF
        <AAA>
        <Q/>
        <SSSS/>
        <BB/>
        <CCC/>
        <DDDDDDDD/>
        <EEEE/>
        </AAA>
      EOF
      assert doc, "create doc"

      set = doc.elements.to_a("//*[string-length(name()) = 3]")
      assert_equal 2, set.size, "nodes with names length = 3"

      set = doc.elements.to_a("//*[string-length(name()) < 3]")
      assert_equal 2, set.size, "nodes with names length < 3"

      set = doc.elements.to_a("//*[string-length(name()) > 3]")
      assert_equal 3, set.size, "nodes with names length > 3"
    end

    def test_string_length_without_argument
      doc = Document.new("<root><item>123</item><item>1234</item><item>12345</item></root>")
      set = doc.elements.to_a("//item[string-length()=4]")
      assert_equal ["1234"], set.collect(&:text)
    end

    # Test provided by Mike Stok
    def test_contains
      source = <<-EOF
        <foo>
        <a href="mailto:a@b.c">a@b.c</a>
        <a href="http://www.foo.com">http://www.foo.com</a>
        </foo>
      EOF
      doc = Document.new source

      [['o', 2], ['foo', 1], ['bar', 0]].each { |test|
        search, expected = test
        set = doc.elements.to_a("//a[contains(@href, '#{search}')]")
        assert_equal expected, set.size
      }
    end

    # Mike Stok and Sean Russell
    def test_substring
      # examples from http://www.w3.org/TR/xpath#function-substring
      doc = Document.new('<test string="12345" />')

      #puts XPath.first(d, 'node()[0 + 1]')
      #d = Document.new("<a b='1'/>")
      #puts XPath.first(d, 'a[0 mod 0]')
      [ [1.5, 2.6, '234'],
        [0, 3, '12'],
        [0, '0 div 0', ''],
        [1, '0 div 0', ''],
        ['-42', '1 div 0', '12345'],
                          ['-1 div 0', '1 div 0', '']
      ].each { |start, length, expected|
        set = doc.elements.to_a("//test[substring(@string, #{start}, #{length}) = '#{expected}']")
        assert_equal 1, set.size, "#{start}, #{length}, '#{expected}'"
      }
    end

    def test_substring_angrez
      testString = REXML::Functions::substring_after("helloworld","hello")
      assert_equal( 'world', testString )
      testString = REXML::Functions::substring_after("helloworld","hel.o")
      assert_equal( '', testString )
    end

    def test_translate
      source = <<-EOF
      <doc>
      <case name='w3c one' result='BAr' />        <!-- w3c -->
      <case name='w3c two' result='AAA' />        <!-- w3c -->
      <case name='alchemy' result="gold" />   <!-- mike -->
      <case name='vbxml one' result='A Space Odyssey' />
      <case name='vbxml two' result='AbCdEf' />
      </doc>
      EOF

      doc = Document.new(source)

      [ ['bar', 'abc', 'ABC', 'w3c one'],
        ['--aaa--','abc-','ABC', 'w3c two'],
        ['lead', 'dear language', 'doll groover', 'alchemy'],
        ['A Space Odissei', 'i', 'y', 'vbxml one'],
        ['abcdefg', 'aceg', 'ACE', 'vbxml two'],
      ].each { |arg1, arg2, arg3, name|
        translate = "translate('#{arg1}', '#{arg2}', '#{arg3}')"
        set = doc.elements.to_a("//case[@result = #{translate}]")
        assert_equal 1, set.size, translate
        assert_equal name, set[0].attributes['name']
      }
    end

    def test_name
      d = REXML::Document.new("<a xmlns:x='foo'><b/><x:b/></a>")
      assert_equal 1, d.root.elements.to_a('*[name() = "b"]').size
      assert_equal 1, d.elements.to_a('//*[name() = "x:b"]').size
    end

    def test_local_name
      d = REXML::Document.new("<a xmlns:x='foo'><b/><x:b/></a>")
      assert_equal 2, d.root.elements.to_a('*[local_name() = "b"]').size
      assert_equal 2, d.elements.to_a('//*[local_name() = "b"]').size
    end

    def test_name_processing_instruction
      doc = REXML::Document.new("<root><?target content?></root>")
      assert_equal("target", REXML::XPath.first(doc, "name(//processing-instruction())"))
      assert_equal("target", REXML::XPath.first(doc, "local-name(//processing-instruction())"))
      assert_equal("", REXML::XPath.first(doc, "namespace-uri(//processing-instruction())"))
      assert_equal([doc.root.children.first],
                   REXML::XPath.match(doc, "//processing-instruction()[name() = 'target']"))
      assert_equal([doc.root.children.first],
                   REXML::XPath.match(doc, "//processing-instruction()[local-name() = 'target']"))
    end

    def test_substring2
      doc = Document.new('<test string="12345" />')
      assert_equal(1,doc.elements.to_a("//test[substring(@string,2)='2345']").size)
    end

    def test_substring_start_before_first_character
      doc = Document.new("<a/>")
      assert_equal("12345", XPath.first(doc, "substring('12345', 0)"))
      assert_equal("12345", XPath.first(doc, "substring('12345', -1)"))
      assert_equal("12345", XPath.first(doc, "substring('12345', -0.5)"))
      assert_equal("12345", XPath.first(doc, "substring('12345', -1 div 0)"))
      assert_equal("1", XPath.first(doc, "substring('12345', -0.5, 1.5)"))
      assert_equal("", XPath.first(doc, "substring('12345', -1, 1)"))
      assert_equal("", XPath.first(doc, "substring('12345', 6)"))
    end

    # Submitted by Kouhei
    def test_floor_ceiling_round
      source = "<a><b id='1'/><b id='2'/><b id='3'/></a>"
      doc = REXML::Document.new(source)

      id_1 = doc.elements["/a/b[@id='1']"]
      id_2 = doc.elements["/a/b[@id='2']"]
      id_3 = doc.elements["/a/b[@id='3']"]

      good = {
        "floor" => [[], [id_1], [id_2], [id_3]],
        "ceiling" => [[id_1], [id_2], [id_3], []],
        "round" => [[id_1], [id_2], [id_3], []]
      }
      good.each do |key, value|
        (0..3).each do |i|
          xpath = "//b[number(@id) = #{key}(#{i+0.5})]"
          assert_equal(value[i], REXML::XPath.match(doc, xpath))
        end
      end

      good["round"] = [[], [id_1], [id_2], [id_3]]
      good.each do |key, value|
        (0..3).each do |i|
          xpath = "//b[number(@id) = #{key}(#{i+0.4})]"
          assert_equal(value[i], REXML::XPath.match(doc, xpath))
        end
      end
    end

    def test_round_half_toward_positive_infinity
      doc = REXML::Document.new("<a/>")
      assert_equal("3", REXML::XPath.first(doc, "string(round(2.5))"))
      assert_equal("-2", REXML::XPath.first(doc, "string(round(-2.5))"))
      assert_equal("0", REXML::XPath.first(doc, "string(round(-0.5))"))
      assert_equal("-Infinity", REXML::XPath.first(doc, "string(1 div round(-0.5))"))
      assert_equal("-Infinity", REXML::XPath.first(doc, "string(1 div round(-0.4))"))
      assert_equal("1", REXML::XPath.first(doc, "string(round(0.5))"))
      assert_equal("0", REXML::XPath.first(doc, "string(round(0.49999999999999994))"))
    end

    def test_floor_ceiling_not_finite
      doc = REXML::Document.new("<a/>")
      assert_equal([
                     "NaN", "Infinity", "-Infinity",
                     "NaN", "Infinity", "-Infinity",
                   ],
                   [
                     REXML::XPath.first(doc, "string(floor('x'))"),
                     REXML::XPath.first(doc, "string(floor(1 div 0))"),
                     REXML::XPath.first(doc, "string(floor(-1 div 0))"),
                     REXML::XPath.first(doc, "string(ceiling('x'))"),
                     REXML::XPath.first(doc, "string(ceiling(1 div 0))"),
                     REXML::XPath.first(doc, "string(ceiling(-1 div 0))"),
                   ])
    end

    def test_string_infinity
      doc = REXML::Document.new("<a/>")
      assert_equal(["Infinity", "-Infinity"],
                   [
                     REXML::XPath.first(doc, "string(1 div 0)"),
                     REXML::XPath.first(doc, "string(-1 div 0)"),
                   ])
    end

    def test_string_small_float
      doc = REXML::Document.new("<a/>")
      assert_equal("0.00001", REXML::XPath.first(doc, "string(0.00001)"))
      assert_equal("-0.00001", REXML::XPath.first(doc, "string(-0.00001)"))
      assert_equal("0.0000123", REXML::XPath.first(doc, "string(0.0000123)"))
      assert_equal("0.0000000001", REXML::XPath.first(doc, "string(1 div 10000000000)"))
      assert_equal(0.00001, REXML::XPath.first(doc, "number(string(0.00001))"))
    end

    def test_string_with_references
      doc = REXML::Document.new(<<~XML)
      <!DOCTYPE root [<!ENTITY name "REXML">]>
      <root><a>a&amp;b&lt;c</a><b>&#65;&#x42;</b><c>I like &name;</c></root>
      XML
      assert_equal("a&b<c", REXML::XPath.first(doc, "string(/root/a)"))
      assert_equal("a&b<c", REXML::XPath.first(doc, "string(/root/a/text())"))
      assert_equal(5, REXML::XPath.first(doc, "string-length(/root/a)"))
      assert_equal("AB", REXML::XPath.first(doc, "string(/root/b)"))
      assert_equal("I like REXML", REXML::XPath.first(doc, "string(/root/c)"))
      assert_equal([doc.root.elements["a"]],
                   REXML::XPath.match(doc, "/root/a[. = 'a&b<c']"))
    end

    # Submitted by Kou
    def test_lang
      d = Document.new(<<-XML)
      <a xml:lang="en">
      <b xml:lang="ja">
      <c xml:lang="fr"/>
      <d/>
      <e xml:lang="ja-JP"/>
      <f xml:lang="en-US"/>
      </b>
      </a>
      XML

      assert_equal(1, d.elements.to_a("//*[lang('fr')]").size)
      assert_equal(3, d.elements.to_a("//*[lang('ja')]").size)
      assert_equal(2, d.elements.to_a("//*[lang('en')]").size)
      assert_equal(1, d.elements.to_a("//*[lang('en-us')]").size)

      d = Document.new(<<-XML)
      <root>
      <para xml:lang="en"/>
      <div xml:lang="en"><para/></div>
      <para xml:lang="EN"/>
      <para xml:lang="en-us"/>
      </root>
      XML

      assert_equal(5, d.elements.to_a("//*[lang('en')]").size)
    end

    def test_lang_on_attribute
      doc = Document.new(<<-XML)
      <root xml:lang="en">
        <item title="Hello"/>
        <item title="Bonjour" xml:lang="fr"/>
      </root>
      XML

      assert_equal(["Hello"], XPath.match(doc, "//@title[lang('en')]").collect(&:value))
      assert_equal(["Bonjour"], XPath.match(doc, "//@title[lang('fr')]").collect(&:value))
    end

    def test_lang_prefix_is_not_sublanguage
      d = Document.new(<<-XML)
      <root>
      <para xml:lang="en"/>
      <para xml:lang="eng"/>
      <para xml:lang="en-GB"/>
      </root>
      XML

      assert_equal(["en", "en-GB"],
                   d.elements.to_a("//para[lang('en')]").collect {|e| e.attributes["xml:lang"]})
      assert_equal([],
                   d.elements.to_a("//para[lang('e')]").collect {|e| e.attributes["xml:lang"]})
    end

    def test_ticket_60
      document = REXML::Document.new("<a><b>A</b><b>1</b></a>")
      assert_equal( "A", REXML::XPath.first(document, '//b[.="A"]').text )
      assert_equal( "1", REXML::XPath.first(document, '//b[.="1"]').text )
    end

    def test_normalize_space
      source = "<a><!--COMMENT A--><b><!-- COMMENT A --></b></a>"
      doc = REXML::Document.new(source)
      predicate = "string(.)=normalize_space('\nCOMMENT    \n A \n\n ')"
      m = REXML::XPath.match(doc, "//comment()[#{predicate}]")
      assert_equal( [REXML::Comment.new("COMMENT A")], m )
    end

    def test_normalize_space_strings
      source = <<-XML
<a><b>breakfast     boosts\t\t
 
concentration   </b><c>
Coffee beans
 aroma



</c><d>        Dessert
 \t\t    after    dinner</d></a>
      XML
      doc = REXML::Document.new(source)
      # First node should be used for normalize-space, and the rest should be ignored.
      assert_equal(["breakfast boosts concentration"], REXML::XPath.match(doc, "normalize-space(//text())"))
      assert_equal(["Coffee beans aroma"], REXML::XPath.match(doc, "normalize-space(//c/text())"))
      assert_equal(["Dessert after dinner"], REXML::XPath.match(doc, "normalize-space(//d/text())"))
    end

    def test_normalize_space_without_argument
      source = "<root><item> foo </item><item> bar </item><item> baz </item></root>"
      doc = REXML::Document.new(source)
      match = REXML::XPath.match(doc, "//item[normalize-space()='bar']")
      assert_equal([" bar "], match.map(&:text))
    end

    def test_string_nil_without_context
      doc = REXML::Document.new(<<~XML)
      <?xml version="1.0" encoding="UTF-8"?>
      <root>
      <foo bar="baz"/>
      <foo bar=""/>
      </root>
      XML

      assert_equal([doc.root.elements[2]],
                   REXML::XPath.match(doc,
                                      "//foo[@bar=$n]",
                                      nil,
                                      {"n" => nil}))
    end

    def test_unregistered_method
      doc = Document.new("<root/>")
      assert_raise(ParseException) { XPath::first(doc.root, "to_s()") }
    end

    def test_misspelled_function
      doc = Document.new("<root><foo/></root>")
      [
        ["//foo[positoin()=1]", "positoin"],
        ["//nope[positoin()=1]", "positoin"],
        ["//foo[true() or positoin()=1]", "positoin"],
        ["concat(nope(1), 'x')", "nope"],
        ["count(//foo[nope(1, 'x')])", "nope"],
        ["//foo[mytext()]", "mytext"],
        ["//foo[subnode()]", "subnode"],
        ["//foo[re:test(., '6')]", "re:test"],
        ["//*[re:test()]", "re:test"],
        ["//foo[positoin ()=1]", "positoin"],
      ].each do |path, name|
        error = assert_raise(ParseException, path) do
          XPath::match(doc, path)
        end
        assert_equal("Unknown XPath function: <#{name}>: <#{path}>",
                     error.message)
      end
    end

    def test_number_followed_by_call_syntax
      doc = Document.new("<root><foo/></root>")
      [
        "//foo[1e5()]",
        "concat(1(), 'x')",
        "concat(1.5(), 'x')",
        "(42())",
        "//foo[2string-length(.)]",
        "//foo[@bar=2starts-with(., 'x')]",
        "//foo[1e5-floor(3)]",
      ].each do |path|
        assert_raise(ParseException, path) do
          XPath::match(doc, path)
        end
      end
    end

    def test_unknown_function_in_parsed_path
      doc = Document.new("<root/>")
      path_stack = Parsers::XPathParser.new.parse("nope()")
      error = assert_raise(ParseException) do
        XPathParser.new.match(path_stack, doc)
      end
      assert_equal("Unknown XPath function: <nope>", error.message)
    end

    def test_symbol_function_name_in_parsed_path
      doc = Document.new("<root/>")
      assert_equal([true], XPathParser.new(strict: true).match([:function, :true, []], doc))
    end

    def test_position_function_followed_by_step_in_predicate
      doc = Document.new("<r><v>1</v><v>2</v><v>3</v></r>")
      [
        "//v[last()[1]]",
        "//v[last()/foo]",
        "//v[position()[1] = 2]",
        "//v[position() = last()[1]]",
        "//v[position() < last()[1]]",
      ].each do |path|
        assert_equal([], XPath.match(doc, path), path)
      end
    end

    def test_symbol_position_function_in_parsed_predicate
      doc = Document.new("<r><v>1</v><v>2</v><v>3</v></r>")
      [
        [[:eq, [:function, :position, []], [:literal, 2]], ["2"]],
        [[:function, :last, []], ["3"]],
        [[:eq, [:function, :count, [[:self, :node]]], [:function, :position, []]], ["1"]],
      ].each do |predicate, expected|
        path_stack = [:document, :descendant_or_self, :node,
                      :child, :qname, "", "v", :predicate, predicate]
        assert_equal(expected,
                     XPathParser.new.match(path_stack, doc).map(&:text),
                     predicate.inspect)
      end
    end

    def test_underscored_function_name_in_strict_mode
      doc = Document.new("<root/>")
      assert_equal(["root"], XPath::match(doc, "local_name(*)"))
      assert_equal(["root"], XPath::match(doc, "local-name(*)", nil, {}, strict: true))
      assert_raise(ParseException) do
        XPath::match(doc, "local_name(*)", nil, {}, strict: true)
      end
    end

    def test_nonexistent_function
      assert_raise(ArgumentError) { Functions.call('nonexistent', args: []) }
      assert_raise(ArgumentError) { Functions.call('string_length', args: ['abc']) }
      assert_empty(Functions.call('string_length', args: ['abc'], fallback: []))
      assert_equal(false, Functions.call('nonexistent', args: [], fallback: false))
      assert_equal(3, Functions.call(:'string-length', args: ['abc']))

      doc = Document.new("<root><nonexistent/></root>")
      assert_raise(ParseException) { XPath::first(doc.root, "nonexistent()") }
      assert_raise(ParseException) { XPath::match(doc.root, "nonexistent()") }
      assert_raise(ParseException) { XPath::match(doc, "42()/*") }
      assert_equal(3, Functions.send('string_length', 'abc'))
      assert_equal(3, Functions.send(:string_length, 'abc'))
      assert_empty(Functions.send(:nonexistent))
    end
  end
end
