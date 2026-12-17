# Nightly refresh of QSRC from APLLIB/QSRC on WINCH400, published to GitHub through a pull request.
#
# main on GitHub only takes changes through a pull request (ruleset "Protect main: changes via
# pull request only"), so a direct push of the refresh is rejected.  This script:
#   1. brings the sync clone's main up to date with GitHub,
#   2. makes a branch sync/ibmi-<date>-<time> and runs tools/sync_from_ibmi.py --commit on it,
#   3. when that committed something: pushes the branch, opens a pull request and merges it
#      (the ruleset needs no approval), then brings main up to date again and drops the branch.
# Every git, gh and python message goes to the log, so a failure says why.
#
# Run by the Windows scheduled task "APLLIB sync to GitHub" (daily 4:30 PM, as Tim):
#   powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\APLLIB-sync\tools\nightly_sync.ps1"
# By hand:  ...\nightly_sync.ps1 -DryRun   lists what changed and writes nothing.
# Clone:    C:\APLLIB-sync (main).  Python with pyodbc: %LOCALAPPDATA%\APLLIB-sync\.venv.
# Log:      %LOCALAPPDATA%\APLLIB-sync\sync.log
param([switch]$DryRun)
$ErrorActionPreference = 'Continue'
$work  = Join-Path $env:LOCALAPPDATA 'APLLIB-sync'
$clone = 'C:\APLLIB-sync'
$repo  = 'ttognazzini/APLLIB'
$gh    = 'C:\Program Files\GitHub CLI\gh.exe'
$log   = Join-Path $work 'sync.log'

function Write-Log([string]$text) { Add-Content -Path $log -Value $text }

function Invoke-Logged {
  # Runs a program, writes everything it says to the log, returns its exit code.
  param([string]$exe, [string[]]$arguments)
  $out = & $exe @arguments 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  foreach ($line in $out) { Write-Log "  $line" }
  if ($code -ne 0) { Write-Log "  FAILED (exit $code): $exe $($arguments -join ' ')" }
  return $code
}

function Invoke-Git([string[]]$arguments) { return Invoke-Logged 'git' (@('-C', $clone) + $arguments) }

Write-Log "===== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')$(if ($DryRun) { ' (dry run)' })"
$python = Join-Path $work '.venv\Scripts\python.exe'
$sync   = Join-Path $clone 'tools\sync_from_ibmi.py'

if (Invoke-Git @('checkout', '--quiet', 'main')) { Write-Log 'exit code 1'; exit 1 }
if (Invoke-Git @('pull', '--ff-only', '--quiet')) { Write-Log 'exit code 1'; exit 1 }

if ($DryRun) {
  $rc = Invoke-Logged $python @($sync, '--dry-run')
  Write-Log "exit code $rc"; exit $rc
}

$stamp  = Get-Date -Format 'yyyyMMdd-HHmm'
$branch = "sync/ibmi-$stamp"
if (Invoke-Git @('checkout', '--quiet', '-B', $branch)) { Write-Log 'exit code 1'; exit 1 }
$rc = Invoke-Logged $python @($sync, '--commit')
$ahead = [int](& git -C $clone rev-list --count "main..$branch")

if ($rc -ne 0 -or $ahead -eq 0) {
  if ($ahead -eq 0) { Write-Log '  nothing to publish' }
  [void](Invoke-Git @('checkout', '--quiet', 'main'))
  [void](Invoke-Git @('branch', '-D', $branch))
  Write-Log "exit code $rc"; exit $rc
}

$day   = Get-Date -Format 'yyyy-MM-dd'
$title = "Refresh QSRC from APLLIB on WINCH400 ($day)"
$body  = "Nightly refresh by tools/nightly_sync.ps1: $ahead commit(s) on $branch. The IBM i holds the master copy of the source; this only mirrors it."
$failed = 0
if (Invoke-Git @('push', '--quiet', '--set-upstream', 'origin', $branch)) { $failed = 1 }
if (-not $failed -and (Invoke-Logged $gh @('pr', 'create', '--repo', $repo, '--base', 'main', '--head', $branch, '--title', $title, '--body', $body))) { $failed = 1 }
if (-not $failed -and (Invoke-Logged $gh @('pr', 'merge', $branch, '--repo', $repo, '--merge', '--delete-branch'))) { $failed = 1 }

[void](Invoke-Git @('checkout', '--quiet', 'main'))
if (-not $failed) {
  [void](Invoke-Git @('pull', '--ff-only', '--quiet'))
  [void](Invoke-Git @('branch', '-D', $branch))
  Write-Log "  published $ahead commit(s) through a pull request"
} else {
  Write-Log "  NOT published: branch $branch is kept for a look"
}
Write-Log "exit code $failed"
exit $failed
