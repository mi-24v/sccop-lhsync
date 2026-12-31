# 検証手順と実機結果

## LHSync 2.0.2 の実機結果

2026年12月31日に、Windows x64 と Steam Frame で確認しました。

| 操作 | 確認結果 |
| --- | --- |
| Windows にインストール | SteamVR の外部ドライバーに `lhsync` が1件登録され、Scoop 配下の `current\lhsync` を指していました。 |
| Steam Frame に SSH でインストール | `lhsyncd` 2.0.2 と `lhsync_frame` が導入されました。ユーザーサービスの自動起動、SteamVR へのドライバー登録、ローカルソケットの待受、TCP 47280 と UDP 47281 の待受を確認しました。 |
| トラッキングの確認 | LHSync のベースステーション一覧は当初0台でした。PC 側の Vive Tracker を起動すると認識が進みました。アンインストール前に、LHSync の **Status** が **Aligned** になり、Vive Tracker の表示位置が実物と一致することを確認しました。 |
| Windows でアンインストール | SteamVR の `lhsync` 登録、Scoop の本体フォルダー、スタートメニューのショートカットが消えました。Standable、Virtual Desktop、Space Calibrator の登録は残りました。 |
| Steam Frame でアンインストール | 本体、ユーザーサービスと自動起動リンク、ドライバー登録が消え、ネットワーク待受が終了しました。ロード済みドライバーのソケット、SSH で転送したアーカイブ、展開フォルダーは残りました。 |
| Steam Frame を再起動 | ドライバーのソケット、`/tmp/LHSync-frame.tar.gz`、`/tmp/LHSync-frame/` が消えました。SteamVR は稼働し、LHSync のサービスやドライバー登録は復活しませんでした。 |

Windows には `%LOCALAPPDATA%\LHSync` の `headsets\`、`gravity.json`、`headsets.json`、`lhsync.log`、`room.json` と、Scoop のダウンロードキャッシュ1件（27.9 MB）が残りました。SteamVR 自身のログや、LHSync が有効にした場合の `steamvr.activateMultipleDrivers` は削除対象外です。

### CI で確認する範囲

GitHub Actions では Ubuntu でマニフェストと公式 ZIP を検証します。Windows PowerShell 5.1 と PowerShell 7 では、模擬 `vrpathreg.exe` を使い、Scoop のインストール・更新・アンインストールと、登録に失敗した場合の復元を検証します。

## Windows で再現する

[README の前提条件](../README.md#前提条件)を満たした上で、リポジトリのルートから公開前のマニフェストを試せます。

```powershell
scoop install .\bucket\lhsync.json
scoop prefix lhsync
```

### ローカルマニフェストで更新を試す

1. 上のコマンドで旧バージョンをインストールします。
2. `bucket\lhsync.json` を新バージョンのマニフェストに差し替えます。
3. SteamVR と LHSync を終了してから、`scoop update lhsync` を実行します。

バケット経由での更新を試す場合は、README の手順でバケットを追加し、更新用のマニフェストをその Git リポジトリに反映します。

### ドライバー登録を確認する

SteamVR が記録したインストール先から `vrpathreg.exe` を探します。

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

インストール・更新後は、Scoop 配下の `current\lhsync` が外部ドライバー一覧に1件あることを確認します。Scoop のジャンクションを無効にしている場合は、バージョン番号のディレクトリを確認します。

## Steam Frame で動作を確認する

1. Windows の LHSync で **Modules → Install over SSH** を実行します。Frame 側の SteamVR が稼働中の場合は再起動します。
2. Steam Frame から Windows の SteamVR に接続します。ベースステーションと、Windows 側でペアリング済みの Lighthouse コントローラーまたはトラッカーをオンにします。LHSync 単体の動作を確認する間は Space Calibrator を無効にします。
3. Frame を装着して各ベースステーションを見ます。LHSync の **Status** が **Aligned** になり、デバイスの表示位置が実物と合うことを確認します。

**No base stations** で止まる場合は、先に Windows 側の SteamVR でコントローラーまたはトラッカーがトラッキングできていることを確認します。それでも変わらなければ、Status のベースステーション数と **Details → Host** の **Tap**、**Pose updates** を確認します。

## Windows でアンインストールを確認する

SteamVR と LHSync を終了してから、`$vrPathReg` を設定した PowerShell で実行します。外部ドライバー一覧から `lhsync` が消え、ほかの登録が残ることを確認します。

```powershell
scoop uninstall lhsync
& $vrPathReg show

Test-Path "$env:USERPROFILE\scoop\apps\lhsync"
Test-Path (Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\Scoop Apps\LHSync.lnk')
Get-ChildItem "$env:LOCALAPPDATA\LHSync" -Force -ErrorAction SilentlyContinue
scoop cache show lhsync
```

標準の Scoop 配置先では、2つの `Test-Path` は `False` になります。配置先を変更している場合は、インストール時の `scoop prefix lhsync` の出力を使って本体フォルダーを確認します。ダウンロードキャッシュは `scoop cache rm lhsync` で削除できます。

## Steam Frame でアンインストールを確認する

Frame のターミナルまたは SSH でアンインストーラーを実行します。

```sh
sh ~/.local/share/lhsync/uninstall.sh
```

以下のコマンドを実行し、サービスが `not-found` / `inactive` になり、`lhsync_frame` の登録と LHSync のネットワーク待受が消えたことを確認します。Frame を再起動して再度確認すると、ドライバーのソケットと SSH の一時ファイルも確認できます。

```sh
systemctl --user show lhsync.service -p LoadState -p ActiveState
/opt/steamvr/bin/linuxarm64/vrpathreg show
ss -H -lntu '( sport = :47280 or sport = :47281 )'

for path in "$HOME/.local/share/lhsync" "$HOME/.config/systemd/user/lhsync.service" \
  "$HOME/.config/systemd/user/default.target.wants/lhsync.service" \
  "/run/user/$(id -u)/lhsync/xrfds.sock" /tmp/LHSync-frame.tar.gz /tmp/LHSync-frame; do
  if [ -e "$path" ] || [ -L "$path" ]; then printf 'present %s\n' "$path"; else printf 'absent %s\n' "$path"; fi
done
```
