# frozen_string_literal: false

require 'rexml/document'
require 'rexml/entity'
require 'rexml/source'
require 'rexml/parsers/streamparser'
require 'rexml/streamlistener'

module REXMLTests
  class EntityTester < Test::Unit::TestCase
    def test_parse_general_decl
      simple = "<!ENTITY foo 'bar'>"
      simple =~ /#{REXML::Entity::GEDECL}/
      assert $&
      assert_equal simple, $&

      REXML::Entity::ENTITYDECL =~ simple
      assert REXML::Entity::matches?(simple)
      match = REXML::Entity::ENTITYDECL.match(simple)
      assert_equal 'foo', match[1]
      assert_equal "'bar'", match[2]

      simple = '<!ENTITY Pub-Status
      "This is a pre-release of the specification.">'
      assert REXML::Entity::matches?(simple)
      match = REXML::Entity::ENTITYDECL.match(simple)
      assert_equal 'Pub-Status', match[1]
      assert_equal '"This is a pre-release of the specification."', match[2]

      txt = '"This is a
      pre-release of <the> specification."'
      simple = "<!ENTITY     Pub-Status
      #{txt}>"
      assert REXML::Entity::matches?(simple)
      match = REXML::Entity::ENTITYDECL.match(simple)
      assert_equal 'Pub-Status', match[1]
      assert_equal txt, match[2]
    end

    def test_parse_external_decl
      zero = '<!ENTITY open-hatch SYSTEM "http://www.textuality.com/boilerplate/OpenHatch.xml" >'
      one = '<!ENTITY open-hatch
                SYSTEM "http://www.textuality.com/boilerplate/OpenHatch.xml">'
      two = '<!ENTITY open-hatch
                PUBLIC "-//Textuality//TEXT Standard open-hatch boilerplate//EN"
                "http://www.textuality.com/boilerplate/OpenHatch.xml">'
      three = '<!ENTITY hatch-pic
                SYSTEM "../grafix/OpenHatch.gif"
                NDATA gif >'
      assert REXML::Entity::matches?(zero)
      assert REXML::Entity::matches?(one)
      assert REXML::Entity::matches?(two)
      assert REXML::Entity::matches?(three)
    end

    def test_parse_entity
      one = %q{<!ENTITY % YN '"Yes"'>}
      two = %q{<!ENTITY WhatHeSaid "He said %YN;">}
      assert REXML::Entity::matches?(one)
      assert REXML::Entity::matches?(two)
    end

    def test_constructor
      one = [ %q{<!ENTITY % YN '"Yes"'>},
        %q{<!ENTITY WhatHeSaid 'He said "Yes"'>},
        '<!ENTITY open-hatch
                SYSTEM "http://www.textuality.com/boilerplate/OpenHatch.xml">',
        '<!ENTITY open-hatch2
                PUBLIC "-//Textuality//TEXT Standard open-hatch boilerplate//EN"
                "http://www.textuality.com/boilerplate/OpenHatch.xml">',
        '<!ENTITY hatch-pic
                SYSTEM "../grafix/OpenHatch.gif"
                NDATA gif>' ]
      source = %q{<!DOCTYPE foo [
        <!ENTITY % YN '"Yes"'>
        <!ENTITY WhatHeSaid 'He said "Yes"'>
        <!ENTITY open-hatch
                SYSTEM "http://www.textuality.com/boilerplate/OpenHatch.xml">
        <!ENTITY open-hatch2
                PUBLIC "-//Textuality//TEXT Standard open-hatch boilerplate//EN"
                "http://www.textuality.com/boilerplate/OpenHatch.xml">
        <!ENTITY hatch-pic
                SYSTEM "../grafix/OpenHatch.gif"
                NDATA gif>
      ]><foo/>}

      d = REXML::Document.new( source )
      dt = d.doctype
      c = 0
      dt.each do |child|
        if child.kind_of? REXML::Entity
          str = one[c].tr("\r\n\t", '   ').squeeze(" ")
          assert_equal str, child.to_s
          c+=1
        end
      end
    end

    def test_replace_entities
      source = "<!DOCTYPE blah [\n<!ENTITY foo \"bar\">\n]><a>&foo;</a>"
      doc = REXML::Document.new(source)
      assert_equal 'bar', doc.root.text
      out = ''
      doc.write out
      assert_equal source, out
    end

    def test_readers_with_reference
      entity = REXML::Entity.new([:entitydecl, "%", "a", "B"])
      assert_equal([
                     '<!ENTITY % a "B">',
                     "a",
                     "B",
                     "B",
                     "B",
                   ],
                   [
                     entity.to_s,
                     entity.name,
                     entity.value,
                     entity.normalized,
                     entity.unnormalized,
                   ])
    end

    def test_readers_without_reference
      entity = REXML::Entity.new([:entitydecl, "a", "&b;"])
      assert_equal([
                     '<!ENTITY a "&b;">',
                     "a",
                     "&b;",
                     "&b;",
                     "&b;",
                   ],
                   [
                     entity.to_s,
                     entity.name,
                     entity.value,
                     entity.normalized,
                     entity.unnormalized,
                   ])
    end

    def test_readers_with_nested_references
      doctype = REXML::DocType.new('root')
      doctype.add(REXML::Entity.new([:entitydecl, "a", "&b;"]))
      doctype.add(REXML::Entity.new([:entitydecl, "b", "X"]))
      assert_equal([
                     "a",
                     "&b;",
                     "&b;",
                     "X",
                     "b",
                     "X",
                     "X",
                     "X",
                  ],
                   [
                     doctype.entities["a"].name,
                     doctype.entities["a"].value,
                     doctype.entities["a"].normalized,
                     doctype.entities["a"].unnormalized,
                     doctype.entities["b"].name,
                     doctype.entities["b"].value,
                     doctype.entities["b"].normalized,
                     doctype.entities["b"].unnormalized,
                   ])
    end

    def test_parameter_entity_reference_forbidden_by_internal_subset_in_parser
      source = '<!DOCTYPE root [ <!ENTITY % a "B" > <!ENTITY c "%a;" > ]><root/>'
      parser = REXML::Parsers::BaseParser.new(source)
      exception = assert_raise(REXML::ParseException) do
        while parser.has_next?
          parser.pull
        end
      end
      assert_equal(<<-DETAIL, exception.to_s)
Parameter entity references forbidden in internal subset: "%a;"
Line: 1
Position: 54
Last 80 unconsumed characters:
      DETAIL
    end

    def test_entity_string_limit
      template = '<!DOCTYPE bomb [ <!ENTITY a "^" > ]> <bomb>$</bomb>'
      len      = 5120 # 5k per entity
      template.sub!(/\^/, "B" * len)

      # 10k is OK
      entities = '&a;' * 2 # 5k entity * 2 = 10k
      xmldoc = REXML::Document.new(template.sub(/\$/, entities))
      assert_equal(len * 2, xmldoc.root.text.bytesize)

      # above 10k explodes
      entities = '&a;' * 3 # 5k entity * 2 = 15k
      xmldoc = REXML::Document.new(template.sub(/\$/, entities))
      assert_raise(RuntimeError) do
        xmldoc.root.text
      end
    end

    def test_raw
      source = '<!DOCTYPE foo [
<!ENTITY ent "replace">
]><a>replace &ent;</a>'
      doc = REXML::Document.new( source, {:raw=>:all})
      assert_equal('replace &ent;', doc.root.get_text.to_s)
      assert_equal(source, doc.to_s)
    end

    def test_lazy_evaluation
      source = '<!DOCTYPE foo [
<!ENTITY ent "replace">
]><a>replace &ent;</a>'
      doc = REXML::Document.new( source )
      assert_equal(source, doc.to_s)
      assert_equal("replace replace", doc.root.text)
      assert_equal(source, doc.to_s)
    end

    def test_internal_entity_value_containing_external_id_keyword
      source = <<~XML.chomp
        <!DOCTYPE a [
        <!ENTITY system "uses SYSTEM time">
        <!ENTITY public "my PUBLIC key">
        ]><a>&system; &public;</a>
      XML
      doc = REXML::Document.new(source)
      assert_nil(doc.doctype.entities["system"].external)
      assert_nil(doc.doctype.entities["public"].external)
      assert_equal("uses SYSTEM time my PUBLIC key", doc.root.text)
      assert_equal(source, doc.to_s)
    end

    def test_internal_entity_value_equal_to_external_id_keyword
      doc = REXML::Document.new(<<~XML)
        <!DOCTYPE a [
        <!ENTITY system "SYSTEM">
        <!ENTITY public "PUBLIC">
        <!ENTITY % parameter "PUBLIC">
        ]><a>&system; &public;</a>
      XML
      entities = doc.doctype.entities
      assert_equal("SYSTEM", entities["system"].value)
      assert_nil(entities["system"].external)
      assert_equal("PUBLIC", entities["public"].value)
      assert_nil(entities["public"].external)
      assert_equal("PUBLIC", entities["parameter"].value)
      assert_nil(entities["parameter"].external)
      assert_equal("SYSTEM PUBLIC", doc.root.text)
    end

    def test_external_entity
      doc = REXML::Document.new(<<~XML)
        <!DOCTYPE a [
        <!ENTITY system SYSTEM "system.xml">
        <!ENTITY public PUBLIC "-//EXAMPLE//TEXT public//EN" "public.xml">
        <!ENTITY % parameter SYSTEM "parameter.xml">
        ]><a/>
      XML
      entities = doc.doctype.entities
      assert_equal("SYSTEM", entities["system"].external)
      assert_equal("system.xml", entities["system"].ref)
      assert_equal("PUBLIC", entities["public"].external)
      assert_equal("public.xml", entities["public"].ref)
      assert_equal("SYSTEM", entities["parameter"].external)
      assert_equal("parameter.xml", entities["parameter"].ref)
    end

    def test_external_entity_with_percent_system_literal
      doc = REXML::Document.new(<<~XML)
        <!DOCTYPE a [
        <!ENTITY system SYSTEM "%">
        <!ENTITY public PUBLIC "-//EXAMPLE//TEXT public//EN" "%">
        ]><a/>
      XML
      entities = doc.doctype.entities
      assert_equal("SYSTEM", entities["system"].external)
      assert_equal("%", entities["system"].ref)
      assert_equal("PUBLIC", entities["public"].external)
      assert_equal("-//EXAMPLE//TEXT public//EN", entities["public"].pubid)
      assert_equal("%", entities["public"].ref)
      assert_equal(<<~XML.chomp, doc.to_s)
        <!DOCTYPE a [
        <!ENTITY system SYSTEM "%">
        <!ENTITY public PUBLIC "-//EXAMPLE//TEXT public//EN" "%">
        ]><a/>
      XML
    end

    def test_parameter_entity_with_value_equal_to_external_id_keyword
      doc = REXML::Document.new(<<~XML)
        <!DOCTYPE a [
        <!ENTITY % parameter "SYSTEM">
        <!ENTITY % external SYSTEM "%">
        ]><a/>
      XML
      entities = doc.doctype.entities
      assert_equal("SYSTEM", entities["parameter"].value)
      assert_nil(entities["parameter"].external)
      assert_equal("SYSTEM", entities["external"].external)
      assert_equal("%", entities["external"].ref)
      assert_equal(<<~XML.chomp, doc.to_s)
        <!DOCTYPE a [
        <!ENTITY % parameter "SYSTEM">
        <!ENTITY % external SYSTEM "%">
        ]><a/>
      XML
    end

    # Contributed (not only test, but bug fix!!) by Kouhei Sutou
    def test_entity_replacement
      source = %q{<!DOCTYPE foo [
      <!ENTITY % YN '"Yes"'>
      <!ENTITY WhatHeSaid 'He said "Yes"'>]>
      <a>&WhatHeSaid;</a>}

      d = REXML::Document.new( source )
      dt = d.doctype
      assert_equal( '"Yes"', dt.entities[ "YN" ].value )
      assert_equal( 'He said "Yes"', dt.entities[ "WhatHeSaid" ].value )
      assert_equal( 'He said "Yes"', d.elements[1].text )
    end

    # More unit tests from Kouhei.  I looove users who give me unit tests.
    def test_entity_insertions
      assert_equal("&amp;", REXML::Text.new("&amp;", false, nil, true).to_s)
      #assert_equal("&", REXML::Text.new("&amp;", false, false).to_s)
    end

    def test_single_pass_unnormalization # ticket 123
      assert_equal '&amp;&', REXML::Text::unnormalize('&#38;amp;&amp;')
    end

    def test_entity_direct_circular_reference
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY x "&x;">
        ]>
        <root>&x;</root>
      XML
      listener = Class.new { include REXML::StreamListener }.new
      parser = REXML::Parsers::StreamParser.new(source, listener)
      exception = assert_raise(REXML::ParseException) do
        parser.parse
      end
      assert_equal(<<-DETAIL.chomp, exception.to_s)
Detected an entity reference loop: x
Line: 4
Position: 57
Last 80 unconsumed characters:
</root>\x20
      DETAIL
    end

    def test_entity_indirect_circular_reference
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY a "&b;">
          <!ENTITY b "&a;">
        ]>
        <root>&a;</root>
      XML
      listener = Class.new { include REXML::StreamListener }.new
      parser = REXML::Parsers::StreamParser.new(source, listener)
      exception = assert_raise(REXML::ParseException) do
        parser.parse
      end
      assert_equal(<<-DETAIL.chomp, exception.to_s)
Detected an entity reference loop: a
Line: 5
Position: 77
Last 80 unconsumed characters:
</root>\x20
      DETAIL
    end

    def test_entity_circular_reference_with_long_value
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY x "#{"&amp;" * 100}&x;">
        ]>
        <root>&x;</root>
      XML
      listener = Class.new { include REXML::StreamListener }.new
      parser = REXML::Parsers::StreamParser.new(source, listener)
      exception = assert_raise(REXML::ParseException) do
        parser.parse
      end
      assert_equal(<<-DETAIL.chomp, exception.to_s)
Detected an entity reference loop: x
Line: 4
Position: 557
Last 80 unconsumed characters:
</root>\x20
      DETAIL
    end

    def test_entity_direct_circular_reference_via_dom
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY x "&x;">
        ]>
        <root>&x;</root>
      XML
      doc = REXML::Document.new(source)
      exception = assert_raise(REXML::ParseException) do
        doc.root.text
      end
      assert_equal("Detected an entity reference loop: x", exception.to_s)
    end

    def test_entity_indirect_circular_reference_via_dom
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY a "&b;">
          <!ENTITY b "&a;">
        ]>
        <root>&a;</root>
      XML
      doc = REXML::Document.new(source)
      exception = assert_raise(REXML::ParseException) do
        doc.root.text
      end
      assert_equal("Detected an entity reference loop: a", exception.to_s)
    end

    def test_entity_unnormalized_direct_circular_reference
      source = <<~XML
        <!DOCTYPE root [
          <!ENTITY x "&x;">
        ]>
        <root/>
      XML
      doc = REXML::Document.new(source)
      entity = doc.doctype.entities["x"]
      exception = assert_raise(REXML::ParseException) do
        entity.unnormalized
      end
      assert_equal("Detected an entity reference loop: x", exception.to_s)
    end

    def test_entity_filter
      document = REXML::Document.new(<<-XML)
<!DOCTYPE root [
<!ENTITY copy "(c)">
<!ENTITY release-year "2013">
]>
<root/>
XML
      respect_whitespace = false
      parent = document.root
      raw = false
      entity_filter = ["copy"]
      assert_equal("(c) &release-year;",
                   REXML::Text.new("(c) 2013",
                                   respect_whitespace,
                                   parent,
                                   raw,
                                   entity_filter).to_s)
    end

    def test_base_parser_unnormalize
      parser = REXML::Parsers::BaseParser.new("")
      assert_equal("x&axb;", parser.unnormalize("&a.b;&axb;", {"a.b" => "x"}))
      assert_equal('prefix\`', parser.unnormalize("prefix&a;", {"a" => '\`'}))
    end

    def test_base_parser_unnormalize_limits
      entities = {"a" => "&#38;b;&#38;b;", "b" => "xxxxx"}

      parser = REXML::Parsers::BaseParser.new("")
      parser.entity_expansion_limit = 3
      assert_raise(RuntimeError.new("number of entity expansions exceeded, processing aborted.")) do
        parser.unnormalize("&a;&b;", entities)
      end

      parser = REXML::Parsers::BaseParser.new("")
      parser.entity_expansion_text_limit = 12
      assert_raise(RuntimeError.new("entity expansion has grown too large")) do
        parser.unnormalize("&a;&b;", entities)
      end
      assert_equal(3, parser.entity_expansion_count)
    end
  end
end
