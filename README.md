# LHSync Scoop bucket

[LHSync](https://github.com/LHSync/LHSync) の Windows x64 向け Scoop バケットです。

## インストール

SteamVR を使う Windows ユーザーで Scoop を実行します。SteamVR を一度起動してから終了してください。既存の LHSync または QuestLHSync のドライバーが登録済みの場合は、先にアンインストールするか登録を解除してください。

非公開バケットを追加するには、Git からこのリポジトリを読み取れる認証が必要です。

```powershell
scoop bucket add lhsync https://github.com/mi-24v/sccop-lhsync.git
scoop install lhsync/lhsync
```

スタートメニューから LHSync を起動できます。Steam Frame にヘッドセット用コンポーネントを導入するには、LHSync の **Modules → Install over SSH** を使います。

## 更新とアンインストール

SteamVR と LHSync を終了してから、`scoop update lhsync` または `scoop uninstall lhsync` を実行します。アンインストール後も `%LOCALAPPDATA%\LHSync` のユーザーデータは保持されます。

[ローカルでの検証手順と実機結果](docs/verification.md)
