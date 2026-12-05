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

The intended production payment origin is `https://pay.arkaserve.com`. The user frontend sends payment calls to that origin plus `/api/payments/...`; the standalone payment service listens on loopback port `4003`. The intended local service ports are Node users `4000`, Node author `4001`, Node super-admin `4002`, Cashfree payments `4003`, and Python API `8001`. Nginx/DNS routing is not yet verified, so these values describe the target layout only.

## Secret source and rotation

Backend manifests use `secret_refs` / `variable_refs`. The right-hand side is the exact secret or variable name expected in the matching `production` or `development` GitHub Environment. Put credentials in `arkaserve/prodconfigs` → Settings → Environments → the matching environment. OCI deployments must transfer values from the protected Action environment to the VM through a restrictive temporary file/secret mechanism and remove temporary material after deploy. Never commit `.env`, private keys, Supabase secret/service-role keys, JWT signing keys, Cashfree credentials, or AI provider keys.

Vercel access credentials are scoped to each frontend repository's `production` environment because those app workflows execute in those repositories. They are the encrypted secrets `VERCEL_TOKEN`, `VERCEL_ORG_ID`, and `VERCEL_PROJECT_ID`; do not put the token in this repo. Rotate the token in each frontend repository's production environment. The Supabase publishable key in the user frontend manifest is intentionally public and is embedded in browser code; it grants no admin access. Supabase secret keys must only be used server-side.

## Deployment status

The three frontend production manifests match their manually dispatched Vercel workflows. They were deployed successfully by GitHub Actions, but custom domain, API reachability, and end-to-end login still require separate verification. Development frontend entries are templates; development Vercel projects/workflows are not configured.

The existing central OCI workflow currently deploys only `node-users`. Python has an existing OCI helper/service, but this repository has not completed runtime secret migration for it. The `node-author`, `node-superadmin`, and `cashfree-payments` manifests are configuration contracts only; their OCI deploy workflows, runner access, routes, and health checks are not verified. Do not dispatch them as if they were deploy-ready.

The production runner currently exists only in the `mocktest-engine` repository; `prodconfigs` and the Node/Cashfree repositories have no runner. The production VM uses Ubuntu 22.04. OCI's Run Command plugin did not become active on that image, so deploy workflows must use a properly scoped self-hosted GitHub Actions runner rather than assuming OCI Run Command or direct SSH.

Production API URLs are intended routing values, not a guarantee that DNS/proxy routes are live. The API DNS/proxy and OCI services must be verified before exposing the frontends as end-to-end ready. OCI is the only cloud deployment target; no AWS/EC2 deployment is configured here.

## Manual deployment

For an app with a deployment workflow, use its GitHub Actions tab and select **Run workflow**. Select the target environment/app/ref where provided and enter the exact confirmation value requested. Production workflows must remain manually dispatched and limited to `main`. A manifest by itself does not deploy an application; the workflow must explicitly consume it and implement a verified deployment path.

## Secret inventory

See the `secret_refs` object in each backend manifest. Values that are not yet populated should be created separately per environment, using distinct development and production credentials. Keep Cashfree sandbox credentials in development and live credentials in production. Never reuse an admin or service key in browser apps.
