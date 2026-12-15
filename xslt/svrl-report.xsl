<?xml version="1.0" encoding="UTF-8"?>
<!-- Prints Schematron failures (SVRL) as readable lines for the build log. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:svrl="http://purl.oclc.org/dsdl/svrl" expand-text="yes">
  <xsl:output method="text"/>
  <xsl:template match="/">
    <xsl:for-each select="//svrl:failed-assert">
      <xsl:text>      - {normalize-space(svrl:text)}&#10;</xsl:text>
    </xsl:for-each>
  </xsl:template>
</xsl:stylesheet>
