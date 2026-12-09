#requires -Version 7.0
param([Alias('h')][switch]$Help, [Alias('t')][switch]$SkipTests, [Alias('i')][switch]$Install)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'build.ps1 [-SkipTests] [-Install]   runs the tests, builds Release; -Install replaces /Applications/KeptAwake.app'; return }
. (Join-Path $PSScriptRoot 'scriptHelper.ps1')
Write-Host "=== building $projectName $tag... ==="
Set-Location -LiteralPath $repoRoot
if (-not $SkipTests) { runXcodebuild @('test', 'CODE_SIGN_IDENTITY=-') 'xcodebuild test' }
$app = buildApp 'Release'
runNativeCommand codesign @('--verify', '--strict', $app) 'codesign verify'
Write-Host "Built $app"
if ($Install) {
    $wasRunning = [bool](Get-Process -Name $projectName, $upstreamName -ErrorAction SilentlyContinue)
    quitApp
    deleteDir $installedApp
    runNativeCommand ditto @($app, $installedApp) 'ditto install'
    Write-Host "Installed $installedApp"
    if ($wasRunning) { runNativeCommand open @('-a', $installedApp) 'open' }
}
closeOut 0
