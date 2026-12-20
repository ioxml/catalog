<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — XML project of the day (XSLT 3.0).

  Reads and rewrites daily/projects.xml, a markup-registry registry of the projects that can be
  the XML project of the day, and daily/candidates.xml, the projects found by the last search and
  not yet accepted. The curation policy applies (see README.md): each project's state is read from
  the history in its record, where every curator action is a change with the curator's profile URL:
    draft     accepted by a curator after a quick look (the search results are accepted in bulk)
    reviewed  checked by a curator: reviewed projects are shown before drafts
    offline   taken offline by a curator: never shown (until a change of type online)
  The date a project is shown is written into its record as <change type="shown" date="…"/>.

  Entry points, run by build.sh for the workflows in .github/workflows/:
    -it:pick    choose today's project (the next reviewed one not yet shown, else the next draft)
    -it:curate  action=review|offline|online for repo=owner/name (offline with no repo: the
                latest pick), who=the curator's profile URL
    -it:accept  move every project of daily/candidates.xml into daily/projects.xml, as drafts
                accepted by who, and empty daily/candidates.xml
    -it:search  write new candidates from GitHub search results into daily/candidates.xml:
                dir=folder of the JSON answers
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    xmlns:array="http://www.w3.org/2005/xpath-functions/array"
    xmlns:r="urn:markup-registry"
    xmlns:f="urn:ioxml:xslt-functions"
    xmlns="urn:markup-registry"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:output method="xml" encoding="UTF-8" indent="no" omit-xml-declaration="yes"/>
  <xsl:strip-space elements="*"/>

  <xsl:param name="src" as="xs:string" select="resolve-uri('../', static-base-uri())"/>
  <xsl:param name="today" as="xs:string"
             select="format-date(adjust-date-to-timezone(current-date(), xs:dayTimeDuration('PT0H')), '[Y0001]-[M01]-[D01]')"/>
  <xsl:param name="repo" as="xs:string" select="''"/>
  <xsl:param name="dir" as="xs:string" select="''"/>
  <xsl:param name="action" as="xs:string" select="''"/>
  <xsl:param name="who" as="xs:string" select="''"/>
  <!-- The search keeps this many projects waiting to be shown -->
  <xsl:param name="target" as="xs:integer" select="400"/>

  <xsl:variable name="base" select="string(doc($src || 'config.xml')/config/base-url)"/>
  <xsl:variable name="file" select="$src || 'daily/projects.xml'"/>
  <xsl:variable name="doc" select="doc($file)"/>
  <xsl:variable name="projects" select="$doc/r:registry/r:resource"/>
  <xsl:variable name="candidates-file" select="$src || 'daily/candidates.xml'"/>
  <xsl:variable name="candidates-doc" select="doc($candidates-file)"/>
  <xsl:variable name="waiting-candidates" select="$candidates-doc/r:registry/r:resource"/>

  <!-- owner/name of a project, from its repository address -->
  <xsl:function name="f:repo" as="xs:string">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="replace(string(($p/r:software/r:codeRepository, $p/r:url)[1]), '^https://github\.com/', '')"/>
  </xsl:function>
  <xsl:function name="f:shown" as="xs:string*">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="$p/r:record/r:change[@type = 'shown']/string(@date)"/>
  </xsl:function>
  <!-- draft, reviewed or offline, from the history (the curation policy) -->
  <xsl:function name="f:state" as="xs:string">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="if (($p/r:record/r:change[@type = ('offline', 'online')])[last()]/@type = 'offline') then 'offline'
                          else if ($p/r:record/r:change[@type = 'reviewed']) then 'reviewed' else 'draft'"/>
  </xsl:function>
  <!-- A change made by a curator, identified by the URL of their profile -->
  <xsl:function name="f:change" as="element(r:change)">
    <xsl:param name="type" as="xs:string"/>
    <change date="{$today}" type="{$type}"><person><url>{$who}</url></person></change>
  </xsl:function>

  <!-- The file is always written the same way: two spaces per level, one element per line,
       UTF-8 without an XML declaration -->
  <xsl:template match="document-node()" mode="pretty">
    <xsl:document>
      <xsl:for-each select="node()">
        <xsl:apply-templates select="." mode="pretty"/>
        <xsl:text>&#10;</xsl:text>
      </xsl:for-each>
    </xsl:document>
  </xsl:template>
  <xsl:template match="*" mode="pretty">
    <xsl:param name="indent" select="''"/>
    <xsl:copy>
      <xsl:copy-of select="@*"/>
      <xsl:choose>
        <xsl:when test="*">
          <xsl:for-each select="node()">
            <xsl:text>&#10;{$indent}  </xsl:text>
            <xsl:apply-templates select="." mode="pretty">
              <xsl:with-param name="indent" select="$indent || '  '"/>
            </xsl:apply-templates>
          </xsl:for-each>
          <xsl:text>&#10;{$indent}</xsl:text>
        </xsl:when>
        <xsl:otherwise><xsl:copy-of select="node()"/></xsl:otherwise>
      </xsl:choose>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="comment() | processing-instruction() | text()" mode="pretty">
    <xsl:copy-of select="."/>
  </xsl:template>
  <xsl:function name="f:write" as="document-node()">
    <xsl:param name="d" as="document-node()"/>
    <xsl:apply-templates select="$d" mode="pretty"/>
  </xsl:function>

  <!-- Identity: comments, the curators' edits and the order of the file are kept -->
  <xsl:mode on-no-match="shallow-copy"/>
  <xsl:mode name="pick" on-no-match="shallow-copy"/>
  <xsl:mode name="curate" on-no-match="shallow-copy"/>
  <xsl:mode name="accept" on-no-match="shallow-copy"/>
  <xsl:mode name="search" on-no-match="shallow-copy"/>

  <!-- ============================================================ -->
  <!-- pick                                                         -->
  <!-- ============================================================ -->
  <xsl:template name="pick">
    <xsl:variable name="done" select="$projects[f:shown(.) = $today]"/>
    <xsl:variable name="next" select="(
        $projects[f:state(.) = 'reviewed'][empty(f:shown(.))],
        $projects[f:state(.) = 'draft'][empty(f:shown(.))])[1]"/>
    <xsl:choose>
      <xsl:when test="exists($done)">
        <xsl:message>Already picked for {$today}: {f:repo($done[1])}</xsl:message>
        <xsl:sequence select="f:write($doc)"/>
      </xsl:when>
      <xsl:when test="empty($next)">
        <xsl:message>No project left to show: run the search and accept its candidates.</xsl:message>
        <xsl:sequence select="f:write($doc)"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:message>Project of the day for {$today}: {f:repo($next)} ({f:state($next)})</xsl:message>
        <xsl:variable name="d" as="document-node()">
          <xsl:apply-templates select="$doc" mode="pick">
            <xsl:with-param name="next" select="$next" tunnel="yes"/>
          </xsl:apply-templates>
        </xsl:variable>
        <xsl:sequence select="f:write($d)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template match="r:resource/r:record" mode="pick">
    <xsl:param name="next" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@*, node()" mode="pick"/>
      <xsl:if test=".. is $next"><change date="{$today}" type="shown"/></xsl:if>
    </xsl:copy>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- curate: review, take offline, put back online                -->
  <!-- ============================================================ -->
  <xsl:template name="curate">
    <xsl:variable name="type" select="map {'review': 'reviewed', 'offline': 'offline', 'online': 'online'}($action)"/>
    <xsl:if test="empty($type) or not(starts-with($who, 'https://'))">
      <xsl:message terminate="yes">curate needs action=review|offline|online and who=the curator's profile URL</xsl:message>
    </xsl:if>
    <xsl:variable name="latest" as="element(r:resource)*">
      <xsl:perform-sort select="$projects[exists(f:shown(.))]">
        <xsl:sort select="max(f:shown(.))" order="descending"/>
      </xsl:perform-sort>
    </xsl:variable>
    <xsl:variable name="p" select="if (normalize-space($repo) = '' and $action = 'offline') then $latest[1]
                                   else $projects[lower-case(f:repo(.)) = lower-case(normalize-space($repo))][1]"/>
    <xsl:if test="empty($p)">
      <xsl:message terminate="yes">Not in daily/projects.xml: {if ($repo = '') then 'no project has been shown yet' else $repo}</xsl:message>
    </xsl:if>
    <xsl:message>{f:repo($p)}: {$type}, by {$who}</xsl:message>
    <xsl:variable name="d" as="document-node()">
      <xsl:apply-templates select="$doc" mode="curate">
        <xsl:with-param name="p" select="$p" tunnel="yes"/>
        <xsl:with-param name="type" select="$type" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:variable>
    <xsl:sequence select="f:write($d)"/>
  </xsl:template>

  <xsl:template match="r:resource/r:record" mode="curate">
    <xsl:param name="p" tunnel="yes"/>
    <xsl:param name="type" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@*, node()" mode="curate"/>
      <xsl:if test=".. is $p"><xsl:sequence select="f:change($type)"/></xsl:if>
    </xsl:copy>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- accept: the search results, in bulk, as drafts               -->
  <!-- ============================================================ -->
  <xsl:template name="accept">
    <xsl:if test="not(starts-with($who, 'https://'))">
      <xsl:message terminate="yes">accept needs who=the curator's profile URL</xsl:message>
    </xsl:if>
    <xsl:if test="empty($waiting-candidates)">
      <xsl:message terminate="yes">daily/candidates.xml holds no project to accept.</xsl:message>
    </xsl:if>
    <xsl:message>{count($waiting-candidates)} candidates accepted as drafts, by {$who}</xsl:message>
    <xsl:variable name="d" as="document-node()">
      <xsl:apply-templates select="$doc" mode="accept"/>
    </xsl:variable>
    <xsl:sequence select="f:write($d)"/>
    <!-- candidates.xml keeps its name and description, and no project -->
    <xsl:result-document href="{$candidates-file}.new">
      <xsl:variable name="c" as="document-node()">
        <xsl:document>
          <xsl:for-each select="$candidates-doc/node()">
            <xsl:choose>
              <xsl:when test="self::r:registry">
                <xsl:copy><xsl:copy-of select="@*, node() except r:resource"/></xsl:copy>
              </xsl:when>
              <xsl:otherwise><xsl:copy-of select="."/></xsl:otherwise>
            </xsl:choose>
          </xsl:for-each>
        </xsl:document>
      </xsl:variable>
      <xsl:sequence select="f:write($c)"/>
    </xsl:result-document>
  </xsl:template>

  <xsl:template match="r:registry" mode="accept">
    <xsl:copy>
      <xsl:apply-templates select="@*, node()" mode="accept"/>
      <xsl:apply-templates select="$waiting-candidates" mode="accepted"/>
    </xsl:copy>
  </xsl:template>
  <xsl:mode name="accepted" on-no-match="shallow-copy"/>
  <xsl:template match="r:record" mode="accepted">
    <xsl:copy>
      <xsl:apply-templates select="@*, node() except (r:change, comment())" mode="accepted"/>
      <xsl:sequence select="f:change('draft')"/>
    </xsl:copy>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- search                                                       -->
  <!-- ============================================================ -->

  <!-- Catalogue entries a GitHub topic points to ("Built on"); a topic that is an entry's key
       points to that entry, these are the other spellings. -->
  <xsl:variable name="aliases" as="map(xs:string, xs:string)" select="map {
      'relaxng': 'relax-ng', 'existdb': 'exist-db', 'exist': 'exist-db', 'xml-schema': 'xsd',
      'xmlschema': 'xsd', 'xsl': 'xslt', 'xslt3': 'xslt', 'xslt-3': 'xslt', 'xslt2': 'xslt',
      'tei-xml': 'tei', 'tei-c': 'tei', 'odd': 'tei-odd', 'docbook-xml': 'docbook', 'dita-ot': 'dita',
      'xslfo': 'xsl-fo', 'xquery3': 'xquery', 'marc-xml': 'marcxml', 'music-encoding': 'mei' }"/>
  <!-- Entries too general to say what a project is built on, and topics that mean something
       else on GitHub too (game mods, a baseball team, a finance protocol…) -->
  <xsl:variable name="too-general" select="('xml', 'xml-infoset', 'xml-namespaces', 'xhtml', 'rss', 'atom', 'svg',
      'mods', 'mets', 'alto', 'lido', 'ead')"/>
  <!-- Topics that make a project an XML project, whatever its programming language -->
  <xsl:variable name="xml-topics" select="('tei', 'tei-xml', 'tei-odd', 'mei', 'dita', 'dita-ot', 'docbook', 'xbrl',
      'musicxml', 'xforms', 'schematron', 'relaxng', 'relax-ng', 'xproc', 's1000d', 'jats', 'ead', 'mets', 'mods',
      'xslt', 'xslt3', 'xslt-3', 'xquery', 'basex', 'exist-db', 'existdb', 'saxon',
      'premis', 'marcxml', 'ubl', 'xliff', 'xsl-fo', 'ttml')"/>
  <!-- Topics that count only for a project whose name says XML (pugixml, fast-xml-parser…): many
       other projects list them among other formats (xml, xpath and mathml are also used for HTML) -->
  <xsl:variable name="weak-topics" select="('xml', 'xpath', 'xsd', 'xml-schema', 'mathml')"/>
  <xsl:variable name="xml-languages" select="('XSLT', 'XQuery', 'XProc', 'XML')"/>

  <xsl:variable name="keys" select="collection($src || 'records?select=*.xml')/r:resource/@id
                                    ! substring-after(., $base || 'entry/')"/>

  <xsl:function name="f:built-on" as="xs:string*">
    <xsl:param name="item" as="map(*)"/>
    <xsl:variable name="from-topics" select="$item?topics?* ! (if (map:contains($aliases, .)) then $aliases(.) else .)"/>
    <xsl:variable name="from-language" select="lower-case(string($item?language))[. = ('xslt', 'xquery')]"/>
    <xsl:sequence select="distinct-values(($from-topics, $from-language))[. = $keys][not(. = $too-general)]"/>
  </xsl:function>

  <!-- How much a project is about XML: 2 its language or a vocabulary topic, 1 its name only,
       0 not enough (then it is left out). GitHub sometimes counts a repository as XSLT for a few
       stray files, so the language counts only when the project also speaks of XML technologies. -->
  <xsl:function name="f:xml-level" as="xs:integer">
    <xsl:param name="i" as="map(*)"/>
    <xsl:variable name="text" select="string-join(($i?name, $i?description, $i?topics?*), ' ')"/>
    <xsl:sequence select="
        if ($i?topics?* = $xml-topics) then 2
        else if (string($i?language) = $xml-languages
                 and matches($text, 'xml|xsl|xquery|xpath|xproc|schema|stylesheet|transform|saxon|basex|exist|tei|dita|docbook|jats|mei|odd', 'i')) then 2
        else if ($i?topics?* = $weak-topics and matches($i?name, 'xml|xpath|xsd|xsl|xquery|mathml', 'i')) then 1
        else 0"/>
  </xsl:function>

  <xsl:function name="f:qualifies" as="xs:boolean">
    <xsl:param name="i" as="map(*)"/>
    <xsl:variable name="desc" select="normalize-space(string($i?description))"/>
    <xsl:variable name="spdx" select="string($i?license?spdx_id)"/>
    <xsl:sequence select="
        string-length($desc) ge 20
        and $spdx != '' and not($spdx = ('NOASSERTION', 'NONE'))
        and not($i?fork) and not($i?archived)
        and $i?stargazers_count ge 5
        and not(matches($i?name, '^awesome', 'i'))
        and f:xml-level($i) gt 0"/>
  </xsl:function>

  <xsl:template name="search">
    <xsl:variable name="items" as="map(*)*"
        select="uri-collection($dir || '?select=*.json') ! json-doc(.)?items?*"/>
    <xsl:variable name="known" select="($projects, $waiting-candidates) ! lower-case(f:repo(.))"/>
    <!-- One per repository, the strict rules, nothing already in the file -->
    <xsl:variable name="candidates" as="map(*)*">
      <xsl:for-each-group select="$items" group-by="lower-case(?full_name)">
        <xsl:if test="not(current-grouping-key() = $known) and f:qualifies(.)">
          <xsl:sequence select="."/>
        </xsl:if>
      </xsl:for-each-group>
    </xsl:variable>
    <!-- At most two projects per owner, counting those already in the file -->
    <xsl:variable name="per-owner" as="map(*)*">
      <xsl:for-each-group select="$candidates" group-by="lower-case(?owner?login)">
        <xsl:variable name="already" select="count($known[substring-before(., '/') = current-grouping-key()])"/>
        <xsl:sequence select="(sort(current-group(), (), function($i) { - $i?stargazers_count }))[position() le 2 - $already]"/>
      </xsl:for-each-group>
    </xsl:variable>
    <!-- Variety: take turns between what the projects are built on (TEI, DITA, XSLT…),
         the most starred first within each, projects about XML before the XML libraries -->
    <xsl:variable name="ordered" as="map(*)*">
      <xsl:variable name="ranked" as="map(*)*">
        <xsl:for-each-group select="$per-owner" group-by="(f:built-on(.), lower-case(string(?language)))[1]">
          <xsl:for-each select="sort(current-group(), (), function($i) { - $i?stargazers_count })">
            <xsl:sequence select="map:put(., 'rank', position())"/>
          </xsl:for-each>
        </xsl:for-each-group>
      </xsl:variable>
      <!-- Projects about XML first (level 2), then the XML libraries (level 1) -->
      <xsl:sequence select="sort($ranked, (), function($i) { (- f:xml-level($i), $i?rank, - $i?stargazers_count) })"/>
    </xsl:variable>
    <xsl:variable name="waiting" select="count($projects[f:state(.) != 'offline'][empty(f:shown(.))]) + count($waiting-candidates)"/>
    <xsl:variable name="add" select="$ordered[position() le $target - $waiting]"/>
    <xsl:message>{count($items)} search results, {count($candidates)} new projects pass the rules, {count($per-owner)} after the limit per owner; {$waiting} already waiting, {count($add)} new candidates.</xsl:message>
    <xsl:variable name="d" as="document-node()">
      <xsl:apply-templates select="$candidates-doc" mode="search">
        <xsl:with-param name="add" select="$add" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:variable>
    <xsl:sequence select="f:write($d)"/>
  </xsl:template>

  <xsl:template match="r:registry" mode="search">
    <xsl:param name="add" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@*, node()" mode="search"/>
      <xsl:for-each select="$add">
        <xsl:call-template name="project"><xsl:with-param name="i" select="."/></xsl:call-template>
      </xsl:for-each>
    </xsl:copy>
  </xsl:template>

  <!-- One search result as a markup-registry record -->
  <xsl:template name="project">
    <xsl:param name="i" as="map(*)"/>
    <resource id="{$i?html_url}" kind="software" xml:lang="en">
      <name>{$i?name}</name>
      <description>{normalize-space($i?description)}</description>
      <url>{$i?html_url}</url>
      <publisher>
        <xsl:element name="{if ($i?owner?type = 'Organization') then 'organization' else 'person'}">
          <name>{$i?owner?login}</name>
          <url>{$i?owner?html_url}</url>
        </xsl:element>
      </publisher>
      <license>https://spdx.org/licenses/{$i?license?spdx_id}</license>
      <xsl:if test="exists($i?topics?*)">
        <keywords><xsl:for-each select="$i?topics?*"><keyword>{.}</keyword></xsl:for-each></keywords>
      </xsl:if>
      <xsl:for-each select="f:built-on($i)">
        <conformsTo>{$base}entry/{.}</conformsTo>
      </xsl:for-each>
      <software>
        <xsl:if test="string($i?language) != ''"><programmingLanguage>{$i?language}</programmingLanguage></xsl:if>
        <codeRepository>{$i?html_url}</codeRepository>
      </software>
      <record>
        <!-- found by the search; accepting it replaces this change with a draft by a curator -->
        <change date="{$today}" type="found"/>
      </record>
    </resource>
  </xsl:template>

</xsl:stylesheet>
