<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — XML project of the day on the website (included by site.xsl).

  Reads daily/projects.xml (see xslt/daily.xsl). The card on the home page shows the latest
  project picked, unless a curator rejected it; daily.html lists the past picks.
  The card can be switched off: build.sh passes daily=off when PROJECT_OF_THE_DAY is "off"
  (in .github/workflows/pages.yml) or when daily/projects.xml is not valid.
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:r="urn:markup-registry"
    xmlns:f="urn:ioxml:xslt-functions"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:param name="daily" as="xs:string" select="'on'"/>

  <xsl:variable name="daily-file" select="$src || 'daily/projects.xml'"/>
  <xsl:variable name="daily-projects" as="element(r:resource)*"
      select="if ($daily = 'on' and doc-available($daily-file)) then doc($daily-file)/r:registry/r:resource else ()"/>

  <xsl:function name="f:pick-date" as="xs:date?">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="max($p/r:record/r:change[@type = 'shown']/xs:date(@date))"/>
  </xsl:function>
  <xsl:function name="f:pick-repo" as="xs:string">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="replace(string(($p/r:software/r:codeRepository, $p/r:url)[1]), '^https://github\.com/', '')"/>
  </xsl:function>
  <xsl:function name="f:pick-curation" as="xs:string">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:sequence select="(normalize-space($p/r:curation)[. != ''], 'pending')[1]"/>
  </xsl:function>

  <!-- Every project shown so far, the latest first -->
  <xsl:variable name="picks" as="element(r:resource)*">
    <xsl:perform-sort select="$daily-projects[exists(f:pick-date(.))]">
      <xsl:sort select="f:pick-date(.)" order="descending"/>
    </xsl:perform-sort>
  </xsl:variable>
  <!-- Today's card: the latest pick, gone if a curator rejected it -->
  <xsl:variable name="todays-pick" select="$picks[1][f:pick-curation(.) != 'rejected']"/>
  <xsl:variable name="past-picks" select="$picks[f:pick-curation(.) != 'rejected']"/>

  <!-- Chips: language, licence, and the catalogue entries the project is built on -->
  <xsl:template name="pick-chips">
    <xsl:param name="p" as="element(r:resource)"/>
    <xsl:param name="root" select="''"/>
    <xsl:variable name="built-on" select="$p/r:conformsTo[starts-with(., $entry-base)]
                                          ! f:entry(substring-after(., $entry-base))"/>
    <div class="chips">
      <xsl:for-each select="$p/r:software/r:programmingLanguage">
        <span class="chip plain">{.}</span>
      </xsl:for-each>
      <xsl:for-each select="$p/r:license[contains(., 'spdx.org/licenses/')]">
        <span class="chip plain" title="Licence">{substring-after(., 'spdx.org/licenses/')}</span>
      </xsl:for-each>
      <xsl:if test="exists($built-on)">
        <span class="built-on">Built on</span>
        <xsl:for-each select="$built-on">
          <xsl:call-template name="entry-chip">
            <xsl:with-param name="e" select="."/>
            <xsl:with-param name="root" select="$root"/>
          </xsl:call-template>
        </xsl:for-each>
      </xsl:if>
    </div>
  </xsl:template>

  <!-- The card on the home page, below the search -->
  <xsl:template name="pick-card">
    <xsl:for-each select="$todays-pick">
      <xsl:variable name="full" select="f:pick-repo(.)"/>
      <xsl:variable name="hide-url" select="$repo-url || '/issues/new?title=' || encode-for-uri('Hide pick: ' || $full)
          || '&amp;body=' || encode-for-uri('Opening this issue hides ' || $full || ' from the home page of the IOXML Catalog '
          || '(XML project of the day), if you are a curator. If you are not, a curator will read it.'
          || codepoints-to-string(10) || codepoints-to-string(10) || 'Why (optional): ')"/>
      <article class="pick" aria-label="XML project of the day">
        <div class="pick-label">XML project of the day <span>{format-date(f:pick-date(.), '[D] [MNn] [Y]')}</span></div>
        <h3><a href="{r:url[1]}">{r:name[1]}</a><small>{$full}</small></h3>
        <p>{r:description[1]}</p>
        <xsl:call-template name="pick-chips"><xsl:with-param name="p" select="."/></xsl:call-template>
        <div class="pick-links">
          <a class="go" href="{r:url[1]}">View the project →</a>
          <a class="past" href="daily.html">Past picks →</a>
        </div>
        <div class="pick-hide">
          {if (f:pick-curation(.) = 'approved') then 'Chosen by a curator.' else 'Chosen automatically from public repositories.'}
          <a href="{$hide-url}">Hide this pick</a> (curators only)
        </div>
      </article>
    </xsl:for-each>
  </xsl:template>

  <!-- daily.html: the past picks -->
  <xsl:template name="daily-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'daily.html'"/>
      <xsl:with-param name="title" select="'XML project of the day'"/>
      <xsl:with-param name="description" select="'One open-source project built with XML technologies, every day.'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Past picks</div>
            <h1>XML project of the day</h1>
            <p class="lede">Every day the home page shows one open-source project built with XML
              technologies: XSLT, XQuery, schemas, or a vocabulary from the catalogue. Projects are found
              on GitHub with strict rules (a description, a licence, recent activity), and curators can
              approve them, or hide one the same day.</p>
          </div>
        </div>
        <section class="block">
          <div class="wrap">
            <xsl:choose>
              <xsl:when test="empty($past-picks)">
                <p class="result-count">No project has been picked yet.</p>
              </xsl:when>
              <xsl:otherwise>
                <div class="cards">
                  <xsl:for-each select="$past-picks">
                    <article class="card pick-past">
                      <div class="type-line">{format-date(f:pick-date(.), '[D] [MNn] [Y]')}</div>
                      <h3><a href="{r:url[1]}">{r:name[1]}</a></h3>
                      <div class="alt">{f:pick-repo(.)}</div>
                      <p class="desc">{r:description[1]}</p>
                      <xsl:call-template name="pick-chips"><xsl:with-param name="p" select="."/></xsl:call-template>
                    </article>
                  </xsl:for-each>
                </div>
              </xsl:otherwise>
            </xsl:choose>
            <p class="pick-data">The candidates and the curators' choices are in one file,
              <a href="data/projects.xml">projects.xml</a>, in the markup-registry format.</p>
          </div>
        </section>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

</xsl:stylesheet>
