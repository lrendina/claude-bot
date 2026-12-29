# Real install, re-run and removal on a throwaway Windows machine (used by GitHub).
# Don't run it on your own PC: it changes your real setup.
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'only for throwaway test machines' }
$kit = Split-Path -Parent $PSScriptRoot
$shell = (Get-Process -Id $PID).Path
$rules = Join-Path $env:USERPROFILE '.claude\CLAUDE.md'

# Output goes to a file, not a pipe, because the tools leave helpers running.
function Run([string]$Script, [int]$Minutes) {
    Write-Host "=== $Script"
    $o = Join-Path $env:RUNNER_TEMP 'out.txt'
    $p = Start-Process $shell "-NoProfile -ExecutionPolicy Bypass -File $kit\$Script" -NoNewWindow -PassThru -RedirectStandardOutput $o -RedirectStandardError "$o.err"
    $null = $p.Handle
    $done = $p.WaitForExit($Minutes * 60000)
    $script:out = @(Get-Content $o)
    $script:out | Out-Host
    Get-Content "$o.err" | Out-Host
    if (-not $done) { throw "$Script did not finish in $Minutes minutes" }
    $script:code = $p.ExitCode
}
# Pairing a browser needs a person, so it is the only check allowed to fail.
function Assert-OnlyPairing {
    $bad = $script:out | Where-Object { $_ -match 'FIX |^error|  todo' -and $_ -notmatch 'browser (paired|not paired)' }
    if ($bad) { throw "unexpected problems: $bad" }
    if (-not ($script:out -match 'ok    Codex has the rules')) { throw 'the checkup did not finish' }
}

Run 'install.ps1 -DryRun' 2
if ($code -ne 0 -or (Test-Path $rules)) { throw 'dry run changed something or failed' }
Run 'install.ps1' 8
Assert-OnlyPairing
$before = (Get-FileHash $rules).Hash
Run 'install.ps1' 4
Assert-OnlyPairing
if (@($out -match 'already installed').Count -ne 2) { throw 'second run reinstalled something' }
if ((Get-FileHash $rules).Hash -ne $before) { throw 'second run changed the rules' }
Get-Content (Join-Path $env:USERPROFILE '.codex\config.toml')
Run 'doctor.ps1 -Full' 3   # informational: the self-test needs a real desktop
# What happens if someone declines the Windows prompt?
foreach ($step in 'autostart status', 'autostart disable', 'stop', 'status', 'autostart status', 'test', 'call get_screen_size', 'status') {
    $o = Join-Path $env:RUNNER_TEMP 'cua.txt'
    $exe = Join-Path $env:LOCALAPPDATA 'Programs\Cua\cua-driver\bin\cua-driver.exe'
    $p = Start-Process $exe $step -NoNewWindow -PassThru -RedirectStandardOutput $o -RedirectStandardError "$o.err"
    $null = $p.Handle; $null = $p.WaitForExit(60000)
    Write-Host "PROBE [$step] exit $($p.ExitCode): $((Get-Content $o, "$o.err") -join ' | ')"
}
Run 'uninstall.ps1' 2
if ($code -ne 0 -or (Select-String -Quiet 'claude-bot' $rules)) { throw 'removal left the rules behind' }
Run 'doctor.ps1' 2
if (@($out -match 'FIX   (Claude Code|Codex) has').Count -ne 8) { throw 'removal left something connected' }
Write-Host 'Clean install test passed.'
exit 0
