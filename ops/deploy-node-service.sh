#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" != 0 ]]; then
  echo 'Run this installed helper through sudo.' >&2
  exit 1
fi

app="${1:?app required}"
source_dir="$(realpath -e "${2:?source directory required}")"
sha="${3:?source commit required}"
env_json="$(realpath -e "${4:?environment JSON required}")"

case "$app" in
  node-users) service=mocktest-node-users; port=4000 ;;
  node-author) service=mocktest-node-author; port=4001 ;;
  node-superadmin) service=mocktest-node-superadmin; port=4002 ;;
  cashfree-payments) service=mocktest-cashfree-payments; port=4003 ;;
  *) echo 'Unsupported service.' >&2; exit 1 ;;
esac

[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo 'Invalid commit SHA.' >&2; exit 1; }
[[ "$source_dir" == '/opt/actions-runner-prodconfigs/_work/prodconfigs/prodconfigs/app-source' ]] || {
  echo 'Source directory must be the prodconfigs Actions checkout.' >&2
  exit 1
}
[[ "$env_json" == /opt/actions-runner-prodconfigs/_work/_temp/* ]] || {
  echo 'Environment file must be in the prodconfigs runner temp directory.' >&2
  exit 1
}
[[ -f "$source_dir/package.json" && -d "$source_dir/node_modules" ]] || {
  echo 'Source checkout or production dependencies are missing.' >&2
  exit 1
}
[[ "$(stat -c %U "$env_json")" == ghrunner && "$(stat -c %a "$env_json")" == 600 ]] || {
  echo 'Environment file ownership or mode is invalid.' >&2
  exit 1
}

if ! getent passwd mocktest >/dev/null; then
  useradd --system --home-dir /nonexistent --shell /usr/sbin/nologin mocktest
fi

root="/opt/mocktest/$service"
release="$root/releases/$sha"
env_file="/etc/mocktest/$service.env"
unit="/etc/systemd/system/$service.service"
install -d -o root -g mocktest -m 0750 "$root" "$root/releases" /etc/mocktest
if [[ ! -d "$release" ]]; then
  install -d -o root -g mocktest -m 0750 "$release"
  tar -C "$source_dir" --exclude='./.git' -cf - . | tar -C "$release" -xf -
  chown -R root:mocktest "$release"
  find "$release" -type d -exec chmod 0750 {} +
  find "$release" -type f -exec chmod 0640 {} +
fi

env_tmp="$(mktemp "/etc/mocktest/$service.env.XXXXXX")"
env_backup=''
cleanup() {
  rm -f "$env_tmp"
  [[ -z "$env_backup" ]] || rm -f "$env_backup"
}
trap cleanup EXIT
if [[ -f "$env_file" ]]; then
  env_backup="$(mktemp "/etc/mocktest/$service.env.backup.XXXXXX")"
  cp -p "$env_file" "$env_backup"
fi

NODE_SERVICE_PORT="$port" /usr/local/bin/node --input-type=module - "$env_json" >"$env_tmp" <<'NODE'
import fs from 'node:fs'
const values = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'))
values.PORT = process.env.NODE_SERVICE_PORT
values.NODE_ENV = 'production'
for (const [key, value] of Object.entries(values)) {
  if (!/^[A-Z][A-Z0-9_]*$/.test(key) || typeof value !== 'string' || /[\r\n\0]/.test(value)) {
    throw new Error(`Invalid environment value: ${key}`)
  }
  const escaped = value.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\$/g, '\\$')
  process.stdout.write(`${key}="${escaped}"\n`)
}
NODE
chown root:mocktest "$env_tmp"
chmod 0640 "$env_tmp"
mv -f "$env_tmp" "$env_file"

cat >"$unit" <<UNIT
[Unit]
Description=MockTest $app service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=mocktest
Group=mocktest
WorkingDirectory=$root/current
EnvironmentFile=$env_file
ExecStart=/usr/local/bin/node src/index.js
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/lib/mocktest/$service
UMask=0027

[Install]
WantedBy=multi-user.target
UNIT
chmod 0644 "$unit"
install -d -o mocktest -g mocktest -m 0750 "/var/lib/mocktest/$service"

old_target="$(readlink -f "$root/current" 2>/dev/null || true)"
ln -sfn "$release" "$root/current.next"
mv -Tf "$root/current.next" "$root/current"
systemctl daemon-reload
systemctl enable "$service.service"
if ! systemctl restart "$service.service" || ! systemctl is-active --quiet "$service.service"; then
  if [[ -n "$old_target" ]]; then
    ln -sfn "$old_target" "$root/current.next"
    mv -Tf "$root/current.next" "$root/current"
  fi
  if [[ -n "$env_backup" ]]; then cp -p "$env_backup" "$env_file"; fi
  systemctl restart "$service.service" || true
  echo 'Service start failed; restored the previous release where available.' >&2
  exit 1
fi
echo "$service is active on localhost port $port."
