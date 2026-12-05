#!/usr/bin/env bash
# mazare ブランドのアプリアイコン（1024）から iOS / Web / Capacitor / Android 用を同期する。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MASTER="${ROOT}/apps/mazare-ios/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
CAP_IOS="${ROOT}/ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png"

if [[ ! -f "$MASTER" ]]; then
  echo "Missing mazare master icon: $MASTER" >&2
  echo "Place a 1024×1024 PNG (orange m on #080810) at the path above." >&2
  exit 1
fi

resize() {
  local size="$1"
  local out="$2"
  mkdir -p "$(dirname "$out")"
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

if [[ -d "$(dirname "$CAP_IOS")" ]]; then
  cp "$MASTER" "$CAP_IOS"
  echo "Updated Capacitor iOS AppIcon"
fi

ANDROID_RES="${ROOT}/android/app/src/main/res"
if [[ -d "$ANDROID_RES" ]]; then
  # Legacy launcher + adaptive foreground (Capacitor Android template)
  resize 48 "${ANDROID_RES}/mipmap-mdpi/ic_launcher.png"
  resize 48 "${ANDROID_RES}/mipmap-mdpi/ic_launcher_round.png"
  resize 108 "${ANDROID_RES}/mipmap-mdpi/ic_launcher_foreground.png"

  resize 72 "${ANDROID_RES}/mipmap-hdpi/ic_launcher.png"
  resize 72 "${ANDROID_RES}/mipmap-hdpi/ic_launcher_round.png"
  resize 162 "${ANDROID_RES}/mipmap-hdpi/ic_launcher_foreground.png"

  resize 96 "${ANDROID_RES}/mipmap-xhdpi/ic_launcher.png"
  resize 96 "${ANDROID_RES}/mipmap-xhdpi/ic_launcher_round.png"
  resize 216 "${ANDROID_RES}/mipmap-xhdpi/ic_launcher_foreground.png"

  resize 144 "${ANDROID_RES}/mipmap-xxhdpi/ic_launcher.png"
  resize 144 "${ANDROID_RES}/mipmap-xxhdpi/ic_launcher_round.png"
  resize 324 "${ANDROID_RES}/mipmap-xxhdpi/ic_launcher_foreground.png"

  resize 192 "${ANDROID_RES}/mipmap-xxxhdpi/ic_launcher.png"
  resize 192 "${ANDROID_RES}/mipmap-xxxhdpi/ic_launcher_round.png"
  resize 432 "${ANDROID_RES}/mipmap-xxxhdpi/ic_launcher_foreground.png"

  echo "Updated Android launcher icons"
fi

echo "Done."
echo "次: Capacitor は \`npm run cap:sync\`、Swift iOS は Xcode でクリーンビルド後、ホーム画面のショートカットを削除して入れ直してください。"