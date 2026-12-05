# Production routing and identity boundary

## Intended request path

`prep.arkaserve.com` (Vercel user frontend) calls `api.arkaserve.com/users/api/python/...`.
Cloudflare resolves `api.arkaserve.com` to the OCI production VM, where Nginx terminates TLS
and forwards `/users/*` to Node users on `127.0.0.1:4000`. Node authenticates the Supabase
access token, permits only student-facing API paths, and forwards the same bearer token to
Python at `127.0.0.1:8001`. Python independently validates the JWT against Supabase JWKS.
Neither backend should bind to a public interface.

The Nginx include snippets are `nginx/users-api-location.conf` and
`nginx/admin-api-locations.conf`; include them inside the existing TLS server block for
`api.arkaserve.com`. They strip `/users/`, `/author/`, and `/superadmin/` before forwarding to
the corresponding Node services. Do not create a public Nginx route to Python port 8001.

## Live changes still required

- Cloudflare currently resolves `api.arkaserve.com` to `3.236.24.123` (AWS). The configured OCI
  production VM address from the existing deployment inventory is `129.154.254.119`. Change the
  Cloudflare `api` A record only after the Node service, Nginx include, TLS certificate and OCI
  ingress are ready. Keep ports 4000 and 8001 private/loopback; expose only 443 at the edge.
- Remove or disable the old direct Python virtual-host route at `129-154-254-119.sslip.io` once
  the proxy route is verified. The checked-in Python Procfile now binds to loopback for OCI.
- `pay.arkaserve.com` currently has no DNS record. Add an A record only after the Cashfree
  service is installed and ready on the OCI host; do not point it at Vercel or AWS.
  Its Nginx include is `nginx/cashfree-payments-location.conf`; include it in the TLS server
  block for `pay.arkaserve.com` to forward payment routes to loopback port 4003.
- The `author.arkaserve.com` and `superadmin.arkaserve.com` Cloudflare CNAME records resolve to
  Vercel DNS, but Vercel reported they are linked to another account and require domain ownership
  verification. Add the exact TXT verification records Vercel issues, then attach the domains to
  the correct projects. Do not guess Vercel verification tokens.

## Identity and API access

User test APIs require a current Supabase Auth access token. The user frontend obtains that token
from its server-backed auth session; Node requires a valid user token and restricts forwarding to
the explicit student route allowlist; Python verifies signature, issuer, audience, subject and
expiry again. Admin and debug endpoints are not exposed through the user proxy. The Postman
collection uses the same public proxy URL and expects the caller to set `accessToken` locally.

The OCI deployment workflow requires a self-hosted Actions runner with labels
`self-hosted`, `linux`, `oci-private-production`, the `mocktest` system account can be created by
the deploy script, and GitHub Environment secrets/variables named in the production manifest.
No production deployment is claimed until the runner, secrets, Nginx route and health checks
are present and verified.
