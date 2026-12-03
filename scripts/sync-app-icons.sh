#!/usr/bin/env bash
# mazare ブランドのアプリアイコン（1024）から iOS / Web / Capacitor 用を同期する。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MASTER="${ROOT}/apps/mazare-ios/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
CAP_LEGACY="${ROOT}/ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png"

if [[ ! -f "$MASTER" ]]; then
  if [[ -f "$CAP_LEGACY" ]]; then
    mkdir -p "$(dirname "$MASTER")"
    cp "$CAP_LEGACY" "$MASTER"
  else
    echo "Missing master icon: $MASTER" >&2
    exit 1
  fi
fi

resize() {
  local size="$1"
  local out="$2"
  sips -z "$size" "$size" "$MASTER" --out "$out" >/dev/null
}

echo "Syncing from $MASTER"

resize 512 "${ROOT}/public/icon-512.png"
resize 192 "${ROOT}/public/icon-192.png"
resize 180 "${ROOT}/public/apple-touch-icon.png"
resize 32 "${ROOT}/public/favicon-32x32.png"
resize 16 "${ROOT}/public/favicon-16x16.png"
resize 180 "${ROOT}/app/apple-icon.png"
resize 32 "${ROOT}/app/icon.png"

if [[ -d "${ROOT}/ios/App/App/Assets.xcassets/AppIcon.appiconset" ]]; then
  cp "$MASTER" "${ROOT}/ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png"
fi

echo "Done. Rebuild the iOS app (and run cap sync if using Capacitor)."