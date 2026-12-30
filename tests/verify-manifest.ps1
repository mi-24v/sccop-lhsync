[CmdletBinding()]
param([string] $Archive)

$ErrorActionPreference = 'Stop'
$manifestPath = Join-Path $PSScriptRoot '../bucket/lhsync.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$package = $manifest.architecture.'64bit'

$work = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ("lhsync-manifest-" + [guid]::NewGuid()))
try {
    $scoopRef = if ($env:SCOOP_REF) { $env:SCOOP_REF } else { 'fdd8f6a77e42e9650a53b0a6f033b92f263e6dc5' }
    $schemaPath = Join-Path $work.FullName 'schema.json'
    Invoke-WebRequest "https://raw.githubusercontent.com/ScoopInstaller/Scoop/$scoopRef/schema.json" -OutFile $schemaPath
    if (!(Test-Json -LiteralPath $manifestPath -SchemaFile $schemaPath)) {
        throw 'LHSync does not match the Scoop manifest schema.'
    }

    if (!$Archive) {
        $Archive = Join-Path $work.FullName 'LHSync-windows.zip'
        Invoke-WebRequest $package.url -OutFile $Archive
    }
    if ((Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ine $package.hash) {
        throw 'The official Windows ZIP does not match the SHA-256 in the Scoop manifest.'
    }

    $zip = [IO.Compression.ZipFile]::OpenRead((Convert-Path -LiteralPath $Archive))
    try {
        $expectedFiles = @(
            ($manifest.shortcuts[0][0] -replace '\\', '/')
            'lhsync/bin/win64/driver_lhsync.dll'
            'lhsync/driver.vrdrivermanifest'
            'headset-parts/LHSync-frame.tar.gz'
            'adb/adb.exe'
        )
        foreach ($file in $expectedFiles) {
            if (!$zip.GetEntry("$($manifest.extract_dir)/$file")) {
                throw "The Windows ZIP does not contain $($manifest.extract_dir)/$file."
            }
        }
    } finally {
        $zip.Dispose()
    }
    Write-Host "Verified the Scoop manifest and LHSync $($manifest.version) Windows ZIP."
} finally {
    Remove-Item -LiteralPath $work.FullName -Recurse -Force
}
