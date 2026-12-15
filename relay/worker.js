// IOXML Catalog — submission relay (Cloudflare Worker). NOT DEPLOYED YET.
//
// Lets people submit the website form without a GitHub account: the browser posts
// the form here, and the relay files the GitHub issue with its own bot token.
// See relay/README.md for setup. Secrets (never in the repository):
//   GITHUB_TOKEN  fine-grained token with "Issues: read and write" on the catalogue repo
// Variables:
//   REPO          e.g. "jeanpaoli/ioxml-catalog"
//   ALLOWED_ORIGIN e.g. "https://jeanpaoli.github.io"

export default {
  async fetch(request, env) {
    const cors = {
      "Access-Control-Allow-Origin": env.ALLOWED_ORIGIN,
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
    };
    if (request.method === "OPTIONS") return new Response(null, { headers: cors });
    if (request.method !== "POST") return new Response("Method not allowed", { status: 405, headers: cors });
    if (request.headers.get("Origin") !== env.ALLOWED_ORIGIN) {
      return new Response("Forbidden", { status: 403, headers: cors });
    }

    let data;
    try {
      data = await request.json();
    } catch {
      return json({ ok: false, error: "Invalid request" }, 400, cors);
    }

    // Honeypot field: real visitors never fill it in.
    if (data.website_confirm) return json({ ok: true }, 200, cors);

    const title = String(data.title || "").trim().slice(0, 200);
    const xml = String(data.xml || "").slice(0, 20000);
    const who = String(data.contributor || "").trim().slice(0, 200);
    const note = String(data.comment || "").trim().slice(0, 2000);
    if (!title || !xml.includes("<entry")) {
      return json({ ok: false, error: "A name and a record are required." }, 400, cors);
    }

    const body =
      "A new entry was suggested through the IOXML Catalog website (via the relay).\n\n" +
      (who ? `**Suggested by:** ${who}\n\n` : "") +
      (note ? `**Note to curators:** ${note}\n\n` : "") +
      "**Proposed record:**\n\n```xml\n" + xml.replace(/```/g, "") + "\n```\n";

    const res = await fetch(`https://api.github.com/repos/${env.REPO}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "User-Agent": "ioxml-catalog-relay",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ title: `New entry: ${title}`, body, labels: ["catalog-entry"] }),
    });
    if (!res.ok) return json({ ok: false, error: "Could not file the suggestion." }, 502, cors);
    const issue = await res.json();
    return json({ ok: true, number: issue.number }, 200, cors);
  },
};

function json(obj, status, headers) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { ...headers, "Content-Type": "application/json" },
  });
}
