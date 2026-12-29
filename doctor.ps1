# Checks that the kit works. Changes nothing. Exit 1 if something needs fixing.
# -Full also runs cua-driver's own test.
param([switch]$Full)
. (Join-Path $PSScriptRoot 'scripts\lib.ps1')
$script:bad = 0
$install = 'powershell -ExecutionPolicy Bypass -File .\install.ps1'

function Check([string]$Label, [string]$Fix, [scriptblock]$Test) {
    $good = $false
    try { $good = [bool](& $Test) } catch { $good = $false }
    if ($good) { Ok $Label } else { Write-Host "  FIX   $Label -> $Fix"; $script:bad++ }
}

Write-Host 'Checking your setup'
$agents = Get-Agents
Check 'an agent is installed' 'install Claude Code' { $agents }
Check 'cua-driver installed' $install { Find-Tool 'cua-driver' }
Check 'cua-driver helper running' "$install (choose Yes when Windows asks)" { Test-HelperRunning }
Check 'browse installed' $install { Find-Tool 'browse' }
Check 'browser paired and open' 'open your browser, or run: browse pair' { Test-BrowserConnected }
Check 'Node.js installed' 'install from https://nodejs.org' { Find-Tool 'npx' }
foreach ($a in $agents) {
    foreach ($s in $Servers) { Check "$(Get-AgentName $a) has $s" $install { Test-Registered $a $s } }
    Check "$(Get-AgentName $a) has the rules" $install { Test-Rules (Get-RulesFile $a) }
}
if ($Full) { Check 'cua-driver self-test' 'cua-driver test' { Invoke-Tool 'cua-driver' @('test') -Quiet } }

if ($script:bad) { Write-Host "$($script:bad) to fix."; exit 1 }
Write-Host 'All good.'
exit 0
