#requires -Version 7.0
param([Alias('h')][switch]$Help, [Parameter(ValueFromRemainingArguments = $true)][string[]]$AppLaunchArgs)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host '.run.ps1 [-- app args...]   builds Debug and runs it in place of the installed app'; return }
. (Join-Path $PSScriptRoot 'scriptHelper.ps1')
Set-Location -LiteralPath $repoRoot
# The Debug build shares the installed app's bundle identifier, so only one can run: quit the
# installed copy first and reopen it afterwards if it was running.
$installedWasRunning = [bool](Get-Process -Name $projectName, $upstreamName -ErrorAction SilentlyContinue)
try {
    while ($true) {
        quitApp
        $app = buildApp 'Debug'
        $startArgs = @{ FilePath = (Join-Path $app 'Contents' 'MacOS' $projectName); WorkingDirectory = $repoRoot; NoNewWindow = $true; PassThru = $true }
        if ($AppLaunchArgs) { $startArgs.ArgumentList = $AppLaunchArgs }
        $proc = Start-Process @startArgs
        Write-Host "=== running $projectName... === `nq = quit `nr , up arrow = rebuild and restart"
        $action = $null
        while (-not $proc.HasExited) {
            Start-Sleep -Milliseconds 50
            try { if (-not [Console]::KeyAvailable) { continue } } catch { continue }
            $key = [Console]::ReadKey($true)
            if ($key.Key -eq [ConsoleKey]::R -or $key.Key -eq [ConsoleKey]::UpArrow) { $action = 'restart'; break }
            if ($key.Key -eq [ConsoleKey]::Q) { $action = 'quit'; break }
        }
        if ($action) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue; $proc.WaitForExit() }
        if ($action -ne 'restart') {
            if (-not $action -and $proc.ExitCode -ne 0) { throw "$projectName exited with code $($proc.ExitCode)." }
            break
        }
    }
}
catch {
    closeOut -KeepOpen
    throw
}
finally {
    if ($installedWasRunning -and (Test-Path -LiteralPath $installedApp)) { & open -a $installedApp }
}
closeOut 0
