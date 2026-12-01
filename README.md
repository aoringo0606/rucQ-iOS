<div align="center">
  <br />
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="RucQ/Assets.xcassets/logo-white.imageset/logo-white.svg" />
    <img src=".github/logo.svg" alt="rucQ" width="380" />
  </picture>
  <br />
  <br />
  <p>traP の合宿支援サービス <strong>rucQ</strong> の iOS クライアントです。</p>
</div>

---

## ビルド方法

### 必要なもの

- Xcode（iOS 26.0 SDK 以降）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

```bash
brew install xcodegen
```

### 手順

1. `project.yml` から Xcode プロジェクトを生成します。

```bash
xcodegen generate
```

2. `RucQ.xcodeproj` を Xcode で開いてビルド・実行します。

```bash
open RucQ.xcodeproj
```

コマンドラインからビルドする場合は次のとおりです。

```bash
xcodebuild -project RucQ.xcodeproj -scheme RucQ -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

> [!NOTE]
> `Debug` 構成の接続先は `http://localhost:3002`、`Release` 構成の接続先は `https://rucq.trap.jp` です。

## TestFlight 配布

GitHub Actions の **Upload rucQ to TestFlight** を手動実行すると、Release ビルドを署名して App Store Connect にアップロードします。
配布には `xcode-27` ランナーを使い、iOS 27 以上の SDK でビルドします。アプリの最低対応 OS は iOS 26.0 です。

1. Apple Developer で対象の Bundle ID を登録し、Apple Distribution 証明書と、その証明書を含む App Store Connect 用プロビジョニングプロファイルを用意します。同じ Bundle ID で App Store Connect に iOS アプリを作成します。
2. フォークの **Settings → Environments** で `testflight` を作成し、以下の Environment secrets を登録します。既定の Bundle ID は `jp.trap.rucq` です。自分の Apple Developer チームで別の ID を使う場合は、同じ環境の Variables に `APPLE_BUNDLE_ID` を設定し、アプリとプロファイルにもその ID を使います。
3. **Actions → Upload rucQ to TestFlight → Run workflow** から配布対象のブランチを選んで実行します。アップロード後、Apple の処理が完了したら App Store Connect の **TestFlight** でテスターに割り当てます。外部テスター向けには必要に応じてベータ版アプリ審査に提出します。

| Secret | 設定値 |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer の Team ID |
| `APPLE_CERTIFICATE_BASE64` | Apple Distribution 証明書と秘密鍵を含む `.p12` の Base64 |
| `APPLE_CERTIFICATE_PASSWORD` | `.p12` のエクスポート時に設定したパスワード |
| `APPLE_PROVISIONING_PROFILE_BASE64` | 対象アプリの App Store Connect 用 `.mobileprovision` の Base64 |
| `APPSTORE_API_KEY_ID` | App Store Connect のチーム API キーの Key ID |
| `APPSTORE_API_ISSUER_ID` | 同じチーム API キーの Issuer ID |
| `APPSTORE_API_PRIVATE_KEY` | 同じチーム API キーの `.p8` ファイルの全文。ヘッダー、フッター、改行を含みます |

App Store Connect のチーム API キーには、ビルドをアップロードできるロール（Developer など）を付与します。`.p12` と `.mobileprovision` の Base64 は次のコマンドで生成できます。

```bash
base64 < distribution.p12 | tr -d '\r\n'
base64 < app.mobileprovision | tr -d '\r\n'
```

アプリのバージョンは `project.yml` の `MARKETING_VERSION`、ビルド番号は Actions の実行番号です。アップロード済みビルドの差し替えには **Run workflow** から新しい実行を開始します。既存のアプリにアップロードする場合は、実行番号が同じバージョンの登録済みビルド番号より大きいことを確認してください。

[Apple のビルドアップロード手順](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)
