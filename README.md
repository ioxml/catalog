# IOXML Catalog

A curated directory of XML applications across every field: standards and vocabularies,
languages, software and projects. It is built with XML technologies only, as part of the IOXML
community initiative. It was built with the help of Claude; people lead the project and curate its
entries.

This catalogue was developed from a document describing the needs for an XML standards and
tools registry, spearheaded by [Emmanuel Chateau-Dutier](https://github.com/emchateau). This
repository is the prototype for step 1 of that document's workplan: adopt a record standard and
create the directory.

Each application has an XML record that says what it does, where it is used, who maintains it
and where it stands in its lifecycle. For dormant or superseded projects, the record points to
archives and successors, and helps organise their stewardship.

The records of this catalogue use the [markup-registry](https://github.com/emchateau/markup-registry)
format by [Emmanuel Chateau-Dutier](https://github.com/emchateau), unchanged, with three added
fields. [How the IOXML Catalog uses markup-registry](#how-the-ioxml-catalog-uses-markup-registry),
at the end of this file, explains how.

**Website:** https://ioxml.org/catalog/ (until the ioxml.org domain is set up: https://ioxml.github.io/catalog/)

## How it works

```
records/*.xml ──RELAX NG──▶ ──Schematron──▶ ──XSLT 3.0──▶ _site/  (XHTML)
      ▲                                                     │
 curators add files ◀── GitHub issue ◀── XForms form ◀──────┘
```

| Folder | What it holds |
|---|---|
| `records/` | One XML file per catalogued application. **This is the catalogue.** |
| `vendor/markup-registry/` | The record format, by Emmanuel Chateau-Dutier ([emchateau/markup-registry](https://github.com/emchateau/markup-registry)), as a Git submodule: its RELAX NG schema, ADMS vocabularies, and exports to DCAT-AP and CodeMeta. Used unchanged. |
| `schema/ioxml-catalog.rng` | The record schema: the format's schema, included as is, plus three elements of the catalogue's own (RELAX NG). |
| `schema/ioxml-catalog.sch` | Business rules (Schematron): vocabulary lookups, links between records, stewardship notes. |
| `vocab/` | Controlled vocabularies in SKOS: technical functions, subject domains, pathways (e.g. minimal computing), lifecycle status, and the UNESCO Thesaurus concepts in use. |
| `xslt/site.xsl` | Generates every page and every export. |
| `xslt/contribute.xsl` | The contribution form, written in XForms 1.1. |
| `plan/ioxml-catalog.xml` | The project's goals, audience, workplan and principles, in **StratML** (ISO 17469-1). The About page is generated from it. |
| `xslt/plan.xsl` | Fills in the plan's counts from the records, and renders the workplan on the About page. |
| `xslt/xhtml.xsl` | Puts the compiled form page in the XHTML namespace, like every other page. |
| `assets/` | CSS, logo, and two small scripts (the search filters on the Entries page, the element cloud on the home page). |
| `lib/xsltforms/` | XSLTForms, the XForms engine (LGPL-2.1), used unmodified. |
| `config.xml` | Site title, base URL and repository name. Edit if the catalogue moves. |
| `relay/` | Optional relay so the form works without a GitHub account (not deployed). |
| `daily/projects.xml` | The projects for the XML project of the day, with their history (see below). |
| `daily/candidates.xml` | Projects found by the last search, waiting for a curator to accept them. |
| `xslt/daily.xsl`, `xslt/daily-site.xsl` | Choose, curate, accept and find the XML project of the day; show it on the site. |
| `xslt/curate.xsl` | Records a curator's action in a catalogue record. |

## Curation

The same rules apply to the catalogue entries and to the XML project of the day.

- Anyone can suggest an entry (the Contribute page). A curator looks at it and lets it in as a
  **draft**, or reviews it fully.
- A curator can mark an entry or a project as **reviewed**, take it **offline**, or put it back
  **online**. An offline entry is not published; its record stays in the repository.
- Every action is a `<change>` in the record's history, with the date and the curator's GitHub
  profile. The state is read from that history:

```xml
<change date="2026-12-05" type="draft"/>                 <!-- let in after a quick look -->
<change date="2026-12-20" type="reviewed">               <!-- reviewed by a curator -->
  <person><url>https://github.com/LOGIN</url></person>
</change>
<!-- type="offline" and type="online" in the same way: the latest of the two decides -->
```

- Automated searches only help start: for the catalogue, once, at its creation; for the XML
  project of the day, once or twice a year. In both cases a curator accepts the results together,
  after a quick look, as drafts.

Curators are the members of the **Curators** team, which has the Maintain role on this repository.
On the site, the "Curators only" links under an entry or the project of the day open an issue whose
title names the action (`Review: entry/tei`, `Offline: owner/name`, `Offline: today`,
`Online: …`, `Accept: candidates`). The **Curate** workflow (`.github/workflows/curate.yml`)
checks that the author is a curator, records the change (`./build.sh --curate` or `--accept`),
rebuilds the site and closes the issue. An issue opened by anyone else stays open for a curator.
Curators can also run the workflow from the Actions tab.

## XML project of the day

The home page shows one open-source project built with XML technologies every day, below the
search box. Past picks are listed on `daily.html`.

The projects are in `daily/projects.xml`, each a markup-registry record whose history follows the
curation rules above; each time a project is shown, its record also gets
`<change type="shown" date="…"/>`.

Three workflows run it, all with XSLT (`xslt/daily.xsl`, called by `build.sh`):

- **pick** (every day at 08:17 UTC): the next reviewed project not yet shown, else the next
  draft, in the order of the file; offline projects are never shown.
- **search** (twice a year, or from the Actions tab): searches GitHub for projects whose
  main language is XSLT or XQuery, or that carry a topic from the catalogue (TEI, DITA, MEI,
  XBRL…), with a description, a licence, at least 5 stars and activity in the last three years,
  and not a fork or archived; at most two per owner. New projects are written to
  `daily/candidates.xml` until about 400 are waiting, and an issue asks the curators to look.
  A project already known, offline ones included, is never added again.
- **curate**: a curator has a quick look at `daily/candidates.xml`, removes any unwanted project,
  and opens an issue titled `Accept: candidates`; the projects move to `daily/projects.xml` as
  drafts. The same workflow reviews a project or takes it offline (see Curation).

To switch the card off, set `PROJECT_OF_THE_DAY` to `"off"` in `.github/workflows/pages.yml`.
The card is also left out when `daily/projects.xml` is not valid.

## Standards used

Every record is written in the **markup-registry** format, used as it is: its elements, its kinds
(markup language, specification, software…), its vocabularies and its exports. The format takes
its element names from **schema.org** and **CodeMeta**, and its asset types and status values from
**ADMS**. Licences are **SPDX** IRIs. Themes are IRIs of SKOS concepts: the catalogue's own
**SKOS** schemes for functions, domains and pathways, and the **UNESCO Thesaurus** for subjects.

The catalogue adds three elements the format does not have, in the format's own namespace,
declared in `schema/ioxml-catalog.rng`. In each record they come last, after a comment
saying the IOXML Catalog added them:

- `lifecycle`: *dormant* or *at-risk*, two states ADMS status does not cover;
- `statusNote`: why an application is dormant, at risk or deprecated, and where its archives
  or successors are;
- `xmlRole`: whether XML is the application's main format or one of several.

The exports to DCAT-AP and CodeMeta leave them out.

The project's own goals, audience, workplan and principles are written in **StratML**
(`plan/ioxml-catalog.xml`), validated against the StratML schema. The build counts entries,
reviewed entries and flagged entries from the records, writes them into the published plan
(`data/plan.xml`), and generates the About page from it.

Exports: all records in one markup-registry `registry` document (`data/registry.xml`); a
**DCAT-AP 3** catalogue of **ADMS 2** assets (`data/catalog.rdf`) and a **CodeMeta** file for each
software entry (`entry/<key>.codemeta.json`), both written by the format's own stylesheets;
Dublin Core `oai_dc` records ready for OAI-PMH (`data/dublin-core.xml`); an **RSS 2.0** feed
(`rss.xml`) and an **Atom** feed (`feed.xml`).

## A record

```xml
<resource xmlns="urn:markup-registry"
  id="https://ioxml.org/catalog/entry/mei" kind="markupLanguage" xml:lang="en">
  <name>MEI</name>
  <alternateName>Music Encoding Initiative</alternateName>
  <assetType>Schema</assetType>
  <description>A community-driven framework for encoding music notation…</description>
  <url>https://music-encoding.org/</url>
  <publisher><organization><name>Music Encoding Initiative</name></organization></publisher>
  <theme>https://ioxml.org/catalog/vocab/functions#music-encoding</theme>
  <theme>https://ioxml.org/catalog/vocab/domains#music</theme>
  <theme>http://vocabularies.unesco.org/thesaurus/concept353</theme>
  <relatedLink>https://ioxml.org/catalog/entry/musicxml</relatedLink>
  <distribution>
    <name>Source repository</name>
    <accessUrl>https://github.com/music-encoding/music-encoding</accessUrl>
  </distribution>
  <!-- Added by the IOXML Catalog: not part of the markup-registry format (see schema/ioxml-catalog.rng) -->
  <xmlRole>primary</xmlRole>
  <record>
    <language>en</language>
    <change date="2026-12-05" type="draft"/>
  </record>
</resource>
```

## Building locally

Needs Java 11 or later, and the format's submodule: clone with

```bash
git clone --recurse-submodules https://github.com/ioxml/catalog.git
```

or, in an existing clone, run `git submodule update --init --recursive`. The XML tools (Saxon-HE, Jing, Xerces, SchXslt2) are
downloaded from Maven Central on the first run, and the StratML schema from stratml.us; XSLTForms is included in `lib/`.

```bash
./build.sh            # validate all records, then build _site/
./build.sh --check    # validate only
```

Open `_site/index.html` in a browser.

## Adding or correcting an entry

- **Anyone:** use the form on the website (*Suggest an application*), or open an issue.
- **XML people:** on the same page, choose *Paste XML* and paste a full `<resource>` record or just
  some of its elements. The wrapper and namespaces are added, and the form is filled in from it.

The form is written in **XForms 1.1**: the record you are writing is an XForms instance, and the
checks are XForms bindings that mirror the RELAX NG schema and the Schematron rules. At build time,
`build.sh` compiles the XForms page to XHTML with XSLTForms and Saxon, so browsers need no XSLT engine
of their own (Chrome is removing it); in the browser, XSLTForms' script runs the form.
- **Curators:** add or edit a file in `records/`, run `./build.sh --check`, and commit.
  On every push to `main`, GitHub Actions validates the records, rebuilds the site
  and publishes it to GitHub Pages.

## Status of the seed data

The seed entries were written from public sources to show the format. Every
record stays a draft until a curator has reviewed it, which adds a
`<change type="reviewed"/>` to its `record`.
UNESCO concept URIs were checked against the live thesaurus.

## How the IOXML Catalog uses markup-registry

- **Included unchanged.** markup-registry is a Git submodule in `vendor/markup-registry`, pinned
  to a commit. We edit nothing in it.
- **Records.** Each file in `records/` is one `resource`, with the elements and kinds of
  markup-registry and the ADMS values from its vocabularies.
- **Schema.** `schema/ioxml-catalog.rng` includes `registry.rng` from markup-registry and adds
  3 elements.
- **Exports.** The build runs `registry2dcat.xsl` (whole catalogue, `data/catalog.rdf`) and
  `registry2codemeta.xsl` (each software entry) from markup-registry unchanged. It also
  publishes the whole catalogue as one `registry` (`data/registry.xml`).

### The 3 fields we added

They are declared in the markup-registry namespace. In each record, a comment marks them as
added by the IOXML Catalog:

```xml
<!-- Added by the IOXML Catalog: not part of the markup-registry format (see schema/ioxml-catalog.rng) -->
<lifecycle>dormant</lifecycle>      <!-- dormant | at-risk: states ADMS status does not cover -->
<statusNote>…</statusNote>          <!-- why it is dormant, at risk or deprecated -->
<xmlRole>primary</xmlRole>          <!-- primary | oneOfSeveral: is XML the main format? -->
```

We remove them before running the exports. If markup-registry adds equivalent fields, we will
use those instead.

### Notes from using it

- `registry2codemeta.xsl` copies any child element it does not know into the JSON.
- `registry2dcat.xsl` puts `adms:status` on the asset, while the markup-registry notes say
  DCAT-AP allows it only on distributions and records.
- The repository has no licence file, so we link to the schema rather than copy it.
- A `.~lock` file is committed.
