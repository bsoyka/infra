// bensoyka.net landing page: says what the domain is for and points to
// bensoyka.com. The apex is the one public hostname on bensoyka.net (see
// access/apps.tf); everything else on the domain sits behind Access.
//
// Styled by the shared brand.css from bsoyka/bsoyka, so it picks up new colors
// and fonts by itself. Small and static, with no build step, so unlike the
// other Workers this one is deployed by Terraform (workers-bensoyka-net.tf)
// rather than from its own repo.

const PAGE = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>bensoyka.net — Ben Soyka</title>
<meta name="description" content="Private tools for Ben Soyka. His website is bensoyka.com.">
<meta name="robots" content="noindex">
<link rel="canonical" href="https://bensoyka.com/">
<link rel="icon" href="https://assets.bensoyka.com/logo/personal/tile-blue.svg" type="image/svg+xml">
<link rel="stylesheet" href="https://assets.bensoyka.com/brand.css">
<style>
body { min-height: 100vh; display: grid; place-items: center; padding: 0.75rem; }
.card { width: 100%; max-width: 32rem; }
p { font-size: 1.125rem; }
.btn { margin-top: 0.5rem; }
.logo { display: inline-block; margin-bottom: 1.25rem; }
.logo img { display: block; height: 2.25rem; }
</style>
</head>
<body>
<main class="card">
  <a class="logo" href="https://bensoyka.com">
    <picture>
      <source srcset="https://assets.bensoyka.com/logo/personal/horizontal-on-dark.svg" media="(prefers-color-scheme: dark)">
      <img src="https://assets.bensoyka.com/logo/personal/horizontal-on-light.svg" alt="Ben Soyka">
    </picture>
  </a>
  <h1>bensoyka.net</h1>
  <p>This domain is home to a few private tools I use myself. There's nothing public here.</p>
  <a class="btn primary" href="https://bensoyka.com">Go to bensoyka.com</a>
</main>
</body>
</html>
`;

const HEADERS = {
  "Content-Security-Policy":
    "default-src 'none'; style-src 'unsafe-inline' https://assets.bensoyka.com; font-src https://assets.bensoyka.com; img-src https://assets.bensoyka.com; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "Strict-Transport-Security": "max-age=31536000",
};

export default {
  fetch(request) {
    const { pathname } = new URL(request.url);
    // Only the page itself; any other path goes to the main site.
    if (pathname !== "/") return Response.redirect("https://bensoyka.com/", 302);
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method not allowed", { status: 405, headers: { Allow: "GET, HEAD", ...HEADERS } });
    }
    return new Response(request.method === "HEAD" ? null : PAGE, {
      headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "public, max-age=3600", ...HEADERS },
    });
  },
};
