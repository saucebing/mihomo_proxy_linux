#!/usr/bin/env bash
# 从机场拉取订阅节点，写入 config/providers/subscribe.yaml 并重启 mihomo
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/subscribe.env"
OUT="$ROOT/config/providers/subscribe.yaml"

if [[ -f "$ENV_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$ENV_FILE"
fi

SUB_URL="${SUB_URL:-}"
UA="${UA:-clash-verge/2.5.1}"

if [[ -z "$SUB_URL" ]]; then
  echo "Error: SUB_URL not set. Copy subscribe.env.example to subscribe.env and fill in your link."
  exit 1
fi

mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp)"

echo ">> Downloading subscription (UA: $UA)..."
if ! curl -fsSL -A "$UA" "$SUB_URL" -o "$TMP"; then
  echo "Error: download failed (403 / link expired / IP blocked)."
  echo "  1. Get a fresh link from your airport panel"
  echo "  2. Update subscribe.env"
  echo "  3. Run on a network where the link works"
  rm -f "$TMP"
  exit 1
fi

if head -1 "$TMP" | grep -qiE '<!DOCTYPE|<html'; then
  echo "Error: got HTML instead of YAML."
  rm -f "$TMP"
  exit 1
fi

mv "$TMP" "$OUT"
NODES=$(grep -cE '^\s+type: (trojan|ss|vmess|vless|hysteria)' "$OUT" || true)
echo ">> Saved to $OUT ($NODES nodes)"

cd "$ROOT"
if docker ps --format '{{.Names}}' | grep -qx mihomo; then
  echo ">> Restarting mihomo..."
  docker-compose restart mihomo
  sleep 2
  docker logs mihomo 2>&1 | tail -10
else
  echo ">> Start mihomo: docker-compose up -d"
fi
