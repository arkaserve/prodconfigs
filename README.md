# MockTest deployment configuration

This repository is the versioned, app-by-app configuration catalog for the MockTest product. It contains no private credentials. Each manifest names the GitHub Actions Environment variable/secret that supplies a runtime value. Secret values belong in the protected GitHub Environment or OCI runtime secret store, never in Git or a frontend bundle.

## Layout

```text
config/
  production/     # production manifests for 8 apps
  development/    # development manifests/templates for the same 8 apps
handoff/          # credential-free API collections
.github/workflows/deploy.yml
```

Apps: `mocktest-user`, `mocktest-author`, `mocktest-superadmin` (Vercel frontends); `python-api`, `node-users`, `node-author`, `node-superadmin`, and `cashfree-payments` (OCI backend services).

The production payment origin is `https://pay.arkaserve.com`. The user frontend sends payment calls to that origin plus `/api/payments/...`; the standalone payment service listens on loopback port `4003`. Node users, author, super-admin and Python listen on loopback ports `4000`, `4001`, `4002` and `8001`. Caddy routes `api.arkaserve.com/users`, `/author`, `/superadmin` and `/users/api/python` to those services. Cloudflare uses Full (Strict) TLS to the OCI origin.

## Secret source and rotation

Backend manifests use `secret_refs` / `variable_refs`. The right-hand side names the protected environment setting. Put credentials in `arkaserve/prodconfigs` → Settings → Environments → `production`. The OCI Action passes values to the VM through a restrictive temporary file and removes it after deploy. Never commit `.env`, private keys, Supabase secret/service-role keys, JWT signing keys, Cashfree credentials, or AI provider keys.

Vercel access credentials are scoped to each frontend repository's `production` environment because those app workflows execute in those repositories. They are the encrypted secrets `VERCEL_TOKEN`, `VERCEL_ORG_ID`, and `VERCEL_PROJECT_ID`; do not put the token in this repo. Rotate the token in each frontend repository's production environment. The Supabase publishable key in the user frontend manifest is intentionally public and is embedded in browser code; it grants no admin access. Supabase secret keys must only be used server-side.

## Deployment status

The three frontend production manifests match their manually dispatched Vercel workflows. Their custom domains return HTTPS 200. The user frontend Google login was verified with a super-admin account. Development frontend entries are templates; development Vercel projects/workflows are not configured.

The central OCI workflow deploys all four Node services with a `prodconfigs`-scoped runner. Their public `/health` routes return 200. Python remains on its existing Gunicorn service and is routed through Caddy; its `/questions/count` route returns 200 and an anonymous `/tests/generate` request returns 401. Python runtime secrets are still managed by its existing service rather than this workflow. Author and super-admin health report missing `MAIN_API_ADMIN_KEY`.

The production VM uses Ubuntu 22.04 and has a self-hosted runner scoped to `prodconfigs`. Application repositories do not receive this runner.

Production API and payment hostnames route through Cloudflare to OCI. OCI is the only backend cloud target; no AWS/EC2 deployment is configured here. Payment checkout remains disabled until Cashfree credentials, database schema and subscription activation have been checked.

## Enable Cashfree later

The frontend already calls `https://pay.arkaserve.com/api/payments/cashfree/*`. In this repository's protected `production` GitHub Environment, set both `CASHFREE_APP_ID` and `CASHFREE_SECRET_KEY`. These are environment secrets, not JSON file contents. Set `cashfree_environment` in `config/production/cashfree-payments.json` to `sandbox` for sandbox credentials or `production` for live credentials. After confirming the Cashfree schema in Supabase and a sandbox checkout, set `allow_subscription_writes` to `true` in that file. Merge the config to `main`, then run **Start OCI Node listeners** with app `cashfree-payments`, source ref `main`, confirm `deploy`. The service returns 503 for checkout while credentials or the writes flag are missing. The GitHub Action rejects a single Cashfree credential without its pair.

## Manual deployment

For an app with a deployment workflow, use its GitHub Actions tab and select **Run workflow**. Select the target environment/app/ref where provided and enter the exact confirmation value requested. Production workflows must remain manually dispatched and limited to `main`. A manifest by itself does not deploy an application; the workflow must explicitly consume it and implement a verified deployment path.

## Secret inventory

See the `secret_refs` object in each backend manifest. Values that are not yet populated should be created separately per environment, using distinct development and production credentials. Keep Cashfree sandbox credentials in development and live credentials in production. Never reuse an admin or service key in browser apps.
