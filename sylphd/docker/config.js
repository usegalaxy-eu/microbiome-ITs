// sylphd web app configuration for the Galaxy interactive tool.
//
// Upstream's config.js points at the public sylphd server. Here the API is
// proxied by Caddy under ./api on the same origin as the page. The web app
// only accepts absolute URLs, so the address is resolved against the page's
// own location; that also keeps it working behind a path-prefix proxy.
(function () {
  const page = window.location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '');
  const api = new URL('api', page).href;
  window.SYLPHD_CONFIG = { apiBase: api, devApiBase: api };
})();
