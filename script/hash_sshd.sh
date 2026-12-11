#!/usr/bin/env bash
set -euo pipefail
: "${N8N_WEBHOOK_URL:?Defina la URL de producción del webhook}"
: "${N8N_WEBHOOK_KEY:?Defina la clave de la credencial Header Auth}"
archivo=${SSHD_CONFIG:-/etc/ssh/sshd_config}
host=${MONITOR_HOST:-nutrianimales-srv01}
[[ $host =~ ^[a-zA-Z0-9._-]+$ ]] || { echo "Host inválido" >&2; exit 1; }
if command -v sha256sum >/dev/null; then
  resultado=$(sha256sum < "$archivo")
else
  resultado=$(shasum -a 256 < "$archivo")
fi
hash=${resultado%% *}
fecha=$(date -u +%Y-%m-%dT%H:%M:%SZ)
json=$(printf '{"hash_sshd":"%s","timestamp":"%s","host":"%s"}' "$hash" "$fecha" "$host")
printf '%s\n' "$json"
curl --silent --show-error --fail --connect-timeout 5 --max-time 50 \
  -H 'Content-Type: application/json' -H "X-Monitor-Key: $N8N_WEBHOOK_KEY" \
  --data-binary "$json" "$N8N_WEBHOOK_URL"
printf '\n'
