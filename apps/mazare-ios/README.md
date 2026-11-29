# mazare iOS（SwiftUI・本物のネイティブ）

Capacitor 版とは別の **ネイティブアプリ**です。コードはリポジトリ内にすべてあります。

## あなたがやること（3ステップ）

1. ターミナルで:
   ```bash
   cd /Users/kento/Desktop/mazare
   npm run ios:prepare
   ```

2. Xcode で開く:
   ```bash
   open apps/mazare-ios/mazare.xcodeproj
   ```

3. 上部の **mazare** スキーム・自分の **iPhone** を選び **▶ Run**  
   （初回だけ **Signing & Capabilities** で Apple ID チームを選ぶ）

## 機能の進捗

`docs/NATIVE_IOS_PARITY.md` を見てください。  
**全画面 Web 同等はこれから順に追加**します（このリポジトリで AI が実装）。

## 旧 Capacitor 版

`ios/App/App.xcworkspace` は **触らなくてよい**（凍結推奨）