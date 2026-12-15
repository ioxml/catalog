# XSLTForms 1.7 (664)

XForms 1.1 engine by Alain Couthures (agenceXML), used unmodified for the
"Suggest an application" page. Licence: LGPL 2.1 or later (see `LICENSE.md`).

Source: https://github.com/AlainCouthures/declarative4all (`public/direct/`).

`build.sh` runs `xsltforms.xsl` with Saxon at build time, so the browser does not
need its own XSLT engine; the browser loads only `xsltforms.js` and `xsltforms.css`.
