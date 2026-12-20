<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — a curator action on a catalogue record (XSLT 3.0), following the curation
  policy (see README.md). Adds one change to the record's history, with today's date and the
  curator's profile URL. The rest of the file is kept byte for byte: the change is inserted into
  its text, before </record>, after the record has been read and checked as XML.

    saxon -it:main -xsl:xslt/curate.xsl file=file:///…/records/tei.xml action=review who=https://github.com/login

  action: review (change of type reviewed), offline or online.
  Run by build.sh (curate) for the workflow .github/workflows/curate.yml.
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:r="urn:markup-registry"
    xmlns="urn:markup-registry"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:output method="text" encoding="UTF-8"/>

  <xsl:param name="file" as="xs:string"/>
  <xsl:param name="action" as="xs:string"/>
  <xsl:param name="who" as="xs:string"/>
  <xsl:param name="today" as="xs:string"
             select="format-date(adjust-date-to-timezone(current-date(), xs:dayTimeDuration('PT0H')), '[Y0001]-[M01]-[D01]')"/>
  <xsl:variable name="type" select="map {'review': 'reviewed', 'offline': 'offline', 'online': 'online'}($action)"/>

  <xsl:template name="main">
    <xsl:if test="empty($type) or not(matches($who, '^https://[^\s&lt;&gt;&quot;&amp;$\\]+$'))">
      <xsl:message terminate="yes">curate.xsl needs action=review|offline|online and who=the curator's profile URL</xsl:message>
    </xsl:if>
    <xsl:if test="not(doc($file)/r:resource/r:record/r:change)">
      <xsl:message terminate="yes">Not a catalogue record: {$file}</xsl:message>
    </xsl:if>
    <xsl:variable name="text" select="unparsed-text($file)"/>
    <xsl:if test="count(tokenize($text, '&lt;/record&gt;')) != 2">
      <xsl:message terminate="yes">Expected one &lt;/record&gt; in {$file}</xsl:message>
    </xsl:if>
    <xsl:variable name="change">&lt;change date="{$today}" type="{$type}"&gt;&lt;person&gt;&lt;url&gt;{$who}&lt;/url&gt;&lt;/person&gt;&lt;/change&gt;</xsl:variable>
    <!-- one level deeper than </record>, on its own line -->
    <xsl:value-of select="replace($text, '\n([ \t]*)&lt;/record&gt;', '&#10;$1  ' || $change || '&#10;$1&lt;/record&gt;')"/>
  </xsl:template>

</xsl:stylesheet>
