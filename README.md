# Production configuration control

This repository is the source of non-secret deployment configuration. Use
GitHub Actions **Environments** in this repository for secret values. Do not
put passwords, API keys, JWT signing material, private keys, or `.env` files in
Git. GitHub Actions secrets are encrypted settings attached to this repository
and environment; deployment jobs read them here.

## Layout

```text
config/
  production/
    node-users.json
    python-api.json
  development/
    node-users.json
    python-api.json
.github/workflows/deploy.yml
```

Each app/environment JSON file contains public configuration, source repo,
deployment target, and a map of environment variable names to the corresponding
GitHub Environment secret or variable names. Secret *names* are safe to review;
secret *values* belong only in GitHub Settings → Environments.

## GitHub setup

Create GitHub Environments in this repository named `production` and
`development`. Add required credentials as environment secrets (never as files
or checked-in values). Add non-secret values such as allowed frontend origins
as environment variables. Restrict production deployment with required
reviewers and a deployment branch rule for `main`.

For `production`, the Node workflow expects these GitHub Environment secrets:
`NODE_USERS_SUPABASE_URL`, `NODE_USERS_SUPABASE_SECRET_KEY`,
`NODE_USERS_SUPABASE_PUBLISHABLE_KEY`, `NODE_USERS_AUTH_STATE_SECRET`,
`NODE_USERS_CASHFREE_APP_ID`, and `NODE_USERS_CASHFREE_SECRET_KEY`. Set
`NODE_USERS_ALLOWED_ORIGINS`, `NODE_USERS_CASHFREE_ENV`, and optionally
`NODE_USERS_SUPER_ADMIN_EMAILS` as environment variables.

The Python manifest records its server-side secret names for inventory. The
existing Python deployment still uses the helper already installed on OCI;
its runtime environment has not yet been migrated to read secrets from this
repository. Do not assume the Python secret entries are active until that
runtime wiring is done.

The production OCI runner must be registered with labels
`self-hosted`, `linux`, and `oci-private-production`. Keep its network access
limited to the OCI host and deployment services. The deployment workflow checks
out the selected application repository at the requested ref and invokes that
application's deployment mechanism; it does not copy credentials into the
application repository.
If the runner is repository-scoped or restricted by a runner group, grant this
`prodconfigs` repository access to it before dispatching a workflow.

## How to deploy

After the workflow is installed on the default branch, open this repository's
Actions tab → **Deploy application** → **Run workflow**. Select the environment
and app, enter a branch or commit SHA, and enter `deploy` in the confirmation
field. Config-only changes are loaded from this repository on each run, so a
secret/config update can be rolled out without a source-code commit in the app
repository.

## Current scope and safety

The manifests are an inventory and configuration contract. The initial
production Node users deployment is wired to the OCI self-hosted runner and
the `ops/deploy-oci.sh` script in `mocktest-node-users`. Python deployment
continues through its existing OCI helper. Keep each app's service credentials
in its environment and use separate values for development and production.
Do not store generated user JWTs here; those are short-lived runtime tokens.

Frontend public build settings are maintained in
`config/production/mocktest-user.json` and loaded from this repository by the
frontend's GitHub Actions workflow. The Vercel token and project IDs remain
encrypted GitHub Environment secrets in the frontend repository; never put
them in this public repository or in the browser bundle.

The frontend-safe Python Postman collection is
`handoff/MockTest-Frontend-Python-via-Node-Proxy.postman_collection.json`.
It uses `/users/api/python` and excludes admin/super-admin operations. The Node
users collection is in the `mocktest-node-users` application repository under
`postman/`.
## MockTest user frontend

`config/production/mocktest-user.json` is the public build configuration for
`arkaserve/mocktest-user`. Its Supabase key is a publishable browser key; never
put a Supabase secret/service-role key in a Vite `VITE_*` variable or this repo.
The app frontend deployment is manual from the `mocktest-user` Actions tab using
`.github/workflows/deploy-vercel-production.yml` on `main`.

Create the `mocktest-user` Vercel project under the `arkaserve2` team, then add
these values as **production environment secrets** in
`arkaserve/mocktest-user` → Settings → Environments → `production`:
`VERCEL_TOKEN`, `VERCEL_ORG_ID`, and `VERCEL_PROJECT_ID`. Keep the Vercel token
out of Git and out of `prodconfigs`; the workflow reads only the public config
file from this repository. Vercel project and domain setup must be completed
before dispatching the workflow.

The frontend points user authentication to the Node users API and Python API
requests through its `/api/python` proxy. Those services must be live and healthy
for end-to-end sign-in and exam flows. The Cashfree payment service is separate
and is not covered by this frontend workflow.

## MockTest author and super-admin frontends

The author and super-admin React apps are separate Vercel production projects:
`config/production/mocktest-author.json` and
`config/production/mocktest-superadmin.json` hold their public build settings.
Each repository deploys only through its manual production GitHub Actions
workflow from `main`; do not enable Vercel Git push deployments. Configure the
Vercel projects under the `arkaserve2` team with the names in each manifest,
then add `VERCEL_TOKEN`, `VERCEL_ORG_ID`, and `VERCEL_PROJECT_ID` as encrypted
`production` environment secrets in that app's GitHub repository.

The intended URLs are `prep.arkaserve.com` for users,
`author.prep.arkaserve.com` for authors, and
`superadmin.prep.arkaserve.com` for super admins. Keep these Vercel domains and
their DNS records unchanged until each project has a successful Actions
deployment and Vercel provides the target records. Author and super-admin
frontends use the corresponding Node API paths on `api.arkaserve.com`; those
API services and DNS routing must be live before login or exam writing can
work.
