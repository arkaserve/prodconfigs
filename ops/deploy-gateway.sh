#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" != 0 ]]; then
  echo 'Gateway installer must run through the restricted sudo rule.' >&2
  exit 1
fi

SOURCE=/opt/actions-runner-prodconfigs/_work/prodconfigs/prodconfigs/ops/Caddyfile
test -f "$SOURCE"

if ! command -v caddy >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq debian-keyring debian-archive-keyring apt-transport-https curl gnupg
  curl --fail --silent --show-error --location https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
    | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl --fail --silent --show-error --location https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
    -o /etc/apt/sources.list.d/caddy-stable.list
  chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -qq
  apt-get install -y -qq caddy
fi

candidate="$(mktemp /etc/caddy/Caddyfile.XXXXXX)"
trap 'rm -f "$candidate"' EXIT
install -m 0644 "$SOURCE" "$candidate"
caddy validate --config "$candidate" --adapter caddyfile

backup="$(mktemp /etc/caddy/Caddyfile.backup.XXXXXX)"
if test -f /etc/caddy/Caddyfile; then
  cp /etc/caddy/Caddyfile "$backup"
else
  : > "$backup"
fi
install -m 0644 "$candidate" /etc/caddy/Caddyfile
systemctl stop nginx || true
if ! systemctl enable --now caddy || ! systemctl restart caddy; then
  cp "$backup" /etc/caddy/Caddyfile
  systemctl start nginx || true
  echo 'Caddy failed; restored the previous listener.' >&2
  exit 1
fi
systemctl disable nginx || true
rm -f "$backup"
systemctl is-active --quiet caddy
echo 'Caddy gateway is active on OCI.'
