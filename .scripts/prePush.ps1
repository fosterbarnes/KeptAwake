#requires -Version 7.0
param([Alias('h')][switch]$Help)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'prePush.ps1   tests, builds Release, and zips the app into publish/'; return }
. (Join-Path $PSScriptRoot 'scriptHelper.ps1')
Set-Location -LiteralPath $repoRoot
buildAll
Write-Host 'Pre-push build and packaging passed. No commit or push was performed.'
closeOut 0
