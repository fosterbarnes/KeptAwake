#requires -Version 7.0
$ErrorActionPreference = 'Stop'

# Shared paths and helpers for every .scripts entry point. Adapted from base's scriptHelper.ps1 for an
# Xcode project on macOS: xcodebuild replaces dotnet, and the version comes from Configuration.xcconfig.
if (-not $IsMacOS) { throw 'These scripts need macOS (xcodebuild, codesign, ditto).' }
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$projectName = 'KeptAwake'
# Xcode workspace, scheme and old process name keep upstream's name.
$upstreamName = 'KeepingYouAwake'
$workspace = Join-Path $repoRoot "$upstreamName.xcworkspace"
$scheme = $upstreamName
$xcconfig = Join-Path $repoRoot 'Configuration.xcconfig'
$derivedData = Join-Path $repoRoot 'build'
$buildNotes = Join-Path $repoRoot 'buildNotes.txt'
$readme = Join-Path $repoRoot 'README.md'
$publishFolder = Join-Path $repoRoot 'publish'
$iconPng = Join-Path $repoRoot '.res' 'icon' 'icon.png'
$installedApp = "/Applications/$projectName.app"
# The bundle identifier is upstream's on purpose: settings and the URL scheme carry over.
$bundleId = 'info.marcel-dierkes.KeepingYouAwake'
$appPublisher = 'fosterbarnes'
$appURL = "https://github.com/$appPublisher/$projectName"
$ghRepo = "$appPublisher/$projectName"
# README download buttons are shared SVGs in fosterbarnes/res/btn.
$buttonURL = 'https://raw.githubusercontent.com/fosterbarnes/res/main/btn'
$versionContents = ([regex]::Match([IO.File]::ReadAllText($xcconfig), '(?m)^MARKETING_VERSION\s*=\s*(\S+)')).Groups[1].Value
if (-not $versionContents) { throw "MARKETING_VERSION not found in $xcconfig." }
$tag = "v$versionContents"
$noBom = New-Object System.Text.UTF8Encoding $false
$weztermExe = (Get-Command wezterm -ErrorAction SilentlyContinue)?.Source

function appPath {
    param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Release')
    Join-Path $derivedData 'Build' 'Products' $Configuration "$projectName.app"
}

function writeFileNoBom {
    param([Parameter(Mandatory)][string]$LiteralPath, [Parameter(Mandatory)][string]$Content)
    [IO.File]::WriteAllText($LiteralPath, $Content, $noBom)
}

function deleteDir {
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
    if (Test-Path -LiteralPath $Path) { throw "Could not remove '$Path'." }
}

function runNativeCommand {
    param([Parameter(Mandatory)][string]$FilePath, [Parameter(Mandatory)]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    & $FilePath @ArgumentList
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)." }
}

# xcodebuild is very chatty: keep its log in build/ and print only the summary, or the tail on failure.
function runXcodebuild {
    param([Parameter(Mandatory)][string[]]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    New-Item -ItemType Directory -Path $derivedData -Force | Out-Null
    $log = Join-Path $derivedData "$($Name -replace '\W', '-').log"
    & xcodebuild @ArgumentList -workspace $workspace -scheme $scheme -derivedDataPath $derivedData *> $log
    $code = $LASTEXITCODE
    Get-Content -LiteralPath $log | Where-Object { $_ -match '^\*\* |: error:|Executed \d+ tests?' } | Select-Object -Unique | ForEach-Object { Write-Host $_ }
    if ($code) {
        Get-Content -LiteralPath $log -Tail 40 | ForEach-Object { Write-Host $_ }
        throw "$Name failed (exit $code). Full log: $log"
    }
}

function buildApp {
    param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Release')
    runXcodebuild @('build', '-configuration', $Configuration, 'CODE_SIGN_IDENTITY=-') "xcodebuild $Configuration"
    appPath $Configuration
}

function quitApp {
    & osascript -e "quit app id `"$bundleId`"" 2>$null
    foreach ($i in 1..50) {
        if (-not (Get-Process -Name $projectName, $upstreamName -ErrorAction SilentlyContinue)) { return }
        Start-Sleep -Milliseconds 100
    }
    throw "$projectName did not quit."
}

function writeClearedLine {
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][int]$PadWidth, [switch]$NoNewline)
    Write-Host "`r$Text$(' ' * [Math]::Max(0, $PadWidth - $Text.Length))" -NoNewline:$NoNewline
}

function closeOut {
    param([int]$Seconds = 5, [switch]$KeepOpen)
    if ($KeepOpen) { return }
    if ($env:BASE_BUILD_PIPELINE) { return }
    if ($Seconds -lt 0) { $Seconds = 0 }
    if ($Seconds -gt 0) {
        $pad = "closing after $Seconds seconds..."
        foreach ($n in $Seconds..1) {
            writeClearedLine -Text "closing after $n seconds..." -PadWidth $pad.Length -NoNewline
            Start-Sleep -Seconds 1
        }
        writeClearedLine -Text 'closing...' -PadWidth $pad.Length
    }
    $caller = $MyInvocation.PSCommandPath
    if ([string]::IsNullOrWhiteSpace($caller)) { return }
    $argv = [Environment]::GetCommandLineArgs()
    $fileArg = $null
    for ($i = 0; $i -lt $argv.Length; $i++) {
        if ("$($argv[$i])" -match '^(?i)-File$|^(?i)-f$') {
            if ($i + 1 -lt $argv.Length) { $fileArg = $argv[$i + 1] }
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($fileArg)) { return }
    try {
        $fileFull = [IO.Path]::GetFullPath($fileArg)
        $callerFull = [IO.Path]::GetFullPath($caller)
    } catch { return }
    if (-not [string]::Equals($fileFull, $callerFull, [StringComparison]::OrdinalIgnoreCase)) { return }
    try {
        if ($env:SCRIPT_OWN_PANE -and $env:WEZTERM_PANE -and $weztermExe) { & $weztermExe @('cli', 'kill-pane', '--pane-id', $env:WEZTERM_PANE) }
    } catch { }
    [Environment]::Exit(0)
}

function openUrl {
    param([Parameter(Mandatory)][string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { throw 'openUrl requires a URL.' }
    & open $Url
}

function buildAssetName {
    param([string]$Extension = 'zip')
    "${projectName}_v${versionContents}_macos-universal.${Extension}"
}

# Tests, builds Release, and zips the app into publish/.
function buildAll {
    $previousPipeline = $env:BASE_BUILD_PIPELINE
    try {
        $env:BASE_BUILD_PIPELINE = '1'
        deleteDir $publishFolder
        & (Join-Path $PSScriptRoot 'build.ps1')
        New-Item -ItemType Directory -Path $publishFolder -Force | Out-Null
        $zip = Join-Path $publishFolder (buildAssetName)
        runNativeCommand ditto @('-c', '-k', '--keepParent', (appPath 'Release'), $zip) 'ditto zip'
        Write-Host "Packaged $zip"
        & (Join-Path $PSScriptRoot 'updateReadme.ps1')
    } finally {
        $env:BASE_BUILD_PIPELINE = $previousPipeline
    }
}

Set-Location -LiteralPath $repoRoot
