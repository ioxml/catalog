<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — site generator (XSLT 3.0).

  Input : records/*.xml (one resource per file, in the markup-registry format of
          vendor/markup-registry, with the three elements the catalogue adds, schema/ioxml-catalog.rng),
          vocab/*.rdf (SKOS vocabularies), config.xml
  Output: the static website (HTML) and open-data exports:
          data/registry.xml the whole catalogue as one markup-registry registry
          data/catalog.rdf  DCAT-AP 3 / ADMS 2, written by the format's own registry2dcat.xsl
          entry/KEY.codemeta.json  CodeMeta 4 for software, written by its registry2codemeta.xsl
          data/dublin-core.xml  simple Dublin Core (oai_dc) records, ready for OAI-PMH
          rss.xml           RSS 2.0 feed of entries
          feed.xml          Atom feed of entries
          daily.html        the XML project of the day, past picks (daily-site.xsl, from daily/projects.xml)
          data/plan.xml     the project's goals, audience, workplan and principles in StratML (plan.xsl)
  Run   : java -cp saxon.jar net.sf.saxon.Transform -xsl:xslt/site.xsl -it:main out=file:/…/_site/
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    xmlns:r="urn:markup-registry"
    xmlns:dc="http://purl.org/dc/elements/1.1/"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:skos="http://www.w3.org/2004/02/skos/core#"
    xmlns:f="urn:ioxml:xslt-functions"
    xmlns:xf="http://www.w3.org/2002/xforms"
    xmlns:s="urn:ISO:std:iso:17469:tech:xsd:PerformancePlanOrReport"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:output method="xhtml" html-version="5" encoding="UTF-8" indent="no" omit-xml-declaration="yes"/>
  <xsl:output name="xml" method="xml" encoding="UTF-8" indent="yes"/>

  <!-- Where the sources live, and where to write the site. -->
  <xsl:param name="src" as="xs:string" select="resolve-uri('../', static-base-uri())"/>
  <xsl:param name="out" as="xs:string" select="resolve-uri('../_site/', static-base-uri())"/>
  <!-- Pages written in XForms go here first; build.sh turns them into HTML with XSLTForms. -->
  <xsl:param name="build" as="xs:string" select="resolve-uri('../_build/', static-base-uri())"/>

  <xsl:include href="contribute.xsl"/>
  <xsl:include href="plan.xsl"/>
  <xsl:include href="daily-site.xsl"/>

  <xsl:variable name="config" select="doc($src || 'config.xml')/config"/>
  <xsl:variable name="site-title" select="string($config/title)"/>
  <xsl:variable name="tagline" select="string($config/tagline)"/>
  <xsl:variable name="base" select="string($config/base-url)"/>
  <xsl:variable name="repo" select="string($config/repository)"/>
  <xsl:variable name="repo-url" select="'https://github.com/' || $repo"/>

  <xsl:variable name="F" select="doc($src || 'vocab/functions.rdf')"/>
  <xsl:variable name="D" select="doc($src || 'vocab/domains.rdf')"/>
  <xsl:variable name="S" select="doc($src || 'vocab/status.rdf')"/>
  <xsl:variable name="P" select="doc($src || 'vocab/pathways.rdf')"/>
  <xsl:variable name="U" select="doc($src || 'vocab/unesco.rdf')"/>
  <!-- The format's own copy of the ADMS vocabularies (Git submodule) -->
  <xsl:variable name="mr" select="$src || 'vendor/markup-registry/'"/>
  <xsl:variable name="ADMS" select="doc($mr || 'vocabularies/ADMS-AP/purl.org/ADMS_SKOS_v1.00.rdf')"/>

  <xsl:variable name="entries" as="element(r:resource)*">
    <xsl:perform-sort select="collection($src || 'records?select=*.xml')/r:resource">
      <xsl:sort select="lower-case(r:name[1])"/>
    </xsl:perform-sort>
  </xsl:variable>

  <!-- A record's id is the IRI of its entry page: {base}entry/{key} -->
  <xsl:variable name="entry-base" select="$base || 'entry/'"/>
  <xsl:variable name="by-key" as="map(xs:string, element(r:resource))"
                select="map:merge($entries ! map { f:key(.): . })"/>

  <xsl:variable name="last-modified" select="max($entries/r:record/r:change/xs:date(@date))"/>

  <!-- ============================================================ -->
  <!-- Vocabulary helpers                                            -->
  <!-- ============================================================ -->

  <xsl:function name="f:id" as="xs:string">
    <xsl:param name="concept" as="element()"/>
    <xsl:sequence select="substring-after($concept/@rdf:about, '#')"/>
  </xsl:function>

  <xsl:function name="f:concept" as="element(skos:Concept)?">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$vocab//skos:Concept[@rdf:about = '#' || $id]"/>
  </xsl:function>

  <xsl:function name="f:label" as="xs:string">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="string((f:concept($vocab, $id)/skos:prefLabel, $id)[1])"/>
  </xsl:function>

  <xsl:function name="f:top" as="element(skos:Concept)*">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:sequence select="$vocab//skos:Concept[skos:topConceptOf]"/>
  </xsl:function>

  <xsl:function name="f:children" as="element(skos:Concept)*">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$vocab//skos:Concept[skos:broader/@rdf:resource = '#' || $id]"/>
  </xsl:function>

  <!-- The top-level group a concept belongs to (itself, for a top concept). -->
  <xsl:function name="f:group" as="xs:string">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:variable name="b" select="f:concept($vocab, $id)/skos:broader/@rdf:resource"/>
    <xsl:sequence select="if ($b) then substring-after($b, '#') else $id"/>
  </xsl:function>

  <!-- ============================================================ -->
  <!-- Reading the records (markup-registry format)                 -->
  <!-- ============================================================ -->

  <!-- The entry's key: the last part of its id, also its file name in records/ -->
  <xsl:function name="f:key" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="substring-after($e/@id, $entry-base)"/>
  </xsl:function>

  <xsl:function name="f:title" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="string($e/r:name[1])"/>
  </xsl:function>

  <xsl:function name="f:entry" as="element(r:resource)?">
    <xsl:param name="key" as="xs:string"/>
    <xsl:sequence select="$by-key($key)"/>
  </xsl:function>

  <!-- Themes from one of the catalogue's schemes (functions, domains, pathways), as concept ids -->
  <xsl:function name="f:themes" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:param name="scheme" as="xs:string"/>
    <xsl:sequence select="$e/r:theme[starts-with(., $base || 'vocab/' || $scheme || '#')] ! substring-after(., '#')"/>
  </xsl:function>
  <xsl:function name="f:functions" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="f:themes($e, 'functions')"/>
  </xsl:function>
  <xsl:function name="f:domains" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="f:themes($e, 'domains')"/>
  </xsl:function>
  <xsl:function name="f:pathways" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="f:themes($e, 'pathways')"/>
  </xsl:function>

  <!-- Themes from the UNESCO Thesaurus, labelled from vocab/unesco.rdf -->
  <xsl:function name="f:subjects" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="$e/r:theme[starts-with(., 'http://vocabularies.unesco.org/')] ! string(.)"/>
  </xsl:function>
  <xsl:function name="f:subject-label" as="xs:string">
    <xsl:param name="iri" as="xs:string"/>
    <xsl:sequence select="string(($U//skos:Concept[@rdf:about = $iri]/skos:prefLabel, $iri)[1])"/>
  </xsl:function>

  <!-- Status shown by the catalogue (vocab/status.rdf): lifecycle when present, superseded
       for the ADMS status Deprecated or Withdrawn, active otherwise. -->
  <xsl:function name="f:status" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="if ($e/r:lifecycle) then string($e/r:lifecycle)
                          else if ($e/r:status = ('Deprecated', 'Withdrawn')) then 'superseded'
                          else 'active'"/>
  </xsl:function>

  <!-- Role of XML, as the filter values of the entries page -->
  <xsl:function name="f:role" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="if ($e/r:xmlRole = 'oneOfSeveral') then 'one-of-several' else 'primary'"/>
  </xsl:function>

  <!-- A record is a draft until a curator has reviewed it (a change of type reviewed) -->
  <xsl:function name="f:draft" as="xs:boolean">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="not($e/r:record/r:change[@type = 'reviewed'])"/>
  </xsl:function>
  <xsl:function name="f:created" as="xs:date">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="min($e/r:record/r:change/xs:date(@date))"/>
  </xsl:function>
  <xsl:function name="f:modified" as="xs:date">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="max($e/r:record/r:change/xs:date(@date))"/>
  </xsl:function>

  <xsl:function name="f:publishers" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="$e/r:publisher/(r:organization | r:person)/r:name[1] ! string(.)"/>
  </xsl:function>

  <!-- Kinds of the format (kind attribute) -->
  <xsl:variable name="kind-labels" select="map {
      'markupLanguage': 'Markup language', 'specification': 'Specification', 'software': 'Software',
      'application': 'Application', 'webApplication': 'Web application', 'webApi': 'Web API' }"/>
  <xsl:variable name="software-kinds" select="('software', 'application', 'webApplication', 'webApi')"/>

  <!-- Two groups for browsing: standards (and languages, vocabularies) and software -->
  <xsl:variable name="type-groups" select="(['standards', 'Standards, languages and vocabularies'],
                                            ['software', 'Software and services'])"/>

  <xsl:function name="f:type-group" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="if (tokenize($e/@kind) = $software-kinds) then 'software' else 'standards'"/>
  </xsl:function>

  <xsl:function name="f:with-type-group" as="element(r:resource)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:type-group(.) = $g]"/>
  </xsl:function>

  <!-- ADMS asset type, looked up by notation in the format's ADMS SKOS file -->
  <xsl:function name="f:asset-type" as="element()?">
    <xsl:param name="notation" as="xs:string"/>
    <xsl:sequence select="$ADMS//*[skos:inScheme/@rdf:resource = 'http://purl.org/adms/assettype/1.0'][skos:notation = $notation][1]"/>
  </xsl:function>

  <!-- Kind and asset type, for display: "Markup language · Schema" -->
  <xsl:function name="f:type-labels" as="xs:string">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="string-join(($kind-labels(tokenize($e/@kind)[1]),
        $e/r:assetType ! string((f:asset-type(.)/skos:prefLabel[@xml:lang = 'en'], .)[1])), ' · ')"/>
  </xsl:function>

  <!-- Links to other entries: conformsTo, nextVersion and relatedLink IRIs of the catalogue -->
  <xsl:function name="f:links" as="element()*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="($e/r:conformsTo, $e/r:nextVersion, $e/r:relatedLink)[not(*)][starts-with(., $entry-base)]"/>
  </xsl:function>
  <xsl:function name="f:link-key" as="xs:string">
    <xsl:param name="link" as="element()"/>
    <xsl:sequence select="substring-after($link, $entry-base)"/>
  </xsl:function>

  <xsl:function name="f:entry-groups" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="distinct-values(f:functions($e) ! f:group($F, .))"/>
  </xsl:function>

  <xsl:function name="f:entry-domain-groups" as="xs:string*">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:sequence select="distinct-values(f:domains($e) ! f:group($D, .))"/>
  </xsl:function>

  <xsl:function name="f:with-function" as="element(r:resource)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[f:functions(.) = $id]"/>
  </xsl:function>

  <xsl:function name="f:with-function-group" as="element(r:resource)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:entry-groups(.) = $g]"/>
  </xsl:function>

  <xsl:function name="f:with-domain" as="element(r:resource)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[f:domains(.) = $id]"/>
  </xsl:function>

  <xsl:function name="f:with-domain-group" as="element(r:resource)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:entry-domain-groups(.) = $g]"/>
  </xsl:function>

  <xsl:function name="f:with-pathway" as="element(r:resource)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[f:pathways(.) = $id]"/>
  </xsl:function>

  <xsl:function name="f:plural" as="xs:string">
    <xsl:param name="n" as="xs:integer"/>
    <xsl:param name="word" as="xs:string"/>
    <xsl:sequence select="$n || ' ' || (if ($n = 1) then $word else if (ends-with($word, 'y')) then replace($word, 'y$', 'ies') else $word || 's')"/>
  </xsl:function>

  <xsl:function name="f:host" as="xs:string">
    <xsl:param name="url" as="xs:string"/>
    <xsl:sequence select="replace(replace($url, '^https?://(www\.)?', ''), '/$', '')"/>
  </xsl:function>

  <xsl:variable name="relation-labels" select="map {
      'relatedLink': 'See also', 'conformsTo': 'Conforms to', 'nextVersion': 'Next version' }"/>

  <xsl:variable name="domain-colors" select="map {
      'art-culture': ('#e11d48', '#f59e0b'), 'media': ('#db2777', '#8b5cf6'),
      'web-publishing': ('#2563eb', '#06b6d4'), 'knowledge-data': ('#0d9488', '#84cc16'),
      'industry': ('#475569', '#0ea5e9'), 'commerce': ('#047857', '#22c55e'),
      'aeronautic': ('#1d4ed8', '#38bdf8'), 'health': ('#dc2626', '#fb7185'),
      'biology': ('#15803d', '#a3e635') }"/>

  <xsl:variable name="icons" select="map {
      'foundations': 'M12 2 2 7l10 5 10-5-10-5z M2 17l10 5 10-5 M2 12l10 5 10-5',
      'description': 'M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8z M7.5 7.5h.01',
      'content': 'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8',
      'processing': 'M16 3h5v5 M4 20 21 3 M21 16v5h-5 M15 15l6 6 M4 4l5 5',
      'delivery': 'M22 2 11 13 M22 2l-7 20-4-9-9-4 20-7z',
      'application': 'M3 3h18v18H3z M3 9h18 M9 21V9',
      'ai': 'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z',
      'search': 'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z M21 21l-4.35-4.35',
      'alert': 'M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z M12 9v4 M12 17h.01',
      'arrow': 'M5 12h14 M12 5l7 7-7 7',
      'spark': 'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z' }"/>

  <xsl:function name="f:icon" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor"
         stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
      <path d="{$icons($name)}"/>
    </svg>
  </xsl:function>

  <!-- ============================================================ -->
  <!-- Entry point                                                  -->
  <!-- ============================================================ -->

  <xsl:template name="main">
    <xsl:call-template name="home"/>
    <xsl:call-template name="entries-page"/>
    <xsl:call-template name="functions-page"/>
    <xsl:call-template name="domains-page"/>
    <xsl:call-template name="stewardship-page"/>
    <xsl:for-each select="f:top($P)"><xsl:call-template name="pathway-page"/></xsl:for-each>
    <xsl:call-template name="about-page"/>
    <xsl:call-template name="contribute-page"/>
    <xsl:call-template name="daily-page"/>
    <xsl:apply-templates select="$entries" mode="entry-page"/>
    <xsl:call-template name="export-registry"/>
    <xsl:call-template name="export-codemeta"/>
    <xsl:call-template name="export-dc"/>
    <xsl:call-template name="export-rss"/>
    <xsl:call-template name="export-atom"/>
    <xsl:call-template name="export-plan"/>
    <xsl:message>Built {count($entries)} entries into {$out}</xsl:message>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Page shell                                                   -->
  <!-- ============================================================ -->

  <xsl:template name="page">
    <xsl:param name="file" as="xs:string"/>
    <xsl:param name="title" as="xs:string"/>
    <xsl:param name="description" as="xs:string" select="$tagline"/>
    <xsl:param name="root" as="xs:string" select="''"/>
    <xsl:param name="current" as="xs:string" select="''"/>
    <xsl:param name="dark" as="xs:boolean" select="false()"/>
    <xsl:param name="scripts" as="xs:string*" select="()"/>
    <xsl:param name="content" as="node()*"/>
    <xsl:param name="head" as="node()*" select="()"/>
    <xsl:param name="xforms" as="xs:boolean" select="false()"/>
    <xsl:variable name="html" as="element()">
      <html lang="en">
        <head>
          <meta charset="utf-8"/>
          <meta name="viewport" content="width=device-width, initial-scale=1"/>
          <title>{if ($title = $site-title) then $title else $title || ' · ' || $site-title}</title>
          <meta name="description" content="{$description}"/>
          <meta name="generator" content="XSLT 3.0"/>
          <link rel="icon" href="{$root}assets/favicon.svg" type="image/svg+xml"/>
          <link rel="stylesheet" href="{$root}assets/style.css"/>
          <link rel="alternate" type="application/rss+xml" title="{$site-title}" href="{$root}rss.xml"/>
          <link rel="alternate" type="application/atom+xml" title="{$site-title}" href="{$root}feed.xml"/>
          <link rel="alternate" type="application/rdf+xml" title="DCAT catalogue" href="{$root}data/catalog.rdf"/>
          <xsl:for-each select="$scripts">
            <script src="{$root}assets/{.}" defer="defer"></script>
          </xsl:for-each>
          <xsl:sequence select="$head"/>
        </head>
        <body>
          <header class="site-header{if ($dark) then ' on-dark' else ''}">
            <div class="wrap">
              <a class="brand" href="{$root}index.html">
                <img class="brand-mark" src="{$root}assets/logo.svg" alt=""/>
                <span class="brand-name">IO<span>XML</span> Catalog</span>
              </a>
              <nav class="nav" aria-label="Main">
                <xsl:for-each select="(['entries', 'Entries'], ['functions', 'Functions'], ['domains', 'Domains'],
                                       ['stewardship', 'Status'], ['about', 'About'])">
                  <a href="{$root}{?1}.html">
                    <xsl:if test="?1 = $current"><xsl:attribute name="class">current</xsl:attribute></xsl:if>
                    {?2}
                  </a>
                </xsl:for-each>
                <a class="cta" href="{$root}contribute.html">Suggest<span class="cta-long"> an application</span></a>
              </nav>
            </div>
          </header>
          <main>
            <xsl:sequence select="$content"/>
          </main>
          <footer class="site-footer">
            <div class="wrap">
              <div class="cols">
                <div>
                  <a class="brand" href="{$root}index.html">
                    <img class="brand-mark" src="{$root}assets/logo.svg" alt=""/>
                    <span class="brand-name">IO<span>XML</span> Catalog</span>
                  </a>
                  <p>{$tagline} Curated by people, built entirely with XML technologies.</p>
                </div>
                <div>
                  <h4>Explore</h4>
                  <a href="{$root}entries.html">All entries</a>
                  <a href="{$root}functions.html">By function</a>
                  <a href="{$root}domains.html">By domain</a>
                  <a href="{$root}stewardship.html">Lifecycle status</a>
                  <a href="{$root}daily.html">XML project of the day</a>
                </div>
                <div>
                  <h4>Project</h4>
                  <a href="{$root}about.html">About the catalogue</a>
                  <a href="{$root}contribute.html">Suggest an application</a>
                  <a href="{$repo-url}">Source on GitHub</a>
                </div>
                <div>
                  <h4>Open data</h4>
                  <a href="{$root}data/catalog.rdf">DCAT</a>
                  <a href="{$root}data/registry.xml">Registry XML</a>
                  <a href="{$root}data/dublin-core.xml">Dublin Core</a>
                  <a href="{$root}rss.xml">RSS feed</a>
                  <a href="{$root}feed.xml">Atom feed</a>
                </div>
              </div>
              <div class="fine">
                <span>Generated with XSLT 3.0 from {count($entries)} XML records in the markup-registry format · validated with RELAX NG and Schematron</span>
                <span>Updated {format-date($last-modified, '[MNn] [D], [Y]')}</span>
              </div>
            </div>
          </footer>
        </body>
      </html>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="$xforms">
        <xsl:result-document href="{$build}{replace($file, '\.html$', '.xhtml')}" method="xml" indent="no">
          <xsl:apply-templates select="$html" mode="xhtml"/>
        </xsl:result-document>
      </xsl:when>
      <xsl:otherwise>
        <xsl:result-document href="{$out}{$file}">
          <xsl:apply-templates select="$html" mode="xhtml">
            <xsl:with-param name="xforms" select="false()" tunnel="yes"/>
          </xsl:apply-templates>
        </xsl:result-document>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- XHTML output: HTML elements move into the XHTML namespace. On the XForms page, XForms markup
       and instance data stay as they are, and the prefixes used in XForms XPath are declared on <html>. -->
  <xsl:template match="html" mode="xhtml" priority="2">
    <xsl:param name="xforms" select="true()" tunnel="yes"/>
    <html xmlns="http://www.w3.org/1999/xhtml">
      <xsl:if test="$xforms">
      <xsl:namespace name="xf" select="'http://www.w3.org/2002/xforms'"/>
      <xsl:namespace name="ev" select="'http://www.w3.org/2001/xml-events'"/>
      <xsl:namespace name="r" select="'urn:markup-registry'"/>
      </xsl:if>
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </html>
  </xsl:template>
  <xsl:template match="*[namespace-uri() = '']" mode="xhtml">
    <xsl:element name="{local-name()}" namespace="http://www.w3.org/1999/xhtml">
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </xsl:element>
  </xsl:template>
  <xsl:template match="*" mode="xhtml">
    <xsl:copy copy-namespaces="no">
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="xf:instance" mode="xhtml">
    <xsl:copy-of select="."/>
  </xsl:template>
  <xsl:template match="@* | text() | comment()" mode="xhtml">
    <xsl:copy/>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Reusable fragments                                           -->
  <!-- ============================================================ -->

  <xsl:template match="r:resource" mode="card">
    <xsl:param name="root" select="''"/>
    <xsl:variable name="groups" select="f:entry-groups(.)"/>
    <xsl:variable name="status" select="f:status(.)"/>
    <xsl:variable name="search" select="lower-case(string-join((r:name, r:alternateName, r:description,
        f:publishers(.), r:identifier, f:functions(.) ! f:label($F, .),
        f:domains(.) ! f:label($D, .), f:pathways(.) ! f:label($P, .),
        f:type-labels(.), f:subjects(.) ! f:subject-label(.)), ' '))"/>
    <a class="card" href="{$root}entry/{f:key(.)}.html" data-search="{$search}"
       data-groups="{$groups}" data-functions="{f:functions(.)}"
       data-domains="{distinct-values((f:domains(.), f:entry-domain-groups(.)))}"
       data-status="{$status}" data-role="{f:role(.)}" data-type="{f:type-group(.)}"
       data-pathways="{f:pathways(.)}">
      <div class="top">
        <div>
          <div class="type-line">{f:type-labels(.)}</div>
          <h3>{f:title(.)}</h3>
          <xsl:if test="r:alternateName"><div class="alt">{r:alternateName[1]}</div></xsl:if>
        </div>
        <xsl:if test="$status != 'active'">
          <span class="badge s-{$status}">{f:label($S, $status)}</span>
        </xsl:if>
      </div>
      <p class="desc">{r:description[1]}</p>
      <div class="chips">
        <xsl:for-each select="f:functions(.)">
          <span class="chip g-{f:group($F, .)}"><span class="dot"></span>{f:label($F, .)}</span>
        </xsl:for-each>
        <xsl:if test="f:role(.) = 'one-of-several'">
          <span class="chip plain">XML + other formats</span>
        </xsl:if>
        <xsl:for-each select="f:pathways(.)">
          <span class="chip pathway p-{.}">{if (. = 'ai') then 'AI' else f:label($P, .)}</span>
        </xsl:for-each>
      </div>
    </a>
  </xsl:template>

  <xsl:template name="entry-chip">
    <xsl:param name="e" as="element(r:resource)"/>
    <xsl:param name="root" select="''"/>
    <a class="chip g-{f:entry-groups($e)[1]}" href="{$root}entry/{f:key($e)}.html">
      <span class="dot"></span>{f:title($e)}
    </a>
  </xsl:template>

  <xsl:template name="monogram">
    <xsl:param name="g" as="xs:string"/>
    <xsl:variable name="colors" select="($domain-colors($g), '#6366f1', '#a855f7')"/>
    <span class="monogram" style="--m1:{$colors[1]};--m2:{$colors[2]}">{substring(f:label($D, $g), 1, 1)}</span>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Home                                                         -->
  <!-- ============================================================ -->

  <!-- Hero: one real element per vocabulary (entry id, element name). The first entries are the
       ones shown without JavaScript; assets/hero.js picks 12 at random on each visit. -->
  <xsl:variable name="hero-tags" as="array(xs:string)*" select="(
      ['dgml', 'dg:chunk'], ['tei', 'persName'], ['ubl', 'Invoice'], ['musicxml', 'score-partwise'],
      ['sbml', 'reaction'], ['s1000d', 'dmodule'], ['mathml', 'mfrac'], ['hl7-cda', 'ClinicalDocument'],
      ['ead', 'archdesc'], ['jats', 'article-title'], ['darwin-core', 'dwc:scientificName'], ['stratml', 'Goal'],
      ['automationml', 'InternalElement'], ['alto', 'String'], ['svg', 'circle'], ['xbrl', 'xbrli:context'],
      ['mei', 'note'], ['dita', 'topic'], ['docbook', 'chapter'], ['mets', 'mets:fileSec'],
      ['premis', 'premis:event'], ['xslt', 'xsl:template'], ['xproc', 'p:declare-step'], ['schematron', 'sch:assert'],
      ['skos', 'skos:prefLabel'], ['dublin-core', 'dc:creator'], ['xforms', 'xf:input'], ['relax-ng', 'element'])"/>

  <xsl:template name="home">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'index.html'"/>
      <xsl:with-param name="title" select="$site-title"/>
      <xsl:with-param name="dark" select="true()"/>
      <xsl:with-param name="scripts" select="'hero.js'"/>
      <xsl:with-param name="content">
        <section class="hero">
          <div class="wrap hero-grid">
            <div class="hero-main">
            <div class="eyebrow">A directory of XML applications</div>
            <h1>Every field runs on <em>XML</em>.</h1>
            <p class="lede">From medieval manuscripts to aircraft maintenance, from e-invoices to
              documents prepared for AI: a curated directory of XML applications (standards and
              vocabularies, languages, software and projects) at work in every field.</p>
            <form class="search" action="entries.html" method="get" role="search">
              <xsl:sequence select="f:icon('search')"/>
              <label class="sr-only" for="hero-q">Search the catalogue</label>
              <input id="hero-q" name="q" type="search" placeholder="Search applications, publishers, fields…" autocomplete="off"/>
              <button type="submit">Search</button>
            </form>
            <div class="search-hint">Try
              <a href="domains.html#health">{f:label($D, 'health')}</a>
              <a href="functions.html#ai">{f:label($F, 'ai')}</a>
              <a href="domains.html#commerce">{f:label($D, 'commerce')}</a>
              <a href="domains.html#art-culture">{f:label($D, 'art-culture')}</a>
              <a href="domains.html#music">{f:label($D, 'music')}</a>
            </div>
            <xsl:call-template name="pick-card"/>
            </div>
            <!-- Real element names from catalogued vocabularies, each linking to its entry -->
            <div class="tag-cloud" aria-label="Elements from XML vocabularies in the catalogue">
              <xsl:for-each select="$hero-tags">
                <xsl:variable name="e" select="f:entry(?1)"/>
                <xsl:if test="$e">
                  <a class="xtag g-{f:entry-groups($e)[1]}" href="entry/{?1}.html"
                     title="{f:title($e)}">
                    <xsl:if test="position() gt 12"><xsl:attribute name="hidden">hidden</xsl:attribute></xsl:if>
                    <code><span class="b">&lt;</span>{?2}<span class="b">&gt;</span></code>
                    <small>{f:title($e)}</small>
                  </a>
                </xsl:if>
              </xsl:for-each>
            </div>
            <div class="stats">
              <div class="stat"><b>{count($entries)}</b><span>XML applications</span></div>
              <div class="stat"><b>{count(distinct-values($entries ! f:entry-domain-groups(.)))}</b><span>fields of use</span></div>
              <div class="stat"><b>{count(distinct-values($entries ! f:functions(.)))}</b><span>technical functions</span></div>
              <div class="stat"><b>{count(f:with-type-group('standards'))}</b><span>standards, languages and vocabularies</span></div>
              <div class="stat"><b>{count(f:with-type-group('software'))}</b><span>software tools</span></div>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by function</h2>
                <p>What does the technology do? Seven families, from the syntax itself and XML for AI to
                  the applications built on it.</p>
              </div>
              <a class="more" href="functions.html">Full classification</a>
            </div>
            <div class="groups">
              <xsl:for-each select="f:top($F)">
                <xsl:variable name="g" select="f:id(.)"/>
                <a class="group-card g-{$g}" href="entries.html?group={$g}">
                  <span class="icon"><xsl:sequence select="f:icon($g)"/></span>
                  <h3>{skos:prefLabel}</h3>
                  <p>{skos:definition}</p>
                  <div class="meta">
                    <span>{f:plural(count(f:children($F, $g)), 'function')}</span>
                    <b>{f:plural(count(f:with-function-group($g)), 'entry')} →</b>
                  </div>
                </a>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by field</h2>
                <p>Archives and airlines, hospitals and stock exchanges, laboratories and orchestras.</p>
              </div>
              <a class="more" href="domains.html">All domains</a>
            </div>
            <div class="domains-grid">
              <xsl:for-each select="f:top($D)">
                <xsl:variable name="g" select="f:id(.)"/>
                <a class="domain-tile" href="domains.html#{$g}">
                  <xsl:call-template name="monogram"><xsl:with-param name="g" select="$g"/></xsl:call-template>
                  <div>
                    <b>{skos:prefLabel}</b>
                    <span>{f:plural(count(f:with-domain-group($g)), 'entry')} · {count(f:children($D, $g))} areas</span>
                  </div>
                </a>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by kind</h2>
                <p>Markup languages, specifications, software. Kinds come from the markup-registry
                  format, asset types from ADMS.</p>
              </div>
            </div>
            <div class="type-grid">
              <xsl:for-each select="$type-groups">
                <xsl:variable name="g" select="?1"/>
                <xsl:variable name="in-group" select="f:with-type-group($g)"/>
                <div class="type-col">
                  <a class="type-head" href="entries.html?type={$g}">
                    <b>{?2}</b><span>{f:plural(count($in-group), 'entry')} →</span>
                  </a>
                  <div class="chips">
                    <xsl:for-each select="map:keys($kind-labels)[. = $in-group/@kind/tokenize(.)]">
                      <xsl:sort select="$kind-labels(.)"/>
                      <xsl:variable name="k" select="."/>
                      <a class="chip plain" href="entries.html?q={encode-for-uri(lower-case($kind-labels($k)))}">{$kind-labels($k)} · {count($in-group[tokenize(@kind) = $k])}</a>
                    </xsl:for-each>
                    <xsl:for-each select="distinct-values($in-group/r:assetType)">
                      <xsl:sort select="."/>
                      <xsl:variable name="t" select="."/>
                      <xsl:variable name="label" select="string((f:asset-type($t)/skos:prefLabel[@xml:lang = 'en'], $t)[1])"/>
                      <a class="chip plain" href="entries.html?q={encode-for-uri(lower-case($label))}" title="ADMS asset type">{$label} · {count($in-group[r:assetType = $t])}</a>
                    </xsl:for-each>
                  </div>
                </div>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <a class="status-strip" href="stewardship.html">
              <b>Lifecycle status</b>
              <xsl:for-each select="f:top($S)">
                <xsl:variable name="n" select="count($entries[f:status(.) = f:id(current())])"/>
                <xsl:if test="$n"><span class="badge s-{f:id(.)}">{$n} {skos:prefLabel}</span></xsl:if>
              </xsl:for-each>
              <span class="more">Why the catalogue tracks status</span>
            </a>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="stack">
              <div>
                <div class="eyebrow">How it is built</div>
                <h2>Built with what it catalogues</h2>
                <p>Every record is an XML file in the markup-registry format, which builds on
                  schema.org, CodeMeta and ADMS; it is validated with RELAX NG and Schematron, classified with SKOS and the UNESCO
                  Thesaurus, and turned into this website by XSLT 3.0. The contribution form is written
                  in XForms, and the project's plan in StratML.</p>
              </div>
              <div class="stack-list">
                <xsl:for-each select="(['', 'markup-registry', 'Record format'], ['relax-ng', 'RELAX NG', 'Record schema'],
                                       ['schematron', 'Schematron', 'Business rules'], ['saxon', 'XSLT 3.0', 'Site generation, with Saxon'],
                                       ['skos', 'SKOS', 'Classifications'], ['adms', 'ADMS', 'Asset types, status, DCAT export'],
                                       ['', 'SPDX', 'License identifiers'], ['xforms', 'XForms', 'Contribution form'],
                                       ['stratml', 'StratML', 'Project plan'])">
                  <a class="stack-item" href="{if (?1) then 'entry/' || ?1 || '.html' else 'about.html#standards'}">
                    <b>{?2}</b><span>{?3}</span>
                  </a>
                </xsl:for-each>
              </div>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="cta-band">
              <div>
                <h2>Know an XML application that belongs here?</h2>
                <p>Suggest it in a few minutes. A curator reviews every entry before it is published.</p>
              </div>
              <a class="button accent" href="contribute.html">Suggest an application <xsl:sequence select="f:icon('arrow')"/></a>
            </div>
          </div>
        </section>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- All entries (searchable)                                     -->
  <!-- ============================================================ -->

  <xsl:template name="entries-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'entries.html'"/>
      <xsl:with-param name="title" select="'All entries'"/>
      <xsl:with-param name="current" select="'entries'"/>
      <xsl:with-param name="scripts" select="'catalog.js'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">The catalogue</div>
            <h1>All entries</h1>
            <p class="lede">{count($entries)} XML applications (standards, languages, vocabularies
              and software), each described by a structured record. Search, or filter by kind,
              function, field, pathway and status.</p>
          </div>
        </div>
        <div class="toolbar">
          <div class="wrap">
            <div class="row">
              <label class="field-search">
                <xsl:sequence select="f:icon('search')"/>
                <span class="sr-only">Search</span>
                <input id="q" type="search" placeholder="Search by name, publisher, kind, standard number, subject…" autocomplete="off"/>
              </label>
              <select id="f-type" aria-label="Kind">
                <option value="">All kinds</option>
                <xsl:for-each select="$type-groups">
                  <option value="{?1}">{?2}</option>
                </xsl:for-each>
              </select>
              <select id="f-pathway" aria-label="Pathway">
                <option value="">All pathways</option>
                <xsl:for-each select="f:top($P)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-domain" aria-label="Field">
                <option value="">All fields</option>
                <xsl:for-each select="f:top($D)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-status" aria-label="Status">
                <option value="">Any status</option>
                <xsl:for-each select="f:top($S)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-role" aria-label="Role of XML">
                <option value="">XML role: any</option>
                <option value="primary">XML is the main format</option>
                <option value="one-of-several">XML is one of several formats</option>
              </select>
            </div>
            <div class="row filter-chips">
              <xsl:for-each select="f:top($F)">
                <button type="button" class="g-{f:id(.)}" data-group-filter="{f:id(.)}" aria-pressed="false">
                  <span class="dot"></span>{skos:prefLabel}
                </button>
              </xsl:for-each>
              <button type="button" id="f-reset">Clear filters</button>
            </div>
          </div>
        </div>
        <div class="wrap">
          <p class="result-count" id="result-count" aria-live="polite">Showing all {count($entries)} entries</p>
          <div class="cards" id="entry-list">
            <xsl:apply-templates select="$entries" mode="card"/>
          </div>
          <div class="empty" id="empty">
            <h3>Nothing matches yet</h3>
            <p>Perhaps it belongs in the catalogue? <a href="contribute.html">Suggest an application</a>.</p>
          </div>
          <div style="height:72px"></div>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Functions                                                    -->
  <!-- ============================================================ -->

  <xsl:template name="functions-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'functions.html'"/>
      <xsl:with-param name="title" select="'Technical functions'"/>
      <xsl:with-param name="current" select="'functions'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Classification</div>
            <h1>Technical functions</h1>
            <p class="lede">No established terminology describes XML applications by what they do,
              so the IOXML project proposes this one, published as a SKOS concept scheme
              (<a href="vocab/functions.rdf">functions.rdf</a>). Comments are welcome.</p>
            <div class="toc">
              <xsl:for-each select="f:top($F)">
                <a class="chip g-{f:id(.)}" href="#{f:id(.)}"><span class="dot"></span>{skos:prefLabel}</a>
              </xsl:for-each>
            </div>
          </div>
        </div>
        <div class="wrap">
          <xsl:for-each select="f:top($F)">
            <xsl:variable name="g" select="f:id(.)"/>
            <section class="tax-group g-{$g}" id="{$g}">
              <div class="side">
                <span class="icon"><xsl:sequence select="f:icon($g)"/></span>
                <h2>{skos:prefLabel}</h2>
                <p>{skos:definition}</p>
                <a class="count" href="entries.html?group={$g}">{f:plural(count(f:with-function-group($g)), 'entry')} →</a>
              </div>
              <div class="tax-rows">
                <xsl:for-each select="f:children($F, $g)">
                  <xsl:variable name="hits" select="f:with-function(f:id(.))"/>
                  <div class="tax-row" id="{f:id(.)}">
                    <div class="head">
                      <h3>{skos:prefLabel}</h3>
                      <span class="n">{f:plural(count($hits), 'entry')}</span>
                    </div>
                    <xsl:choose>
                      <xsl:when test="$hits">
                        <div class="chips">
                          <xsl:for-each select="$hits">
                            <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                          </xsl:for-each>
                        </div>
                      </xsl:when>
                      <xsl:otherwise><div class="none">No entry yet. <a href="contribute.html">Suggest one</a>.</div></xsl:otherwise>
                    </xsl:choose>
                    <xsl:if test="skos:example"><div class="examples"><b>Examples:</b> {skos:example}</div></xsl:if>
                  </div>
                </xsl:for-each>
              </div>
            </section>
          </xsl:for-each>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Domains                                                      -->
  <!-- ============================================================ -->

  <xsl:template name="domains-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'domains.html'"/>
      <xsl:with-param name="title" select="'Fields of use'"/>
      <xsl:with-param name="current" select="'domains'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Classification</div>
            <h1>Fields of use</h1>
            <p class="lede">Where XML applications are used, organised by the IOXML domain scheme
              (<a href="vocab/domains.rdf">domains.rdf</a>, SKOS). Entries are also indexed with the
              UNESCO Thesaurus for subjects. Grey examples are standards not yet catalogued.</p>
            <div class="toc">
              <xsl:for-each select="f:top($D)">
                <a class="chip plain" href="#{f:id(.)}">{skos:prefLabel}</a>
              </xsl:for-each>
            </div>
          </div>
        </div>
        <div class="wrap">
          <xsl:for-each select="f:top($D)">
            <xsl:variable name="g" select="f:id(.)"/>
            <xsl:variable name="colors" select="$domain-colors($g)"/>
            <section class="tax-group" id="{$g}" style="--c:{$colors[1]}">
              <div class="side">
                <xsl:call-template name="monogram"><xsl:with-param name="g" select="$g"/></xsl:call-template>
                <h2 style="margin-top:16px">{skos:prefLabel}</h2>
                <p>{count(f:children($D, $g))} areas</p>
                <a class="count" href="entries.html?domain={$g}">{f:plural(count(f:with-domain-group($g)), 'entry')} →</a>
              </div>
              <div class="tax-rows">
                <xsl:variable name="direct" select="f:with-domain($g)"/>
                <xsl:if test="$direct">
                  <div class="tax-row">
                    <div class="head"><h3>General</h3><span class="n">{f:plural(count($direct), 'entry')}</span></div>
                    <div class="chips">
                      <xsl:for-each select="$direct">
                        <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                      </xsl:for-each>
                    </div>
                  </div>
                </xsl:if>
                <xsl:for-each select="f:children($D, $g)">
                  <xsl:variable name="hits" select="f:with-domain(f:id(.))"/>
                  <div class="tax-row" id="{f:id(.)}">
                    <div class="head">
                      <h3>{skos:prefLabel}</h3>
                      <span class="n">{f:plural(count($hits), 'entry')}</span>
                    </div>
                    <xsl:if test="$hits">
                      <div class="chips">
                        <xsl:for-each select="$hits">
                          <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                        </xsl:for-each>
                      </div>
                    </xsl:if>
                    <xsl:if test="normalize-space(skos:example)"><div class="examples"><b>Examples:</b> {skos:example}</div></xsl:if>
                  </div>
                </xsl:for-each>
              </div>
            </section>
          </xsl:for-each>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Stewardship                                                  -->
  <!-- ============================================================ -->

  <xsl:template name="stewardship-page">
    <xsl:variable name="mixed" select="$entries[f:role(.) = 'one-of-several']"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'stewardship.html'"/>
      <xsl:with-param name="title" select="'Lifecycle status'"/>
      <xsl:with-param name="current" select="'stewardship'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Status</div>
            <h1>Lifecycle status</h1>
            <p class="lede">Each entry records where the application stands: active, dormant, at
              risk or superseded. For dormant or superseded projects, the catalogue points to archived
              resources and successors, and helps organise their transfer and stewardship: step 3 of
              the workplan.</p>
          </div>
        </div>
        <div class="wrap">
          <section class="block" style="padding-top:44px">
            <div class="cards">
              <xsl:for-each select="f:top($S)">
                <xsl:variable name="s" select="f:id(.)"/>
                <a class="card" href="entries.html?status={$s}">
                  <div class="top"><h3>{skos:prefLabel}</h3><span class="badge s-{$s}">{count($entries[f:status(.) = $s])}</span></div>
                  <p class="desc">{skos:definition}</p>
                </a>
              </xsl:for-each>
            </div>
          </section>
          <section class="block">
            <div class="section-head"><div><h2>Flagged entries</h2>
              <p>Early test cases for step 3: contacting the people in charge and, where useful,
                arranging stewardship or custody.</p></div></div>
            <div class="watch-list">
              <xsl:for-each select="$entries[f:status(.) != 'active']">
                <a class="watch-item" href="entry/{f:key(.)}.html" style="background:#fffbeb">
                  <h3>{f:title(.)} <span class="badge s-{f:status(.)}">{f:label($S, f:status(.))}</span></h3>
                  <p>{r:statusNote}</p>
                </a>
              </xsl:for-each>
            </div>
          </section>
          <xsl:if test="$mixed">
            <section class="block">
              <div class="section-head"><div><h2>XML among other formats</h2>
                <p>For these standards, XML is one serialization among others.</p></div></div>
              <div class="cards">
                <xsl:apply-templates select="$mixed" mode="card"/>
              </div>
            </section>
          </xsl:if>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Pathways (one page per pathway concept)                      -->
  <!-- ============================================================ -->

  <xsl:template name="pathway-page">
    <xsl:variable name="id" select="f:id(.)"/>
    <xsl:variable name="hits" select="f:with-pathway($id)"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'pathway-' || $id || '.html'"/>
      <xsl:with-param name="title" select="if ($id = 'ai') then 'XML and AI' else string(skos:prefLabel)"/>
      <xsl:with-param name="current" select="'pathway-' || $id"/>
      <xsl:with-param name="content">
        <div class="page-head pathway-head p-{$id}">
          <div class="wrap">
            <div class="eyebrow">Pathway</div>
            <h1>{if ($id = 'ai') then 'XML and AI' else skos:prefLabel}</h1>
            <p class="lede">{skos:definition}</p>
            <xsl:if test="$id = 'ai'">
              <p class="lede">Language models and agents work best on documents whose structure
                and meaning are explicit. XML has carried exactly that for decades: elements say
                what each part of a document is, nesting and order are preserved, and every
                element can be addressed, validated and transformed. These applications put XML to
                work for AI.</p>
            </xsl:if>
          </div>
        </div>
        <div class="wrap">
          <section class="block" style="padding-top:44px">
            <xsl:choose>
              <xsl:when test="$hits">
                <div class="cards"><xsl:apply-templates select="$hits" mode="card"/></div>
              </xsl:when>
              <xsl:otherwise>
                <div class="empty show"><h3>No entries yet</h3>
                  <p>Know one? <a href="contribute.html">Suggest an application</a>.</p></div>
              </xsl:otherwise>
            </xsl:choose>
          </section>
          <section class="block">
            <div class="cta-band">
              <div>
                <h2>Know another one?</h2>
                <p>Tick the "{skos:prefLabel}" pathway when you suggest it.</p>
              </div>
              <a class="button accent" href="contribute.html">Suggest an application <xsl:sequence select="f:icon('arrow')"/></a>
            </div>
          </section>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- About                                                        -->
  <!-- ============================================================ -->

  <xsl:template name="about-page">
    <xsl:variable name="core" select="$plan/s:PerformancePlanOrReport/s:StrategicPlanCore"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'about.html'"/>
      <xsl:with-param name="title" select="'About'"/>
      <xsl:with-param name="current" select="'about'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">About the project</div>
            <h1>Why a catalogue of XML applications?</h1>
            <p class="lede">{$core/s:Vision/s:Description}</p>
          </div>
        </div>
        <div class="wrap about">
          <nav aria-label="On this page">
            <a href="#goals">Goals</a>
            <a href="#audience">Audience</a>
            <a href="#workplan">Workplan and progress</a>
            <a href="#principles">Principles</a>
            <a href="#standards">Standards used</a>
            <a href="#data">Open data</a>
          </nav>
          <div>
            <p class="source-note">The goals, audience, workplan and principles on this page come from
              the project's plan, written in <a href="entry/stratml.html">StratML</a> (ISO 17469-1):
              <a href="data/plan.xml"><code>data/plan.xml</code></a>.</p>
            <section id="goals">
              <h2>Goals</h2>
              <div class="prose"><p>{$core/s:Mission/s:Description}</p></div>
            </section>
            <section id="audience">
              <h2>Audience</h2>
              <table class="std-table">
                <thead><tr><th>Who</th><th>Role</th></tr></thead>
                <tbody>
                  <xsl:for-each select="$core/s:Organization/s:Stakeholder">
                    <tr><td>{s:Name}</td><td>{s:Description}</td></tr>
                  </xsl:for-each>
                </tbody>
              </table>
            </section>
            <section id="workplan">
              <h2>Workplan and progress</h2>
              <xsl:call-template name="plan-steps"/>
            </section>
            <section id="principles">
              <h2>Principles</h2>
              <div class="prose">
                <xsl:for-each select="$core/s:Value">
                  <p><b>{s:Name}.</b> {s:Description}</p>
                </xsl:for-each>
              </div>
            </section>
            <section id="standards">
              <h2>Standards used</h2>
              <table class="std-table">
                <thead><tr><th>Standard</th><th>Used for</th></tr></thead>
                <tbody>
                  <tr><td><a href="https://github.com/emchateau/markup-registry">markup-registry</a></td><td>The format of every record, by Emmanuel Chateau-Dutier: its schema, element names, kinds and exports, used unchanged. The catalogue adds three elements to it (lifecycle, status note, role of XML), marked by a comment in each record.</td></tr>
                  <tr><td>schema.org and CodeMeta</td><td>The vocabulary the format's element names come from; the CodeMeta export of software entries.</td></tr>
                  <tr><td>ADMS</td><td>Asset types and status, from the ADMS vocabularies the format ships with.</td></tr>
                  <tr><td>DCAT-AP</td><td>The RDF export of the whole catalogue, written by the format's own stylesheet.</td></tr>
                  <tr><td>SPDX</td><td>License identifiers.</td></tr>
                  <tr><td>SKOS</td><td>The function, domain, pathway and status vocabularies.</td></tr>
                  <tr><td>UNESCO Thesaurus</td><td>Subject themes, with links to the thesaurus concepts.</td></tr>
                  <tr><td>Dublin Core</td><td>The oai_dc export for OAI-PMH.</td></tr>
                  <tr><td>RELAX NG</td><td>The record schema: the format's schema, with the three elements the catalogue adds.</td></tr>
                  <tr><td>Schematron</td><td>Business rules: vocabulary lookups, links between records, stewardship notes.</td></tr>
                  <tr><td>XSLT 3.0</td><td>Generation of this website and of every export.</td></tr>
                  <tr><td>XHTML</td><td>Every page of this website.</td></tr>
                  <tr><td>XForms 1.1</td><td>The contribution form, run in the browser by XSLTForms.</td></tr>
                  <tr><td>RSS 2.0 and Atom</td><td>Feeds of entries.</td></tr>
                  <tr><td>StratML</td><td>The goals, audience, workplan and principles on this page, with progress counted from the records.</td></tr>
                </tbody>
              </table>
            </section>
            <section id="data">
              <h2>Open data</h2>
              <div class="data-links">
                <a href="data/registry.xml"><b>All records</b><span>One markup-registry document</span><br/><code>data/registry.xml</code></a>
                <a href="data/catalog.rdf"><b>DCAT catalogue</b><span>DCAT-AP 3 and ADMS 2, RDF/XML</span><br/><code>data/catalog.rdf</code></a>
                <a href="data/dublin-core.xml"><b>Dublin Core</b><span>oai_dc records</span><br/><code>data/dublin-core.xml</code></a>
                <a href="rss.xml"><b>RSS feed</b><span>RSS 2.0, entries by date</span><br/><code>rss.xml</code></a>
                <a href="feed.xml"><b>Atom feed</b><span>Entries by date</span><br/><code>feed.xml</code></a>
                <a href="vocab/functions.rdf"><b>Functions</b><span>SKOS concept scheme</span><br/><code>vocab/functions.rdf</code></a>
                <a href="vocab/domains.rdf"><b>Domains</b><span>SKOS concept scheme</span><br/><code>vocab/domains.rdf</code></a>
                <a href="vocab/unesco.rdf"><b>UNESCO subjects</b><span>The thesaurus concepts used, SKOS</span><br/><code>vocab/unesco.rdf</code></a>
                <a href="vocab/pathways.rdf"><b>Pathways</b><span>SKOS concept scheme</span><br/><code>vocab/pathways.rdf</code></a>
                <a href="data/plan.xml"><b>Project plan</b><span>StratML: goals, workplan, progress</span><br/><code>data/plan.xml</code></a>
                <a href="schema/ioxml-catalog.rng"><b>Record schema</b><span>RELAX NG: markup-registry and three additions</span><br/><code>schema/ioxml-catalog.rng</code></a>
                <a href="schema/ioxml-catalog.sch"><b>Record rules</b><span>Schematron</span><br/><code>schema/ioxml-catalog.sch</code></a>
              </div>
            </section>
          </div>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Contribute                                                   -->
  <!-- ============================================================ -->


  <!-- ============================================================ -->
  <!-- Entry pages                                                  -->
  <!-- ============================================================ -->

  <xsl:template match="r:resource" mode="entry-page">
    <xsl:variable name="e" select="."/>
    <xsl:variable name="key" select="f:key(.)"/>
    <xsl:variable name="status" select="f:status(.)"/>
    <xsl:variable name="g1" select="f:entry-groups(.)[1]"/>
    <xsl:variable name="backlinks" select="$entries[f:links(.) = current()/@id][not(@id = f:links(current()))]"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'entry/' || $key || '.html'"/>
      <xsl:with-param name="title" select="f:title(.)"/>
      <xsl:with-param name="description" select="string(r:description[1])"/>
      <xsl:with-param name="root" select="'../'"/>
      <xsl:with-param name="current" select="'entries'"/>
      <xsl:with-param name="content">
        <div class="entry-head g-{$g1}">
          <div class="wrap">
            <div class="crumbs"><a href="../entries.html">Entries</a> /
              <a href="../functions.html#{$g1}">{f:label($F, $g1)}</a></div>
            <div class="title-row">
              <h1>{f:title(.)}</h1>
            </div>
            <xsl:if test="r:alternateName"><div class="alt">{string-join(r:alternateName, ' · ')}</div></xsl:if>
            <div class="badges">
              <span class="badge type">{f:type-labels(.)}</span>
              <xsl:for-each select="f:pathways(.)">
                <a class="badge pathway-badge" href="../pathway-{.}.html">{f:label($P, .)}</a>
              </xsl:for-each>
              <span class="badge s-{$status}">{f:label($S, $status)}</span>
              <span class="badge role">{if (f:role(.) = 'primary') then 'XML is the main format' else 'XML is one of several formats'}</span>
              <xsl:if test="f:draft(.)">
                <span class="badge draft" title="Not yet reviewed by a curator">Draft record</span>
              </xsl:if>
            </div>
          </div>
        </div>
        <div class="wrap entry-body">
          <div>
            <div class="prose"><xsl:for-each select="r:description"><p>{.}</p></xsl:for-each></div>
            <xsl:if test="r:statusNote">
              <div class="callout">
                <xsl:sequence select="f:icon('alert')"/>
                <div><b>{f:label($S, $status)}.</b> {r:statusNote}</div>
              </div>
            </xsl:if>
            <xsl:if test="f:links(.)[f:entry(f:link-key(.))] or $backlinks">
              <h2 class="subhead">Related entries</h2>
              <div class="related">
                <xsl:for-each select="f:links(.)[f:entry(f:link-key(.))]">
                  <a href="{f:link-key(.)}.html"><small>{$relation-labels(local-name())}</small><b>{f:title(f:entry(f:link-key(.)))}</b></a>
                </xsl:for-each>
                <xsl:for-each select="$backlinks">
                  <a href="{f:key(.)}.html"><small>Referenced by</small><b>{f:title(.)}</b></a>
                </xsl:for-each>
              </div>
            </xsl:if>
            <!-- Neighbours: entries of the same field when the entry has one (a short list),
                 otherwise entries of the same technical function. -->
            <xsl:variable name="domain" select="string(f:domains(.)[1])"/>
            <xsl:variable name="siblings" select="(if ($domain) then f:with-domain($domain)
              else f:with-function(f:functions(.)[1]))[not(@id = $e/@id)]"/>
            <xsl:if test="$siblings">
            <h2 class="subhead">Also in {if ($domain) then f:label($D, $domain) else f:label($F, f:functions(.)[1])}</h2>
            <div class="chips">
              <xsl:for-each select="$siblings">
                <xsl:call-template name="entry-chip">
                  <xsl:with-param name="e" select="."/><xsl:with-param name="root" select="'../'"/>
                </xsl:call-template>
              </xsl:for-each>
            </div>
            </xsl:if>
          </div>
          <aside>
            <div class="panel">
              <h3>At a glance</h3>
              <dl class="facts">
                <div><dt>Kind</dt><dd>{string-join(tokenize(@kind) ! $kind-labels(.), ', ')}</dd></div>
                <xsl:if test="r:assetType"><div><dt>Asset type</dt><dd>
                  <xsl:for-each select="r:assetType">
                    <xsl:variable name="t" select="f:asset-type(.)"/>
                    <a href="{($t/@rdf:about, 'http://purl.org/adms/assettype/' || .)[1]}" title="{$t/skos:definition[@xml:lang = 'en']}">{($t/skos:prefLabel[@xml:lang = 'en'], .)[1]}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div></xsl:if>
                <xsl:if test="r:publisher"><div><dt>Maintained by</dt><dd>{string-join(f:publishers(.), ', ')}</dd></div></xsl:if>
                <xsl:if test="r:datePublished"><div><dt>First published</dt><dd>{r:datePublished[1]}</dd></div></xsl:if>
                <xsl:if test="r:identifier"><div><dt>Standard</dt><dd>{string-join(r:identifier, ', ')}</dd></div></xsl:if>
                <xsl:if test="r:url"><div><dt>Website</dt><dd><a href="{r:url[1]}">{f:host(r:url[1])}</a></dd></div></xsl:if>
                <xsl:if test="r:documentation[not(*)]"><div><dt>Specification</dt><dd>
                  <xsl:for-each select="r:documentation[not(*)]">
                    <a href="{.}">{f:host(.)}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div></xsl:if>
                <xsl:variable name="sources" select="(r:software/r:codeRepository, r:distribution/r:accessUrl)"/>
                <xsl:if test="$sources"><div><dt>Source</dt><dd>
                  <xsl:for-each select="$sources">
                    <a href="{.}">{f:host(.)}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div></xsl:if>
                <xsl:if test="r:license[not(*)]"><div><dt>License</dt><dd>
                  <xsl:for-each select="r:license[not(*)]">
                    <a href="{.}">{replace(., '^https://spdx.org/licenses/', '')}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div></xsl:if>
              </dl>
            </div>
            <div class="panel">
              <h3>Classification</h3>
              <div class="group-label">Function</div>
              <div class="chips">
                <xsl:for-each select="f:functions(.)">
                  <a class="chip g-{f:group($F, .)}" href="../functions.html#{.}"><span class="dot"></span>{f:label($F, .)}</a>
                </xsl:for-each>
              </div>
              <xsl:if test="exists(f:domains(.))">
                <div class="group-label">Field</div>
                <div class="chips">
                  <xsl:for-each select="f:domains(.)">
                    <a class="chip plain" href="../domains.html#{.}">{f:label($D, f:group($D, .))}<xsl:if test="f:group($D, .) != ."> › {f:label($D, .)}</xsl:if></a>
                  </xsl:for-each>
                </div>
              </xsl:if>
              <xsl:if test="exists(f:pathways(.))">
                <div class="group-label">Pathway</div>
                <div class="chips">
                  <xsl:for-each select="f:pathways(.)">
                    <a class="chip pathway p-{.}" href="../pathway-{.}.html">{f:label($P, .)}</a>
                  </xsl:for-each>
                </div>
              </xsl:if>
              <xsl:if test="exists(f:subjects(.))">
                <div class="group-label">Subjects · UNESCO Thesaurus</div>
                <div class="chips">
                  <xsl:for-each select="f:subjects(.)">
                    <a class="chip plain ext" href="{replace(., '^http:', 'https:')}" rel="noopener">{f:subject-label(.)}</a>
                  </xsl:for-each>
                </div>
              </xsl:if>
            </div>
            <div class="panel">
              <h3>This record</h3>
              <div class="record-links" style="margin-top:14px">
                <a href="../records/{$key}.xml">View the XML record <span>.xml</span></a>
                <xsl:if test="f:type-group(.) = 'software'">
                  <a href="{$key}.codemeta.json">CodeMeta description <span>.json</span></a>
                </xsl:if>
                <a href="{$repo-url}/blob/main/records/{$key}.xml">See its history on GitHub <span>git</span></a>
                <a href="{$repo-url}/issues/new?title={encode-for-uri('Correction: ' || f:title(.))}&amp;body={encode-for-uri('What should be corrected in records/' || $key || '.xml?&#10;&#10;')}">Suggest a correction <span>→</span></a>
              </div>
              <div class="record-meta">
                Created {format-date(f:created(.), '[MNn] [D], [Y]')} ·
                updated {format-date(f:modified(.), '[MNn] [D], [Y]')}<br/>
                {if (f:draft(.)) then 'Draft: not yet reviewed by a curator.' else 'Reviewed by a curator.'}
                Format: <a href="../about.html#standards">markup-registry</a>.
              </div>
            </div>
          </aside>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Exports                                                      -->
  <!-- ============================================================ -->

  <!-- The whole catalogue as one registry element of the format, with every record as it is
       in records/ (with the three elements the catalogue added). -->
  <xsl:variable name="registry" as="document-node()">
    <xsl:document>
      <registry xmlns="urn:markup-registry" id="{$base}" xml:lang="en">
        <name>{$site-title}</name>
        <dateModified>{$last-modified}</dateModified>
        <description>{$tagline}</description>
        <url>{$base}</url>
        <publisher><organization><name>IOXML Catalog curators</name></organization></publisher>
        <language>en</language>
        <themeTaxonomy>{$base}vocab/functions</themeTaxonomy>
        <themeTaxonomy>{$base}vocab/domains</themeTaxonomy>
        <themeTaxonomy>{$base}vocab/pathways</themeTaxonomy>
        <themeTaxonomy>http://vocabularies.unesco.org/thesaurus</themeTaxonomy>
        <xsl:copy-of select="$entries" copy-namespaces="no"/>
      </registry>
    </xsl:document>
  </xsl:variable>

  <!-- The same, without the three elements the catalogue added to the format: the input of
       the format's own exports -->
  <xsl:mode name="strip-io" on-no-match="shallow-copy"/>
  <xsl:template match="r:lifecycle | r:statusNote | r:xmlRole" mode="strip-io"/>
  <xsl:template match="comment()[contains(., 'Added by the IOXML Catalog')]" mode="strip-io"/>

  <xsl:template name="export-registry">
    <xsl:result-document href="{$out}data/registry.xml" format="xml">
      <xsl:sequence select="$registry"/>
    </xsl:result-document>
    <!-- DCAT-AP 3 / ADMS 2, by the format's registry2dcat.xsl -->
    <xsl:variable name="plain" as="document-node()">
      <xsl:apply-templates select="$registry" mode="strip-io"/>
    </xsl:variable>
    <xsl:result-document href="{$out}data/catalog.rdf" method="text">
      <xsl:sequence select="transform(map {
          'stylesheet-location': $mr || 'xslt/registry2dcat.xsl',
          'source-node': $plain,
          'delivery-format': 'serialized' })?output"/>
    </xsl:result-document>
  </xsl:template>

  <!-- CodeMeta 4 (JSON-LD) for each software entry, by the format's registry2codemeta.xsl -->
  <xsl:template name="export-codemeta">
    <xsl:for-each select="f:with-type-group('software')">
      <xsl:variable name="plain" as="document-node()">
        <xsl:document><xsl:apply-templates select="." mode="strip-io"/></xsl:document>
      </xsl:variable>
      <xsl:result-document href="{$out}entry/{f:key(.)}.codemeta.json" method="text">
        <xsl:sequence select="transform(map {
            'stylesheet-location': $mr || 'xslt/registry2codemeta.xsl',
            'source-node': $plain,
            'delivery-format': 'serialized' })?output"/>
      </xsl:result-document>
    </xsl:for-each>
  </xsl:template>

  <xsl:template name="export-dc">
    <xsl:result-document href="{$out}data/dublin-core.xml" format="xml">
      <records xmlns:oai_dc="http://www.openarchives.org/OAI/2.0/oai_dc/">
        <xsl:for-each select="$entries">
          <oai_dc:dc>
            <dc:identifier>{@id}</dc:identifier>
            <dc:title>{f:title(.)}</dc:title>
            <xsl:for-each select="r:description"><dc:description>{.}</dc:description></xsl:for-each>
            <xsl:for-each select="f:publishers(.)"><dc:publisher>{.}</dc:publisher></xsl:for-each>
            <xsl:for-each select="r:datePublished"><dc:date>{.}</dc:date></xsl:for-each>
            <xsl:for-each select="tokenize(@kind)"><dc:type>{$kind-labels(.)}</dc:type></xsl:for-each>
            <xsl:for-each select="r:assetType"><dc:type>http://purl.org/adms/assettype/{.}</dc:type></xsl:for-each>
            <xsl:for-each select="f:functions(.)"><dc:subject>{f:label($F, .)}</dc:subject></xsl:for-each>
            <xsl:for-each select="f:domains(.)"><dc:subject>{f:label($D, .)}</dc:subject></xsl:for-each>
            <xsl:for-each select="f:subjects(.)"><dc:subject>{f:subject-label(.)}</dc:subject></xsl:for-each>
            <xsl:for-each select="r:url"><dc:relation>{.}</dc:relation></xsl:for-each>
            <xsl:for-each select="r:license[not(*)]"><dc:rights>{.}</dc:rights></xsl:for-each>
          </oai_dc:dc>
        </xsl:for-each>
      </records>
    </xsl:result-document>
  </xsl:template>

  <!-- RSS 2.0 (RSS Advisory Board specification). Dates use the RFC 822 format it requires. -->
  <xsl:function name="f:rfc822" as="xs:string">
    <xsl:param name="d" as="xs:anyAtomicType"/>
    <xsl:sequence select="format-date(xs:date(string($d)), '[FNn,3-3], [D01] [MNn,3-3] [Y0001]', 'en', (), ()) || ' 00:00:00 GMT'"/>
  </xsl:function>

  <xsl:template name="export-rss">
    <xsl:result-document href="{$out}rss.xml" format="xml">
      <rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom">
        <channel>
          <title>{$site-title}</title>
          <link>{$base}</link>
          <description>{$tagline}</description>
          <language>en</language>
          <lastBuildDate>{f:rfc822($last-modified)}</lastBuildDate>
          <atom:link href="{$base}rss.xml" rel="self" type="application/rss+xml"/>
          <xsl:for-each select="$entries">
            <xsl:sort select="f:created(.)" order="descending"/>
            <xsl:sort select="f:title(.)"/>
            <item>
              <title>{f:title(.)}</title>
              <link>{@id}.html</link>
              <guid isPermaLink="true">{@id}.html</guid>
              <pubDate>{f:rfc822(f:created(.))}</pubDate>
              <description>{r:description[1]}</description>
              <xsl:for-each select="f:functions(.)">
                <category domain="{$base}vocab/functions">{f:label($F, .)}</category>
              </xsl:for-each>
            </item>
          </xsl:for-each>
        </channel>
      </rss>
    </xsl:result-document>
  </xsl:template>

  <xsl:template name="export-atom">
    <xsl:result-document href="{$out}feed.xml" format="xml">
      <feed xmlns="http://www.w3.org/2005/Atom">
        <title>{$site-title}</title>
        <subtitle>{$tagline}</subtitle>
        <id>{$base}</id>
        <link rel="self" href="{$base}feed.xml"/>
        <link href="{$base}"/>
        <updated>{$last-modified}T00:00:00Z</updated>
        <author><name>IOXML Catalog curators</name></author>
        <xsl:for-each select="$entries">
          <xsl:sort select="f:created(.)" order="descending"/>
          <entry>
            <title>{f:title(.)}</title>
            <id>{@id}.html</id>
            <link href="{@id}.html"/>
            <updated>{f:modified(.)}T00:00:00Z</updated>
            <summary>{r:description[1]}</summary>
            <xsl:for-each select="f:functions(.)">
              <category term="{.}" label="{f:label($F, .)}" scheme="{$base}vocab/functions"/>
            </xsl:for-each>
          </entry>
        </xsl:for-each>
      </feed>
    </xsl:result-document>
  </xsl:template>

</xsl:stylesheet>
