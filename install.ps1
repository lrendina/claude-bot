# Sets up browser and desktop control for Claude Code and Codex on Windows.
# Safe to re-run: anything already in place is skipped.
# Usage: powershell -ExecutionPolicy Bypass -File .\install.ps1 [-DryRun]
param([switch]$DryRun)
. (Join-Path $PSScriptRoot 'scripts\lib.ps1')

function Invoke-Step([string]$Name, [string[]]$Arguments) {
    if ($DryRun) { Write-Host "  would run: $Name $($Arguments -join ' ')"; return $true }
    Invoke-Tool $Name $Arguments
}

# Downloads the maker's official installer in full, then runs it in its own PowerShell.
function Install-FromVendor([string]$Tool, [string]$Url, [string[]]$Arguments) {
    if ($DryRun) { Write-Host "  would run the official installer: $Url $($Arguments -join ' ')"; return }
    $f = Join-Path ([IO.Path]::GetTempPath()) "claude-bot-$([Guid]::NewGuid().ToString('N')).ps1"
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -UseBasicParsing $Url -OutFile $f
        $null = Start-Tool (Get-Process -Id $PID).Path (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $f) + $Arguments)
    }
    finally { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    if (-not (Find-Tool $Tool)) { throw "the installer from $Url did not install $Tool" }
}

try {
    Write-Host '1/5 Checking this PC'
    if ($env:OS -ne 'Windows_NT') { throw 'this installer is for Windows. On a Mac, run ./install.sh' }
    $agents = Get-Agents
    if (-not $agents) { throw 'install Claude Code first (https://claude.com/claude-code), then re-run' }
    foreach ($a in $agents) { Ok "found $(Get-AgentName $a)" }

    Write-Host '2/5 Windows app control (cua-driver)'
    if (Find-Tool 'cua-driver') { Ok 'already installed' }
    else {
        Write-Host '  Windows may ask for permission so cua-driver can start when you sign in. Choose Yes.'
        Install-FromVendor 'cua-driver' 'https://cua.ai/driver/install.ps1' @('-NoConnect', '-NoTest')
    }
    if (Test-HelperRunning) { Ok 'background helper is running' }
    elseif ($DryRun) { Write-Host '  would start the cua-driver background helper' }
    else {
        # Asks Windows for permission if it was declined or removed before.
        if (-not (Invoke-Tool 'cua-driver' @('autostart', 'kick') -Quiet)) {
            $null = Invoke-Tool 'cua-driver' @('autostart', 'enable')
            $null = Invoke-Tool 'cua-driver' @('autostart', 'kick') -Quiet
        }
        for ($i = 0; $i -lt 15 -and -not ($up = Test-HelperRunning); $i++) { Start-Sleep 1 }
        if ($up) { Ok 'background helper is running' }
        else { Todo 'background helper is off. Re-run this installer and choose Yes when Windows asks' }
    }
    # Not "cua-driver connect": as of 0.88.2 it can't start agents installed with npm.
    $driver = Find-Tool 'cua-driver'
    if (-not $driver) { $driver = 'cua-driver' }   # dry run before it is installed
    $added = $false
    foreach ($a in $agents) {
        if (Test-Registered $a 'cua-driver') { Ok "connected to $(Get-AgentName $a)"; continue }
        if (Invoke-Step $a (Get-AddArgs $a 'cua-driver' @($driver, 'mcp'))) { $added = $true }
        else { Todo "could not connect cua-driver to $(Get-AgentName $a)" }
    }
    if ($added -and -not (Invoke-Step 'cua-driver' @('skills', 'install'))) { Todo 'cua-driver guide not added. Run: cua-driver skills install' }

    Write-Host '3/5 Your signed-in browser (browse)'
    if (Find-Tool 'browse') { Ok 'already installed' }
    else { Install-FromVendor 'browse' 'https://opencode.ai/browse/install.ps1' @('--no-setup') }
    $missing = @()
    foreach ($a in $agents) {
        if (Test-Registered $a 'browse') { Ok "connected to $(Get-AgentName $a)" } else { $missing += $a }
    }
    if ($missing -or -not (Test-BrowserConnected)) {
        Write-Host '  The Chrome Web Store page may open. Add the extension and keep the browser open.'
        if (-not $missing) { $missing = $agents }
        $browseArgs = @('install') + @($missing | ForEach-Object { '--agent'; $_ })
        if (-not (Invoke-Step 'browse' $browseArgs)) { Todo 'browser not paired yet. Run: browse pair (see README, Pairing)' }
    }
    else { Ok 'browser is paired' }

    Write-Host '4/5 Clean test browser (Playwright)'
    if (Find-Tool 'npx') {
        foreach ($a in $agents) {
            if (Test-Registered $a 'playwright') { Ok "connected to $(Get-AgentName $a)"; continue }
            # npx is a .cmd file on Windows, so agents have to start it through cmd.
            if (-not (Invoke-Step $a (Get-AddArgs $a 'playwright' @('cmd', '/c', 'npx', '@playwright/mcp@latest', '--headless')))) { Todo "could not connect Playwright to $(Get-AgentName $a)" }
        }
    }
    else { Todo 'Node.js is missing. Install it from https://nodejs.org, open a new terminal, then re-run' }

    Write-Host '5/5 Rules that tell agents which tool to use'
    foreach ($a in $agents) {
        $f = Get-RulesFile $a
        if (Test-Rules $f) { Ok "up to date for $(Get-AgentName $a)" }
        elseif ($DryRun) { Write-Host "  would add the rules block to $f" }
        else { Add-Rules $f; Ok "added to $f" }
    }
}
catch { Write-Host "error: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }

Write-Host ''
$newWindow = 'Open a new PowerShell window before running browse or cua-driver yourself.'
if ($DryRun) { Write-Host 'Dry run finished. Nothing was changed.'; exit 0 }
& (Join-Path $PSScriptRoot 'doctor.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host $newWindow; exit 1 }
Write-Host 'Restart Claude Code and Codex, then try: use browse to open example.com and tell me the heading'
exit 0
