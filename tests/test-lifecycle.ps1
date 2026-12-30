[CmdletBinding()]
param([Parameter(Mandatory)] [string] $ScoopScript)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$ScoopScript = (Resolve-Path -LiteralPath $ScoopScript).Path
$shell = (Get-Process -Id $PID).Path
$manifestPath = Join-Path $PSScriptRoot '../bucket/lhsync.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$releaseVersion = $manifest.version
$oldVersion = '0.0.1'
$utf8 = [Text.UTF8Encoding]::new($false)

function Invoke-TestScoop {
    param([string[]] $Arguments, [string] $ExpectedError)

    $output = & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $scoopLauncher $ScoopScript @Arguments
    $exitCode = $LASTEXITCODE
    $output | Write-Host
    if ($ExpectedError) {
        if (!$exitCode -or ($output -join "`n") -notlike "*$ExpectedError*") {
            throw "Scoop $($Arguments -join ' ') should have failed with '$ExpectedError' (exit $exitCode)."
        }
    } elseif ($exitCode) {
        throw "Scoop $($Arguments -join ' ') failed (exit $exitCode)."
    }
}

function Write-TestManifest([string] $Version) {
    $manifest.version = $Version
    [IO.File]::WriteAllText($testManifestPath, ($manifest | ConvertTo-Json -Depth 100), $utf8)
}

function Write-TestRegistry {
    $registry = @{
        runtime = @($steamVr)
        config = @('unrelated SteamVR setting')
        external_drivers = @($otherDriver)
    }
    [IO.File]::WriteAllText($registryPath, ($registry | ConvertTo-Json), $utf8)
}

function Assert-Drivers([string] $LHSyncDriver) {
    $registry = Get-Content -LiteralPath $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $expected = @($otherDriver)
    if ($LHSyncDriver) { $expected += $LHSyncDriver }
    if (($registry.external_drivers -join '|') -ine ($expected -join '|')) {
        throw "Unexpected SteamVR registrations: $($registry.external_drivers -join ', ')"
    }
    if ($registry.config[0] -cne 'unrelated SteamVR setting') {
        throw 'The unrelated SteamVR setting was changed.'
    }
}

function Assert-Install([string] $Version, [switch] $NoJunction) {
    $prefix = Join-Path $appRoot $(if ($NoJunction) { $Version } else { 'current' })
    $driverPath = Join-Path $prefix 'lhsync'
    $expectedExe = [IO.Path]::GetFullPath((Join-Path $driverPath 'bin/win64/LHSync.exe'))
    $target = $shortcutShell.CreateShortcut($shortcut).TargetPath
    if (!(Test-Path -LiteralPath $expectedExe -PathType Leaf) -or
        !(Test-Path -LiteralPath $shortcut -PathType Leaf) -or $target -ine $expectedExe) {
        throw "LHSync $Version executable or shortcut is missing from '$prefix'."
    }
    $metadata = Get-Content -LiteralPath (Join-Path $prefix 'scoop-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($metadata.version -ne $Version) {
        throw "Expected active LHSync version $Version, found $($metadata.version)."
    }
    Assert-Drivers $driverPath
}

function Assert-Removed {
    if ((Test-Path -LiteralPath $appRoot) -or (Test-Path -LiteralPath $shortcut)) {
        throw 'LHSync files or its shortcut remain after removal.'
    }
    if (!(Test-Path -LiteralPath $userData -PathType Leaf)) {
        throw 'LHSync user data was removed.'
    }
    Assert-Drivers
}

$shortcut = Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\Scoop Apps\LHSync.lnk'
if (Test-Path -LiteralPath $shortcut) { throw 'Use a clean Windows runner without an LHSync shortcut.' }

$work = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ("lhsync-ci-" + [guid]::NewGuid()))
$savedEnvironment = @{}
try {
    $isolatedEnvironment = @{
        SCOOP = Join-Path $work.FullName 'Scoop'
        SCOOP_GLOBAL = Join-Path $work.FullName 'ScoopGlobal'
        SCOOP_CACHE = Join-Path $work.FullName 'Cache'
        XDG_CONFIG_HOME = Join-Path $work.FullName 'Config'
        LOCALAPPDATA = Join-Path $work.FullName 'LocalAppData'
        LHSYNC_TEST_REGISTRATION_FAILURE = $null
    }
    foreach ($name in $isolatedEnvironment.Keys) {
        $savedEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $isolatedEnvironment[$name])
    }

    $testManifestPath = Join-Path $work.FullName 'lhsync.json'
    $scoopLauncher = Join-Path $work.FullName 'invoke-scoop.ps1'
    # Scoop dispatches subcommands as scripts. Propagate the child script's exit code.
    @'
param([string] $ScoopScript)
& $ScoopScript @args
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $scoopLauncher
    $appRoot = Join-Path $env:SCOOP 'apps/lhsync'
    $steamVr = Join-Path $work.FullName 'Fake SteamVR'
    $vrPathReg = Join-Path $steamVr 'bin/win64/vrpathreg.exe'
    $registryPath = Join-Path $env:LOCALAPPDATA 'openvr/openvrpaths.vrpath'
    $userData = Join-Path $env:LOCALAPPDATA 'LHSync/keep.txt'
    $otherDriver = Join-Path $work.FullName 'Unrelated Driver'
    $shortcutShell = New-Object -ComObject WScript.Shell
    New-Item -ItemType Directory -Force -Path @(
        (Split-Path -Parent $vrPathReg), (Split-Path -Parent $registryPath), (Split-Path -Parent $userData)
    ) | Out-Null
    Set-Content -LiteralPath $userData -Value 'LHSync settings'
    Write-TestRegistry

    $compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    & $compiler /nologo /target:exe /reference:System.Web.Extensions.dll "/out:$vrPathReg" (Join-Path $PSScriptRoot 'FakeVrPathReg.cs')
    if ($LASTEXITCODE) { throw 'Could not compile the mock vrpathreg.exe.' }

    Invoke-TestScoop -Arguments @('config', 'last_update', (Get-Date).ToString('o'))
    Invoke-TestScoop -Arguments @('config', 'use_isolated_path', 'true')
    Invoke-TestScoop -Arguments @('config', 'aria2-enabled', 'false')
    $installCommand = @('install', '--no-update-scoop', '--independent', $testManifestPath)
    $updateCommand = @('update', '--independent', 'lhsync')
    $uninstallCommand = @('uninstall', 'lhsync')

    Write-Host 'Fresh installation failure after partially writing the SteamVR registration'
    Write-TestManifest $oldVersion
    $env:LHSYNC_TEST_REGISTRATION_FAILURE = 'partial'
    Invoke-TestScoop -Arguments $installCommand -ExpectedError 'vrpathreg exited with code 18'
    Assert-Removed

    Write-Host 'Successful installation and update with a stable current registration'
    Remove-Item Env:LHSYNC_TEST_REGISTRATION_FAILURE
    Invoke-TestScoop -Arguments $installCommand
    Assert-Install $oldVersion
    Write-TestManifest $releaseVersion
    $env:LHSYNC_TEST_REGISTRATION_FAILURE = 'reject'
    Invoke-TestScoop -Arguments $updateCommand
    Assert-Install $releaseVersion

    Write-Host 'Failed forced reinstall with another backup of the same version'
    $previousBackup = Join-Path $appRoot "_$releaseVersion.old"
    New-Item -ItemType Directory -Path $previousBackup | Out-Null
    $otherManifest = Get-Content -LiteralPath (Join-Path $appRoot 'current/scoop-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $otherManifest.description = 'Another revision of the same release'
    $otherManifestPath = Join-Path $previousBackup 'scoop-manifest.json'
    [IO.File]::WriteAllText($otherManifestPath, ($otherManifest | ConvertTo-Json -Depth 100), $utf8)
    (Get-Item -LiteralPath $previousBackup).LastWriteTime = (Get-Date).AddHours(1)
    Write-TestRegistry
    Invoke-TestScoop -Arguments ($updateCommand + '--force') -ExpectedError 'vrpathreg exited with code 17'
    Assert-Install $releaseVersion
    if (!(Test-Path -LiteralPath $otherManifestPath -PathType Leaf)) {
        throw 'The unrelated same-version backup was replaced.'
    }
    Remove-Item Env:LHSYNC_TEST_REGISTRATION_FAILURE
    Invoke-TestScoop -Arguments $uninstallCommand
    Assert-Removed

    Write-Host 'Failed update without a current junction, then retry and remove'
    Invoke-TestScoop -Arguments @('config', 'no_junction', 'true')
    Write-TestManifest $oldVersion
    Invoke-TestScoop -Arguments $installCommand
    Assert-Install $oldVersion -NoJunction
    Write-TestManifest $releaseVersion
    $env:LHSYNC_TEST_REGISTRATION_FAILURE = 'partial'
    Invoke-TestScoop -Arguments $updateCommand -ExpectedError 'vrpathreg exited with code 18'
    Assert-Install $oldVersion -NoJunction
    if (Test-Path -LiteralPath (Join-Path $appRoot $releaseVersion)) {
        throw 'The failed update left its version directory behind.'
    }
    Remove-Item Env:LHSYNC_TEST_REGISTRATION_FAILURE
    Invoke-TestScoop -Arguments $updateCommand
    Assert-Install $releaseVersion -NoJunction
    Invoke-TestScoop -Arguments $uninstallCommand
    Assert-Removed
    Write-Host "Scoop lifecycle passed in PowerShell $($PSVersionTable.PSVersion)."
} finally {
    if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force }
    foreach ($name in $savedEnvironment.Keys) {
        [Environment]::SetEnvironmentVariable($name, $savedEnvironment[$name])
    }
    Remove-Item -LiteralPath $work.FullName -Recurse -Force
}
