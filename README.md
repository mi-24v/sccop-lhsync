# LHSync Scoop bucket

[LHSync](https://github.com/LHSync/LHSync) の Windows x64 向け非公式 Scoop バケットです。

## AI の利用

このバケットのマニフェスト、検証スクリプト、GitHub Actions など、大部分は `gpt-6.2-sol` を使って作成しました。README と検証ドキュメントの改稿には Aion 3.5 を使用しました。

## 前提条件

- SteamVR を使う Windows ユーザーで Scoop を実行してください。
- SteamVR を一度起動してから終了しておいてください。
- 既存の LHSync または QuestLHSync のドライバーが SteamVR に登録済みの場合は、先にアンインストールするか登録を解除してください。

## バケットの追加とインストール

```powershell
scoop bucket add lhsync https://github.com/mi-24v/sccop-lhsync.git
scoop install lhsync/lhsync
```

インストール後は、スタートメニューの **LHSync** から起動します。Steam Frame へのヘッドセット用コンポーネントの導入は、LHSync の **Modules → Install over SSH** で行います。

## 更新

SteamVR と LHSync を終了してから実行します。

```powershell
scoop update lhsync
```

## アンインストール

SteamVR と LHSync を終了してから実行します。`%LOCALAPPDATA%\LHSync` のユーザーデータは保持されます。Steam Frame 側のコンポーネントは Scoop の対象外なので、別途アンインストールしてください。

```powershell
scoop uninstall lhsync
```

## 関連ドキュメント

- [検証手順と実機結果](docs/verification.md) — ドライバー登録や Steam Frame の動作確認、アンインストール後の残留物の確認方法と、LHSync 2.0.2 の実機検証結果
