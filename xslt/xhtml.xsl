<?xml version="1.0" encoding="UTF-8"?>
<!-- Moves the HTML elements of a page into the XHTML namespace. Used on the pages that
     XSLTForms compiles, so that every page of the site is XHTML. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
  <xsl:output method="xhtml" html-version="5" encoding="UTF-8" indent="no" omit-xml-declaration="yes"/>
  <xsl:mode on-no-match="shallow-copy"/>
  <!-- Browsers read script content raw: XSLTForms keeps instance data there as XML. -->
  <xsl:template match="script/text()">
    <xsl:value-of select="." disable-output-escaping="yes"/>
  </xsl:template>
  <xsl:template match="*[namespace-uri() = '']">
    <xsl:element name="{local-name()}" namespace="http://www.w3.org/1999/xhtml">
      <xsl:apply-templates select="@*, node()"/>
    </xsl:element>
  </xsl:template>
</xsl:stylesheet>
