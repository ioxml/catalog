# Submission relay (not deployed yet)

Today the XForms form opens a pre-filled GitHub issue, so contributors need a
GitHub account. The relay removes that step: the form posts to the relay, and
the relay files the issue with its own bot token. Contributors never leave the
catalogue website.

```
Browser (XForms form) ──POST──▶ Relay (Cloudflare Worker) ──▶ GitHub issue ──▶ curator review
```

## Setting it up

1. Create a free Cloudflare account, and install Wrangler: `npm install -g wrangler`.
2. On GitHub, create a **fine-grained token** limited to this repository, with
   the single permission *Issues: read and write*.
3. From this folder:

   ```bash
   wrangler deploy worker.js --name ioxml-relay --compatibility-date 2026-01-01 \
     --var REPO:jeanpaoli/ioxml-catalog --var ALLOWED_ORIGIN:https://jeanpaoli.github.io
   wrangler secret put GITHUB_TOKEN --name ioxml-relay
   ```

4. In `assets/contribute.js`, replace the `window.open(...)` call with a
   `fetch()` POST of `{ title, xml, contributor, comment }` to the relay URL.

The token lives only in Cloudflare's secret store, never in the repository or
the web page. The relay accepts requests only from the catalogue's own origin
and has a honeypot field against simple spam bots. Consider adding Cloudflare
Turnstile if spam becomes a problem.
