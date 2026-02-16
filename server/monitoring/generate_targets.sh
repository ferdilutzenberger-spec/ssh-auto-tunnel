#!/usr/bin/env bash
set -euo pipefail

AUTH="/home/tunnel/.ssh/authorized_keys"
OUT_DIR="$(dirname "$0")/prometheus/targets"
OUT_FILE="${OUT_DIR}/tunnel_ports.json"

mkdir -p "$OUT_DIR"

if [[ ! -f "$AUTH" ]]; then
  echo "[]">"$OUT_FILE"
  exit 0
fi

PORTS=$(grep -oE 'permitlisten="127\.0\.0\.1:[0-9]+"' "$AUTH" | grep -oE '[0-9]+' | sort -n | uniq || true)

if [[ -z "$PORTS" ]]; then
  echo "[]">"$OUT_FILE"
  exit 0
fi

# Build Prometheus file_sd json
# one group with multiple targets
targets=()
for p in $PORTS; do
  targets+=("127.0.0.1:${p}")
done

python3 - <<PY
import json
targets = ${targets!r}
print(json.dumps([{"targets": targets}], indent=2))
PY > "$OUT_FILE"
echo "[*] Wrote $OUT_FILE"
