<?xml version="1.0" encoding="UTF-8"?>
<!-- IOXML Catalog — rules for the records that RELAX NG cannot express.
     Run with any XSLT 3 Schematron implementation (the build uses SchXslt2). -->
<schema xmlns="http://purl.oclc.org/dsdl/schematron" queryBinding="xslt3">
  <title>IOXML Catalog record rules</title>
  <ns prefix="r" uri="urn:markup-registry"/>
  <ns prefix="xs" uri="http://www.w3.org/2001/XMLSchema"/>
  <ns prefix="rdf" uri="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>
  <ns prefix="skos" uri="http://www.w3.org/2004/02/skos/core#"/>

  <let name="root" value="resolve-uri('../', base-uri(/))"/>
  <let name="base" value="string(doc($root || 'config.xml')/config/base-url)"/>
  <let name="concepts" value="for $v in ('functions', 'domains', 'pathways', 'unesco')
    return doc($root || 'vocab/' || $v || '.rdf')//skos:Concept/resolve-uri(@rdf:about, base-uri(.))"/>
  <let name="functions" value="doc($root || 'vocab/functions.rdf')//skos:Concept[skos:broader]/resolve-uri(@rdf:about, base-uri(.))"/>

  <pattern id="identity">
    <rule context="/r:resource">
      <let name="file" value="replace(tokenize(base-uri(.), '/')[last()], '\.xml$', '')"/>
      <assert test="@id = $base || 'entry/' || $file">The id must be "<value-of select="$base || 'entry/' || $file"/>", after the file name.</assert>
      <assert test="r:xmlRole">Every record says whether XML is its main format (xmlRole).</assert>
      <assert test="r:theme = $functions">Every record needs at least one theme from vocab/functions.rdf.</assert>
      <assert test="r:record">Every record needs a record element, with at least the date it was created.</assert>
    </rule>
  </pattern>

  <pattern id="themes">
    <rule context="r:theme">
      <assert test=". = $concepts">Unknown theme "<value-of select="."/>": it must be a concept of vocab/functions.rdf, domains.rdf or pathways.rdf, or a UNESCO Thesaurus concept listed in vocab/unesco.rdf.</assert>
    </rule>
  </pattern>

  <pattern id="links">
    <rule context="r:relatedLink[starts-with(., $base || 'entry/')] | r:conformsTo[starts-with(., $base || 'entry/')]">
      <let name="target" value="substring-after(., $base || 'entry/')"/>
      <assert test="doc-available($root || 'records/' || $target || '.xml')">Entry "<value-of select="$target"/>" does not exist in records/.</assert>
      <assert test=". != /r:resource/@id">An entry cannot point to itself.</assert>
    </rule>
    <rule context="r:license[not(*)]">
      <assert test="starts-with(., 'https://spdx.org/licenses/')">Give a licence as its SPDX IRI, for example https://spdx.org/licenses/MIT.</assert>
    </rule>
  </pattern>

  <pattern id="stewardship">
    <rule context="/r:resource[r:lifecycle or r:status = ('Deprecated', 'Withdrawn')]">
      <assert test="normalize-space(r:statusNote)">An entry that is <value-of select="(r:lifecycle, r:status)[1]"/> needs a statusNote explaining why.</assert>
    </rule>
  </pattern>

  <!-- Separate pattern: in Schematron only the first matching rule of a pattern fires. -->
  <pattern id="succession">
    <rule context="/r:resource[r:status = 'Deprecated']">
      <assert test="r:nextVersion or contains(r:statusNote, 'replaced')">A deprecated entry should say what replaced it.</assert>
    </rule>
  </pattern>

  <!-- The curation policy: the state of an entry comes from its history (see README.md) -->
  <pattern id="change-types">
    <rule context="r:change">
      <assert test="@type = ('draft', 'reviewed', 'offline', 'online')">A change must be of type draft, reviewed, offline or online (the curation policy).</assert>
      <assert test="not(@type = ('reviewed', 'offline', 'online')) or r:person/r:url">A change of type <value-of select="@type"/> names the curator: person/url, the URL of their profile.</assert>
    </rule>
  </pattern>

  <pattern id="changes">
    <rule context="r:change[preceding-sibling::r:change]">
      <assert test="xs:date(substring(@date, 1, 10)) ge xs:date(substring(preceding-sibling::r:change[1]/@date, 1, 10))">Changes must be in chronological order.</assert>
    </rule>
  </pattern>
</schema>
