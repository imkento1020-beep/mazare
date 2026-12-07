# mazare icon kit

ブランド用アイコン一式（Claude で生成したキットのコピー）。

## iOS（Swift `apps/mazare-ios`）

- `ios/AppIcon.appiconset/` を `apps/mazare-ios/Resources/Assets.xcassets/AppIcon.appiconset/` に反映済み。
- **1024×1024**: 通常 / ダーク / ティント（`Contents.json` 参照）。

## Web / Capacitor / Android

マスターは上記 `AppIcon-1024.png`。サイズ展開はリポジトリルートで:

```bash
npm run icons:sync
```

## patterns/

SNS・資料用のバリエーション（標準ダーク、白背景、朱背景など）。

## web/

`favicon.ico` — `public/favicon.ico` にもコピー済み（PNG 系は `icons:sync` で `AppIcon-1024` から生成）。