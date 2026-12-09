#requires -Version 7.0
$ErrorActionPreference = 'Stop'
# Rewrites the README Quick Reference block: one res/btn download button linking straight to this
# version's universal zip on the release page.
. (Join-Path $PSScriptRoot 'scriptHelper.ps1')
Set-Location -LiteralPath $repoRoot
if (-not (Test-Path -LiteralPath $readme)) { throw "README not found: $readme" }
$content = [IO.File]::ReadAllText($readme)
$start = '<!-- Quick Reference -->'
$end = '<!-- End Quick Reference -->'
$startIndex = $content.IndexOf($start, [StringComparison]::Ordinal)
$endIndex = $content.IndexOf($end, [StringComparison]::Ordinal)
if ($startIndex -lt 0 -or $endIndex -lt $startIndex) { throw 'README Quick Reference markers are missing.' }
$asset = "$appURL/releases/download/$tag/$(buildAssetName)"
$lines = @(
    $start
    '<table border="0">'
    '<tbody>'
    '<tr>'
    "<td align=`"center`" valign=`"top`"><a href=`"$asset`"><img src=`"$buttonURL/download.svg`" width=`"180`" height=`"auto`" alt=`"macOS universal app (Apple Silicon and Intel)`"/></a></td>"
    '</tr>'
    '</tbody>'
    '</table>'
    $end
)
$prefix = $content.Substring(0, $startIndex); $suffix = $content.Substring($endIndex + $end.Length)
writeFileNoBom -LiteralPath $readme -Content ($prefix + ($lines -join "`n") + $suffix)
Write-Host "README download points at $asset"
closeOut 0
