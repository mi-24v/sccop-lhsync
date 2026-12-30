# LHSync Scoop bucket

[LHSync](https://github.com/LHSync/LHSync) の Windows x64 向け Scoop バケットです。

## 公開前に Windows で試す

通常のユーザー権限で Scoop を使います。同じユーザーで SteamVR を一度起動してから終了してください。既存の LHSync または QuestLHSync の Windows ドライバーが登録済みの場合は、先にアンインストールするか登録を解除してください。

このリポジトリを Windows にコピーし、リポジトリのルートから実行します。

```powershell
scoop install .\bucket\lhsync.json
scoop prefix lhsync
```

SteamVR が記録したインストール先から `vrpathreg.exe` を探し、登録済みのドライバーを表示します。

```powershell
$vrPathsFile = Join-Path $env:LOCALAPPDATA 'openvr\openvrpaths.vrpath'
$vrPaths = Get-Content -LiteralPath $vrPathsFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
$vrPathReg = $vrPaths.runtime | Where-Object { $_ } |
    ForEach-Object { Join-Path $_ 'bin\win64\vrpathreg.exe' } |
    Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
    Select-Object -First 1
if (!$vrPathReg) { throw 'SteamVR vrpathreg.exe was not found.' }
& $vrPathReg show
```

1. 出力の外部ドライバー一覧で、Scoop 配下の `current\lhsync` が1件だけ登録されていることを確認します。Scoop でジャンクションを無効にしている場合は、バージョン番号のディレクトリを確認します。
2. スタートメニューから LHSync を開き、SteamVR を起動してドライバーが読み込まれることを確認します。Steam Frame で動作も試す場合は、LHSync の **Modules → Install over SSH** からヘッドセット側を導入します。
3. SteamVR と LHSync を終了し、`scoop uninstall lhsync` を実行します。同じ PowerShell で `& $vrPathReg show` をもう一度実行し、Scoop のドライバー登録が消えたことを確認します。

Windows 側を削除しても `%LOCALAPPDATA%\LHSync` のデータと Steam Frame 側の導入状態は残ります。

## バケットとして配布する

このリポジトリの URL を指定します。手元のコミットを使って試す場合は `<repository-url>` を Windows 上のリポジトリの絶対パスに置き換えられます。

```powershell
scoop bucket add lhsync <repository-url>
scoop install lhsync/lhsync
```

バケット経由でインストールすると、次のバージョンを公開したときに `scoop update lhsync` で更新できます。更新前に SteamVR と LHSync を終了してください。
