# post-media の Cached Egress 対策

Supabase Storage の **Cached Egress** は、同じオブジェクトを何度も配信すると増えます。特にマイページの **3列グリッド** や iOS の **飲みログ** で動画 URL を読むと、本体 MP4 がその都度カウントされます。

## 方針

1. **アップロード時** に軽量オブジェクトを別ファイルで保存する  
   - 画像: `{元パスの拡張子直前}-thumb.jpg`（約 400px 幅 JPEG）  
   - 動画: `{...}-video-poster.jpg` または `{...}-poster.jpg`
2. **グリッド・一覧・LP カード** ではサムネ／ポスターのみ読む（動画本体は読まない）  
3. **ホームリール** などフル視聴 UI だけ本体をストリーミングする

## 実装箇所

| 層 | 内容 |
|----|------|
| Web アップロード | `lib/guest-post/uploadMedia.ts`, `lib/upload/imageThumb.ts` |
| Web URL 規約 | `lib/media/storageMediaUrls.ts` |
| Web 表示 | `components/media/GridMediaPreview.tsx`（マイページグリッド、LP） |
| iOS アップロード | `GuestPostRepository` + `ImageThumbGenerator` |
| iOS 表示 | `PostMediaResolver.gridPreview`, `PostGridThumbnailView` |
| iOS キャッシュ | `MazareApp` の `URLCache` 拡大 |

## 既存投稿（サムネなし）

`GridMediaPreview` / iOS は サムネ・ポスター → 本体画像 → 店舗画像の順で試し、まだ無い場合は **動画 URL から 1 フレームを生成**して表示します（クライアント側キャッシュあり）。Storage に `-video-poster.jpg` を永続化したい場合は `node --env-file=.env.local scripts/backfill-video-posters.mjs`（ffmpeg 必須）を一度実行してください。

## 運用メモ

- 新規投稿は Web / iOS どちらからでもサムネ付きで保存されます。  
- egress スパイクの調査は Supabase Dashboard の Storage メトリクスと、該当日のデプロイ・グリッド UI 変更を照合してください。