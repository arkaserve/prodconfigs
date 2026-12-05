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

The production OCI runner must be registered with labels
`self-hosted`, `linux`, and `oci-private-production`. Keep its network access
limited to the OCI host and deployment services. The deployment workflow checks
out the selected application repository at the requested ref and invokes that
application's deployment mechanism; it does not copy credentials into the
application repository.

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

Frontend static build settings remain in Vercel, since `mocktest-user` is hosted
there. Vercel credentials and frontend-only build variables should stay in the
Vercel project. The backend CORS origin and backend secrets are controlled here.
