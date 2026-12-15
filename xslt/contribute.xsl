<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog: the "Suggest an application" page, written in XForms 1.1.

  This module writes an XHTML + XForms document into _build/. build.sh then runs it
  through XSLTForms (xsltforms.xsl, with Saxon) to produce _site/contribute.html, so
  browsers never need their own XSLT engine.

  The record being written is an XForms instance shaped like a record of the catalogue:
  a resource of the markup-registry format, with the three elements the catalogue adds. A second
  instance holds the vocabularies, generated here from vocab/*.rdf and the format's ADMS file. Braces in
  XForms attribute value templates are doubled ({{ }}) because this is XSLT.
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:xf="http://www.w3.org/2002/xforms"
    xmlns:ev="http://www.w3.org/2001/xml-events"
    xmlns:r="urn:markup-registry"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:skos="http://www.w3.org/2004/02/skos/core#"
    xmlns:f="urn:ioxml:xslt-functions"
    exclude-result-prefixes="#all"
    expand-text="yes">


  <!-- XPath (for XForms) that turns a ' '-separated list of ids into a test on @id -->
  <xsl:function name="f:picked" as="xs:string">
    <xsl:param name="list" as="xs:string"/>
    <xsl:sequence select="'contains(concat('' '', ' || $list || ', '' ''), concat('' '', @id, '' ''))'"/>
  </xsl:function>

  <!-- Kinds offered by the form: those of the markup-registry format -->
  <xsl:variable name="kind-options" select="(['markupLanguage', 'Markup language'], ['specification', 'Specification'],
      ['application software', 'Software application'], ['software', 'Software library or component'],
      ['webApplication', 'Web application'], ['webApi', 'Web API'])"/>

  <!-- ============================================================ -->
  <!-- Model                                                        -->
  <!-- ============================================================ -->

  <xsl:template name="contribute-model">
    <xf:model id="m">

      <!-- The record being written: a resource of the markup-registry format, with the three
           elements the catalogue adds (after the comment). Empty parts are left out of the output. -->
      <xf:instance id="rec">
        <resource xmlns="urn:markup-registry" id="" kind="markupLanguage" xml:lang="en">
          <name/>
          <alternateName/>
          <assetType/>
          <description/>
          <url/>
          <documentation/>
          <publisher><organization><name/></organization></publisher>
          <datePublished/>
          <identifier schemaAgency=""/>
          <license/>
          <status/>
          <software><codeRepository/></software>
          <distribution><name>Source repository</name><accessUrl/></distribution>
          <xsl:comment> Added by the IOXML Catalog: not part of the markup-registry format (see schema/ioxml-catalog.rng) </xsl:comment>
          <lifecycle/>
          <statusNote/>
          <xmlRole>primary</xmlRole>
          <record>
            <language>en</language>
            <change date="" type="created"/>
          </record>
        </resource>
      </xf:instance>

      <!-- New rows for the repeats -->
      <xf:instance id="tpl">
        <tpl xmlns="">
          <publisher xmlns="urn:markup-registry"><organization><name/></organization></publisher>
          <identifier xmlns="urn:markup-registry" schemaAgency=""/>
        </tpl>
      </xf:instance>

      <!-- Choices and working values that are not part of the record as such -->
      <xf:instance id="ui">
        <ui xmlns="" functions="" domains="">
          <nl/>
          <fsel>
            <xsl:for-each select="f:top($F)"><g id="{f:id(.)}"/></xsl:for-each>
          </fsel>
          <dsel>
            <xsl:for-each select="f:top($D)"><g id="{f:id(.)}"/></xsl:for-each>
          </dsel>
          <pathways/>
          <status>active</status>
          <spdx/>
          <repo/>
          <contributor/>
          <comment/>
          <paste/>
          <wrapped/>
          <xml/>
          <problems/>
          <tried>false</tried>
          <unknown/>
          <pastemsg/>
          <pasteok>false</pasteok>
          <today/>
        </ui>
      </xf:instance>

      <!-- Vocabularies: kinds of the format, ADMS asset types from the format's ADMS file,
           and the catalogue's schemes from vocab/*.rdf, each concept with its theme IRI -->
      <xf:instance id="vocab">
        <vocab xmlns="">
          <kinds>
            <xsl:for-each select="$kind-options"><i id="{?1}" label="{?2}"/></xsl:for-each>
          </kinds>
          <assettypes>
            <xsl:for-each select="$ADMS//*[skos:inScheme/@rdf:resource = 'http://purl.org/adms/assettype/1.0']">
              <xsl:sort select="skos:prefLabel[@xml:lang = 'en']"/>
              <i id="{skos:notation}" label="{skos:prefLabel[@xml:lang = 'en']}"/>
            </xsl:for-each>
          </assettypes>
          <functions>
            <xsl:for-each select="f:top($F)">
              <g id="{f:id(.)}" label="{skos:prefLabel}">
                <xsl:for-each select="f:children($F, f:id(.))">
                  <i id="{f:id(.)}" label="{skos:prefLabel}"><theme xmlns="urn:markup-registry">{$base}vocab/functions#{f:id(.)}</theme></i>
                </xsl:for-each>
              </g>
            </xsl:for-each>
          </functions>
          <domains>
            <xsl:for-each select="f:top($D)">
              <g id="{f:id(.)}" label="{skos:prefLabel}">
                <!-- the field as a whole, then its areas -->
                <i id="{f:id(.)}" label="General"><theme xmlns="urn:markup-registry">{$base}vocab/domains#{f:id(.)}</theme></i>
                <xsl:for-each select="f:children($D, f:id(.))">
                  <i id="{f:id(.)}" label="{skos:prefLabel}"><theme xmlns="urn:markup-registry">{$base}vocab/domains#{f:id(.)}</theme></i>
                </xsl:for-each>
              </g>
            </xsl:for-each>
          </domains>
          <pathways>
            <xsl:for-each select="f:top($P)">
              <i id="{f:id(.)}" label="{skos:prefLabel}"><theme xmlns="urn:markup-registry">{$base}vocab/pathways#{f:id(.)}</theme></i>
            </xsl:for-each>
          </pathways>
          <statuses>
            <xsl:for-each select="f:top($S)">
              <i id="{f:id(.)}" label="{skos:prefLabel}"/>
            </xsl:for-each>
          </statuses>
          <roles>
            <i id="primary" label="Yes, XML is the main format"/>
            <i id="oneOfSeveral" label="XML is one of several formats"/>
          </roles>
        </vocab>
      </xf:instance>

      <xf:instance id="out"><out xmlns=""/></xf:instance>
      <!-- XPath string literals cannot hold a line break here, so one is taken from serialize() -->
      <xf:instance id="nlsrc"><a xmlns=""><b/></a></xf:instance>
      <xf:bind ref="instance('ui')/nl" calculate="substring(substring-after(serialize(instance('nlsrc'), 'application/xml', 'yes'), '/&gt;'), 1, 1)"/>
      <xf:instance id="pasted"><none xmlns=""/></xf:instance>

      <!-- Rules (they mirror schema/ioxml-catalog.rng and schema/ioxml-catalog.sch) -->
      <xf:bind ref="instance('ui')/@functions" calculate="normalize-space(string-join(../fsel/g, ' '))"/>
      <xf:bind ref="instance('ui')/@domains" calculate="normalize-space(string-join(../dsel/g, ' '))"/>
      <xf:bind ref="instance('ui')/spdx"
               constraint=". = '' or translate(., 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-+', '') = ''"/>
      <xf:bind ref="instance('ui')/repo" constraint=". = '' or starts-with(., 'https://') or starts-with(., 'http://')"/>
      <xf:bind ref="instance('rec')">
        <xf:bind ref="r:name" required="true()"/>
        <xf:bind ref="r:description" required="true()"/>
        <xf:bind ref="@kind" required="true()" constraint=". = instance('vocab')/kinds/i/@id"/>
        <xf:bind ref="r:publisher[1]/r:organization/r:name" required="true()"/>
        <xf:bind ref="r:datePublished"
                 constraint=". = '' or (translate(., '0123456789', '') = '' and string-length(.) = 4)
                             or (translate(., '0123456789', '') = '--' and string-length(.) = 10)"/>
        <xf:bind ref="r:url | r:documentation"
                 constraint=". = '' or starts-with(., 'https://') or starts-with(., 'http://')"/>
        <!-- The agency of a standard number is its first word: ISO, IEC, W3C… (IETF for an RFC) -->
        <xf:bind ref="r:identifier/@schemaAgency"
                 calculate="if(starts-with(normalize-space(..), 'RFC'), 'IETF',
                               if(contains(normalize-space(..), ' '), substring-before(normalize-space(..), ' '), ''))"/>
        <xf:bind ref="r:statusNote" required="instance('ui')/status != 'active'"/>
      </xf:bind>
      <xf:bind ref="instance('ui')/problems" calculate="concat(
          if(normalize-space(instance('rec')/r:name) = '', concat('• the name', instance('ui')/nl), ''),
          if(normalize-space(instance('rec')/r:description) = '', concat('• what it is for', instance('ui')/nl), ''),
          if(normalize-space(instance('rec')/r:publisher[1]/r:organization/r:name) = '', concat('• who maintains it', instance('ui')/nl), ''),
          if(../@functions = '', concat('• at least one technical function', instance('ui')/nl), ''),
          if(instance('ui')/status != 'active' and normalize-space(instance('rec')/r:statusNote) = '',
             concat('• a note on its status (it is not marked active)', instance('ui')/nl), ''),
          if((normalize-space(instance('rec')/r:url) != '' and not(starts-with(normalize-space(instance('rec')/r:url), 'http')))
             or (normalize-space(instance('rec')/r:documentation) != '' and not(starts-with(normalize-space(instance('rec')/r:documentation), 'http')))
             or (normalize-space(instance('ui')/repo) != '' and not(starts-with(normalize-space(instance('ui')/repo), 'http'))),
             concat('• web addresses that start with https://', instance('ui')/nl), ''),
          if(instance('rec')/r:datePublished != '' and string-length(instance('rec')/r:datePublished) != 4
             and string-length(instance('rec')/r:datePublished) != 10, concat('• a year like 2004 for first publication', instance('ui')/nl), ''))"/>

      <!-- The text sent when pasting: wrap a fragment in <resource>, add missing namespace declarations -->
      <xf:bind ref="instance('ui')/wrapped" calculate="replace(
          if(starts-with(replace(../paste, '^[^&lt;]*(&lt;[?!][^&gt;]*&gt;[^&lt;]*)*', ''), '&lt;resource'),
             replace(../paste, '^[^&lt;]*(&lt;[?!][^&gt;]*&gt;[^&lt;]*)*', ''),
             concat('&lt;resource&gt;', ../paste, '&lt;/resource&gt;')),
          '^&lt;resource',
          concat('&lt;resource',
            if(contains(../paste, 'xmlns=&quot;urn:markup-registry&quot;'), '', ' xmlns=&quot;urn:markup-registry&quot;')))"/>

      <!-- Start: today's date in the record -->
      <xf:action ev:event="xforms-ready">
        <xf:setvalue ref="instance('ui')/today" value="substring(local-date(), 1, 10)"/>
        <xf:setvalue ref="instance('rec')/r:record/r:change/@date" value="instance('ui')/today"/>
        <xf:dispatch name="ioxml-build" targetid="m"/>
      </xf:action>

      <!-- Build the output record from the form: copy, add the themes, status and links,
           drop empty parts, serialize -->
      <xf:action ev:event="ioxml-build">
        <xf:insert ref="instance('out')" origin="instance('rec')"/>
        <xf:insert if="instance('vocab')/pathways/i[{f:picked('instance(''ui'')/pathways')}]" ref="instance('out')/r:publisher[last()]" position="after"
                   origin="instance('vocab')/pathways/i[{f:picked('instance(''ui'')/pathways')}]/r:theme"/>
        <xf:insert if="instance('vocab')/domains/g/i[{f:picked('instance(''ui'')/@domains')}]" ref="instance('out')/r:publisher[last()]" position="after"
                   origin="instance('vocab')/domains/g/i[{f:picked('instance(''ui'')/@domains')}]/r:theme"/>
        <xf:insert if="instance('vocab')/functions/g/i[{f:picked('instance(''ui'')/@functions')}]" ref="instance('out')/r:publisher[last()]" position="after"
                   origin="instance('vocab')/functions/g/i[{f:picked('instance(''ui'')/@functions')}]/r:theme"/>
        <xf:setvalue ref="instance('out')/@id"
                     value="concat('{$base}entry/', replace(replace(lower-case(normalize-space(../r:name)), '[^a-z0-9]+', '-'), '^-+|-+$', ''))"/>
        <xf:setvalue ref="instance('out')/r:license"
                     value="if(normalize-space(instance('ui')/spdx) != '', concat('https://spdx.org/licenses/', normalize-space(instance('ui')/spdx)), '')"/>
        <!-- superseded is the ADMS status Deprecated (or Withdrawn); dormant and at risk are lifecycle -->
        <xf:setvalue ref="instance('out')/r:status"
                     value="if(instance('ui')/status = 'superseded', if(. = 'Withdrawn', ., 'Deprecated'),
                               if(. = 'Deprecated' or . = 'Withdrawn', '', .))"/>
        <xf:setvalue ref="instance('out')/r:lifecycle"
                     value="if(instance('ui')/status = 'dormant' or instance('ui')/status = 'at-risk', instance('ui')/status, '')"/>
        <!-- the source repository: codeRepository of a software, a distribution otherwise -->
        <xf:setvalue ref="instance('out')/r:software/r:codeRepository"
                     value="if(contains(concat(' ', ../../@kind, ' '), ' application ') or contains(concat(' ', ../../@kind, ' '), ' software ')
                               or contains(../../@kind, 'web'), instance('ui')/repo, '')"/>
        <xf:setvalue ref="instance('out')/r:distribution/r:accessUrl"
                     value="if(../../r:software/r:codeRepository = '', instance('ui')/repo, '')"/>
        <xf:delete ref="instance('out')/r:distribution[normalize-space(r:accessUrl) = '']"/>
        <xf:delete ref="instance('out')//*[not(*) and normalize-space(.) = '' and not(@*[normalize-space(.) != ''])]"/>
        <xf:delete ref="instance('out')/*[normalize-space(.) = '' and not(.//@*[normalize-space(.) != ''])]"/>
        <xf:setvalue ref="instance('ui')/xml" value="concat('&lt;?xml version=&quot;1.0&quot; encoding=&quot;UTF-8&quot;?&gt;', instance('ui')/nl,
            '&lt;?xml-model href=&quot;../schema/ioxml-catalog.rng&quot; type=&quot;application/xml&quot; schematypens=&quot;http://relaxng.org/ns/structure/1.0&quot;?&gt;', instance('ui')/nl,
            '&lt;?xml-model href=&quot;../schema/ioxml-catalog.sch&quot; type=&quot;application/xml&quot; schematypens=&quot;http://purl.oclc.org/dsdl/schematron&quot;?&gt;', instance('ui')/nl,
            replace(replace(serialize(instance('out'), 'application/xml', 'yes'),
              '^[^&lt;]*&lt;[?]xml[^&gt;]*&gt;[^&lt;]*', ''),
              ' xmlns=&quot;[^&quot;]*&quot;', ''))"/>
        <xf:setvalue ref="instance('ui')/xml" value="replace(., '&lt;resource ', concat('&lt;resource xmlns=&quot;urn:markup-registry&quot;', instance('ui')/nl, '  '))"/>
      </xf:action>

      <!-- Paste: read the XML through a data: address, then fill the form with it -->
      <xf:submission id="read-xml" method="get" serialization="none" replace="instance" instance="pasted">
        <xf:resource value="concat('data://application/xml,', encode-for-uri(instance('ui')/wrapped))"/>
        <xf:action ev:event="xforms-submit-done">
          <xf:setvalue ref="instance('rec')/@id" value="instance('pasted')/@id"/>
          <xf:setvalue ref="instance('rec')/@kind" value="if(instance('pasted')/@kind = instance('vocab')/kinds/i/@id, instance('pasted')/@kind, 'markupLanguage')"/>
          <xsl:for-each select="'r:name', 'r:alternateName', 'r:assetType', 'r:description', 'r:url', 'r:documentation',
                                'r:datePublished', 'r:status', 'r:statusNote'">
            <xf:setvalue ref="instance('rec')/{.}" value="normalize-space(instance('pasted')/{.}[1])"/>
          </xsl:for-each>
          <xf:setvalue ref="instance('rec')/r:xmlRole" value="if(instance('pasted')/r:xmlRole = 'oneOfSeveral', 'oneOfSeveral', 'primary')"/>
          <xf:setvalue ref="instance('ui')/status" value="if(instance('pasted')/r:lifecycle = 'dormant' or instance('pasted')/r:lifecycle = 'at-risk',
              instance('pasted')/r:lifecycle,
              if(instance('pasted')/r:status = 'Deprecated' or instance('pasted')/r:status = 'Withdrawn', 'superseded', 'active'))"/>
          <xf:setvalue ref="instance('ui')/spdx" value="substring-after(instance('pasted')/r:license[1], 'spdx.org/licenses/')"/>
          <xf:setvalue ref="instance('ui')/repo" value="normalize-space((instance('pasted')/r:software/r:codeRepository | instance('pasted')/r:distribution/r:accessUrl)[1])"/>
          <!-- repeated elements. Each insert is guarded: XSLTForms copies the target node when origin is empty. -->
          <xf:delete ref="instance('rec')/r:publisher"/>
          <xf:insert if="instance('pasted')/r:publisher" ref="instance('rec')/r:documentation" position="after" origin="instance('pasted')/r:publisher"/>
          <xf:insert if="not(instance('rec')/r:publisher)" ref="instance('rec')/r:documentation" position="after"
                     origin="instance('tpl')/r:publisher"/>
          <xf:delete ref="instance('rec')/r:identifier"/>
          <xf:insert if="instance('pasted')/r:identifier" ref="instance('rec')/r:datePublished" position="after" origin="instance('pasted')/r:identifier"/>
          <xf:insert if="not(instance('rec')/r:identifier)" ref="instance('rec')/r:datePublished" position="after"
                     origin="instance('tpl')/r:identifier"/>
          <!-- kept as pasted: UNESCO themes and links to other entries -->
          <xf:delete ref="instance('rec')/r:theme | instance('rec')/r:relatedLink | instance('rec')/r:conformsTo | instance('rec')/r:nextVersion"/>
          <xf:insert if="instance('pasted')/r:theme[not(starts-with(., '{$base}'))]" ref="instance('rec')/r:license" position="after"
                     origin="instance('pasted')/r:theme[not(starts-with(., '{$base}'))]"/>
          <xf:insert if="instance('pasted')/r:relatedLink | instance('pasted')/r:conformsTo | instance('pasted')/r:nextVersion" ref="instance('rec')/r:status" position="after"
                     origin="instance('pasted')/r:conformsTo | instance('pasted')/r:nextVersion | instance('pasted')/r:relatedLink"/>
          <!-- date of the record -->
          <xf:setvalue ref="instance('rec')/r:record/r:change/@date"
                       value="if(instance('pasted')/r:record/r:change[@type = 'created']/@date != '', instance('pasted')/r:record/r:change[@type = 'created']/@date, instance('ui')/today)"/>
          <!-- theme choices -->
          <xsl:for-each select="f:top($F)">
            <xf:setvalue ref="instance('ui')/fsel/g[@id = '{f:id(.)}']"
                         value="string-join(instance('vocab')/functions/g[@id = '{f:id(.)}']/i[r:theme = instance('pasted')/r:theme]/@id, ' ')"/>
          </xsl:for-each>
          <xsl:for-each select="f:top($D)">
            <xf:setvalue ref="instance('ui')/dsel/g[@id = '{f:id(.)}']"
                         value="string-join(instance('vocab')/domains/g[@id = '{f:id(.)}']/i[r:theme = instance('pasted')/r:theme]/@id, ' ')"/>
          </xsl:for-each>
          <xf:setvalue ref="instance('ui')/pathways"
                       value="string-join(instance('vocab')/pathways/i[r:theme = instance('pasted')/r:theme]/@id, ' ')"/>
          <xf:setvalue ref="instance('ui')/unknown" value="string-join(instance('pasted')/r:theme[starts-with(., '{$base}vocab/')]
              [not(. = instance('vocab')//i/r:theme)], ' ')"/>
          <xf:setvalue ref="instance('ui')/pasteok">true</xf:setvalue>
          <xf:setvalue ref="instance('ui')/pastemsg" value="if(local-name(instance('pasted')) = 'resource' and namespace-uri(instance('pasted')) = 'urn:markup-registry',
              'Your XML was read and the form below now holds it. Check the fields, then submit.',
              'This XML was read, but it is not a catalogue record: its root should be &lt;resource&gt; in the markup-registry namespace.')"/>
          <xf:dispatch name="ioxml-build" targetid="m"/>
          <xf:toggle case="case-form"/>
        </xf:action>
        <xf:action ev:event="xforms-submit-error">
          <xf:setvalue ref="instance('ui')/pasteok">false</xf:setvalue>
          <xf:setvalue ref="instance('ui')/pastemsg">This is not well-formed XML yet. Check that every tag is closed and that attribute values are in quotes.</xf:setvalue>
        </xf:action>
      </xf:submission>
    </xf:model>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Page                                                         -->
  <!-- ============================================================ -->

  <xsl:template name="contribute-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'contribute.html'"/>
      <xsl:with-param name="xforms" select="true()"/>
      <xsl:with-param name="title" select="'Suggest an application'"/>
      <xsl:with-param name="current" select="'contribute'"/>
      <xsl:with-param name="head"><xsl:call-template name="contribute-model"/></xsl:with-param>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Contribute</div>
            <h1>Suggest an application</h1>
            <p class="lede">Tell us about an XML application that belongs in the catalogue: a standard
              or vocabulary, a language, a piece of software, a library or a project. No XML
              knowledge needed: as you type, the form writes a catalogue record for you. Already
              speak XML? Choose <b>Paste XML</b> and paste a record directly.</p>
          </div>
        </div>
        <div class="wrap contrib">
          <div class="form-card" id="suggest">
            <xf:group ref="instance('ui')/self::*[pastemsg != '' and pasteok = 'true']" class="paste-msg ok">
              <xf:output ref="pastemsg"/>
            </xf:group>
            <xf:group ref="instance('ui')/self::*[pastemsg != '' and pasteok = 'false']" class="paste-msg bad">
              <xf:output ref="pastemsg"/>
            </xf:group>
            <xf:switch>
              <xf:case id="case-form" selected="true">
                <div class="mode-tabs">
                  <span class="tab on">Fill in the form</span>
                  <xf:trigger appearance="minimal" class="tab"><xf:label>Paste XML</xf:label>
                    <xf:toggle ev:event="DOMActivate" case="case-xml"/></xf:trigger>
                </div>
                <xf:group ref="instance('rec')">
                  <xf:action ev:event="xforms-value-changed"><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
                  <xsl:call-template name="form-fields"/>
                </xf:group>
              </xf:case>
              <xf:case id="case-xml">
                <div class="mode-tabs">
                  <xf:trigger appearance="minimal" class="tab"><xf:label>Fill in the form</xf:label>
                    <xf:toggle ev:event="DOMActivate" case="case-form"/></xf:trigger>
                  <span class="tab on">Paste XML</span>
                </div>
                <fieldset>
                  <legend>Paste a record</legend>
                  <p class="legend-note">Paste a complete <code>&lt;resource&gt;</code> record, or just some of its
                    elements: the wrapper and the namespace declarations are added for you. Records use the
                    <a href="https://github.com/emchateau/markup-registry">markup-registry</a> format. The form is
                    then filled in from your XML, and what it has no field for (UNESCO themes, links to
                    related entries) is kept. See any <a href="records/tei.xml">existing record</a> or the
                    <a href="schema/ioxml-catalog.rng">schema</a>.</p>
                  <xf:textarea ref="instance('ui')/paste" class="f xml-input" incremental="true">
                    <xf:label>Your XML</xf:label>
                    <xf:hint>For example: &lt;name&gt;TBX&lt;/name&gt; &lt;identifier&gt;ISO 30042&lt;/identifier&gt;</xf:hint>
                  </xf:textarea>
                  <div class="form-actions tight">
                    <xf:trigger class="button accent"><xf:label>Read it into the form</xf:label>
                      <xf:send ev:event="DOMActivate" submission="read-xml"/></xf:trigger>
                  </div>
                </fieldset>
              </xf:case>
            </xf:switch>

            <fieldset>
              <legend>About you</legend>
              <p class="legend-note">Optional, and public: it appears in the review queue.</p>
              <div class="two">
                <xf:input ref="instance('ui')/contributor" class="f"><xf:label>Your name or affiliation</xf:label></xf:input>
                <xf:input ref="instance('ui')/comment" class="f"><xf:label>Note to the curators</xf:label></xf:input>
              </div>
            </fieldset>

            <xf:group ref="instance('ui')/self::*[tried = 'true' and problems != '']" class="problems">
              <p>Before you submit, please add:</p>
              <xf:output ref="problems" class="list"/>
            </xf:group>
            <xf:group ref="instance('ui')/self::*[unknown != '']" class="problems soft">
              <p>These ids from your XML are not in the catalogue vocabularies and were left out:</p>
              <xf:output ref="unknown" class="list"/>
            </xf:group>

            <div class="form-actions">
              <xf:trigger class="button accent">
                <xf:label>Submit for review →</xf:label>
                <xf:action ev:event="DOMActivate">
                  <xf:dispatch name="ioxml-build" targetid="m"/>
                  <xf:setvalue ref="instance('ui')/tried">true</xf:setvalue>
                  <xf:load if="instance('ui')/problems = ''" show="new">
                    <xf:resource value="concat('{$repo-url}/issues/new?title=',
                      encode-for-uri(concat('New entry: ', normalize-space(instance('rec')/r:name))),
                      '&amp;body=', encode-for-uri(concat(
                        'Suggested through the IOXML Catalog website.', instance('ui')/nl, instance('ui')/nl,
                        if(normalize-space(instance('ui')/contributor) != '', concat('**Contributor:** ', instance('ui')/contributor, instance('ui')/nl), ''),
                        if(normalize-space(instance('ui')/comment) != '', concat('**Note:** ', instance('ui')/comment, instance('ui')/nl), ''),
                        instance('ui')/nl, '```xml', instance('ui')/nl, instance('ui')/xml, instance('ui')/nl, '```', instance('ui')/nl)))"/>
                  </xf:load>
                </xf:action>
              </xf:trigger>
              <a class="button secondary" download="record.xml"
                 href="data:application/xml;charset=utf-8,{{encode-for-uri(instance('ui')/xml)}}">Download XML</a>
            </div>
          </div>
          <aside class="preview">
            <div class="how">
              <h3>What happens next</h3>
              <ol>
                <li><span><b>You submit</b> the form. Your answers become a catalogue record, shown below.</span></li>
                <li><span><b>A curator reviews it</b>, checks the facts and refines the classification.</span></li>
                <li><span><b>It is published.</b> The record joins the catalogue and the site is rebuilt.</span></li>
              </ol>
              <div class="note">For now, submissions go to the curators' queue on GitHub, which asks
                you to sign in. A version that needs no account is planned.</div>
            </div>
            <div class="code-card">
              <div class="bar"><div class="dots"><i></i><i></i><i></i></div><span>your-record.xml</span></div>
              <pre id="xml-preview" aria-label="Catalogue record preview"><xf:output ref="instance('ui')/xml"/></pre>
            </div>
            <p class="xforms-note">This form is written in <b>XForms 1.1</b> and runs in your browser with
              <a href="https://www.agencexml.com/xsltforms">XSLTForms</a>.</p>
          </aside>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- The form fields, inside a group bound to the record -->
  <xsl:template name="form-fields">
    <fieldset>
      <legend>The application</legend>
      <div class="two">
        <xf:input ref="r:name" class="f" incremental="true"><xf:label>Name</xf:label>
          <xf:hint appearance="minimal">e.g. MusicXML, Saxon</xf:hint><xf:alert>Please give a name.</xf:alert></xf:input>
        <xf:input ref="r:alternateName" class="f" incremental="true"><xf:label>Full name</xf:label>
          <xf:hint appearance="minimal">e.g. Music Extensible Markup Language</xf:hint></xf:input>
      </div>
      <xf:textarea ref="r:description" class="f" incremental="true"><xf:label>What is it for?</xf:label>
        <xf:hint>Two or three sentences: what it describes, who uses it, why it matters.</xf:hint>
        <xf:alert>Please describe it in a few sentences.</xf:alert></xf:textarea>
      <div class="two">
        <xf:select1 ref="@kind" class="f"><xf:label>Kind</xf:label>
          <xf:itemset ref="instance('vocab')/kinds/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
          <xf:hint>Most XML vocabularies are a markup language; programs are software.</xf:hint>
          <xf:alert>Please choose a kind.</xf:alert>
        </xf:select1>
        <xf:select1 ref="r:assetType" class="f"><xf:label>Asset type (ADMS)</xf:label>
          <xf:item><xf:label>None</xf:label><xf:value></xf:value></xf:item>
          <xf:itemset ref="instance('vocab')/assettypes/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
          <xf:hint>Optional. An XML vocabulary is usually a Schema.</xf:hint>
        </xf:select1>
      </div>
      <div class="two">
        <div class="f repeat-field">
          <span class="label">Maintained by</span>
          <xf:repeat ref="r:publisher" id="rep-publisher">
            <div class="row">
              <xf:input ref="r:organization/r:name" incremental="true"><xf:label class="sr-only">Maintainer</xf:label>
                <xf:alert>Who maintains it?</xf:alert></xf:input>
              <xf:trigger appearance="minimal" class="remove" ref=".[count(../r:publisher) &gt; 1]">
                <xf:label>✕</xf:label><xf:hint>Remove</xf:hint>
                <xf:action ev:event="DOMActivate"><xf:delete ref="."/><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
              </xf:trigger>
            </div>
          </xf:repeat>
          <xf:trigger appearance="minimal" class="add"><xf:label>+ Add another maintainer</xf:label>
            <xf:action ev:event="DOMActivate">
              <xf:insert ref="r:publisher" at="last()" position="after" origin="instance('tpl')/r:publisher"/>
            </xf:action></xf:trigger>
        </div>
        <div class="f repeat-field">
          <span class="label">Formal standard</span>
          <xf:repeat ref="r:identifier" id="rep-standard">
            <div class="row">
              <xf:input ref="." incremental="true"><xf:label class="sr-only">Standard</xf:label>
                <xf:hint appearance="minimal">e.g. ISO 17469-1</xf:hint></xf:input>
              <xf:trigger appearance="minimal" class="remove" ref=".[count(../r:identifier) &gt; 1]">
                <xf:label>✕</xf:label><xf:hint>Remove</xf:hint>
                <xf:action ev:event="DOMActivate"><xf:delete ref="."/><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
              </xf:trigger>
            </div>
          </xf:repeat>
          <xf:trigger appearance="minimal" class="add"><xf:label>+ Add another standard</xf:label>
            <xf:action ev:event="DOMActivate">
              <xf:insert ref="r:identifier" at="last()" position="after" origin="instance('tpl')/r:identifier"/>
            </xf:action></xf:trigger>
        </div>
      </div>
      <div class="two">
        <xf:input ref="r:datePublished" class="f" incremental="true"><xf:label>First published</xf:label>
          <xf:hint appearance="minimal">Year, e.g. 2004</xf:hint><xf:alert>A year like 2004, or a date like 2004-06-30.</xf:alert></xf:input>
        <xf:input ref="instance('ui')/spdx" class="f" incremental="true"><xf:label>License</xf:label>
          <xf:hint>SPDX id, e.g. CC-BY-4.0</xf:hint>
          <xf:alert>An SPDX id has only letters, digits, dots, dashes and +.</xf:alert></xf:input>
      </div>
    </fieldset>
    <fieldset>
      <legend>Where to find it</legend>
      <xf:input ref="r:url" class="f" incremental="true"><xf:label>Website</xf:label>
        <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
      <div class="two">
        <xf:input ref="r:documentation" class="f" incremental="true"><xf:label>Specification</xf:label>
          <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
        <xf:input ref="instance('ui')/repo" class="f" incremental="true"><xf:label>Source repository</xf:label>
          <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
      </div>
    </fieldset>
    <fieldset>
      <legend>What does it do? <span class="req">*</span></legend>
      <p class="legend-note">Choose one or more technical functions.</p>
      <div class="checks">
        <xsl:for-each select="f:top($F)">
          <div class="check-group g-{f:id(.)}">
            <b><span class="dot"></span>{skos:prefLabel}</b>
            <xf:select ref="instance('ui')/fsel/g[@id = '{f:id(.)}']" appearance="full">
              <xf:label class="sr-only">{skos:prefLabel}</xf:label>
              <xf:itemset ref="instance('vocab')/functions/g[@id = '{f:id(.)}']/i">
                <xf:label ref="@label"/><xf:value ref="@id"/>
              </xf:itemset>
            </xf:select>
          </div>
        </xsl:for-each>
      </div>
    </fieldset>
    <fieldset>
      <legend>Where is it used?</legend>
      <p class="legend-note">Optional. Open a field to choose areas.</p>
      <div class="checks">
        <xsl:for-each select="f:top($D)">
          <details class="check-group" style="--c:{$domain-colors(f:id(.))[1]}">
            <summary>{skos:prefLabel}</summary>
            <xf:select ref="instance('ui')/dsel/g[@id = '{f:id(.)}']" appearance="full">
              <xf:label class="sr-only">{skos:prefLabel}</xf:label>
              <xf:itemset ref="instance('vocab')/domains/g[@id = '{f:id(.)}']/i">
                <xf:label ref="@label"/><xf:value ref="@id"/>
              </xf:itemset>
            </xf:select>
          </details>
        </xsl:for-each>
      </div>
    </fieldset>
    <fieldset>
      <legend>Pathways</legend>
      <p class="legend-note">Optional. Routes into the catalogue that cut across fields.</p>
      <div class="checks">
        <div class="check-group" style="--c:#7c3aed">
          <xf:select ref="instance('ui')/pathways" appearance="full">
            <xf:label class="sr-only">Pathways</xf:label>
            <xf:itemset ref="instance('vocab')/pathways/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
          </xf:select>
        </div>
      </div>
    </fieldset>
    <fieldset>
      <legend>Its situation today</legend>
      <xf:select1 ref="instance('ui')/status" appearance="full" class="f seg"><xf:label>Status</xf:label>
        <xf:itemset ref="instance('vocab')/statuses/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
      </xf:select1>
      <xf:input ref="r:statusNote" class="f" incremental="true"><xf:label>Anything we should know about its status?</xf:label>
        <xf:hint appearance="minimal">e.g. Replaced by … ; the website went offline in …</xf:hint>
        <xf:alert>Please say why it is not active, and what replaced it if anything.</xf:alert></xf:input>
      <xf:select1 ref="r:xmlRole" appearance="full" class="f seg"><xf:label>Is XML its main format?</xf:label>
        <xf:itemset ref="instance('vocab')/roles/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
      </xf:select1>
    </fieldset>
  </xsl:template>

</xsl:stylesheet>
