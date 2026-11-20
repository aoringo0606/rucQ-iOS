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
