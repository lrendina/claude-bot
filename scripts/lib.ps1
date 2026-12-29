# Shared helpers for Windows. Works with Windows PowerShell 5.1 and PowerShell 7.
# Keep every .ps1 file plain ASCII: 5.1 misreads anything else.
$ErrorActionPreference = 'Stop'
$Kit = Split-Path -Parent $PSScriptRoot
$RulesStart = '<!-- claude-bot:start (managed by the claude-bot kit; edits inside are replaced) -->'
$RulesEnd = '<!-- claude-bot:end -->'
$Servers = 'browse', 'cua-driver', 'playwright'

# Where the tools land, so they work before the terminal is reopened.
$env:Path = @(
    (Join-Path $env:USERPROFILE '.local\bin'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Cua\cua-driver\bin'),
    $env:Path) -join ';'

function Ok([string]$m) { Write-Host "  ok    $m" }
function Todo([string]$m) { Write-Host "  todo  $m" }

# Real programs only (.exe/.cmd). npm also adds .ps1 shims, which Windows may
# block and which swallow the "--" argument.
function Find-Tool([string]$Name) {
    $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.exe', '.cmd', '.bat' } | Select-Object -First 1
    if ($c) { $c.Source }
}

# Runs a program and returns its exit code. Never pipe these tools instead: they
# leave helpers running (a relay, the browser), which keep a pipe open forever.
function Start-Tool([string]$Exe, [string[]]$Arguments, [string]$OutFile) {
    $quoted = $Arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $opts = @{ FilePath = $Exe; ArgumentList = $quoted; NoNewWindow = $true; PassThru = $true }
    if ($OutFile) { $opts.RedirectStandardOutput = $OutFile; $opts.RedirectStandardError = "$OutFile.err" }
    $p = Start-Process @opts
    $null = $p.Handle   # without this, 5.1 loses the exit code
    $p.WaitForExit()    # Start-Process -Wait would also wait for the helpers
    $p.ExitCode
}

# Runs a program and returns what it printed.
function Read-Tool([string]$Exe, [string[]]$Arguments) {
    $f = Join-Path ([IO.Path]::GetTempPath()) "claude-bot-$([Guid]::NewGuid().ToString('N')).txt"
    try {
        $code = Start-Tool $Exe $Arguments $f
        @{ Code = $code; Text = [string](Get-Content -LiteralPath $f -Raw -ErrorAction SilentlyContinue) }
    }
    finally { Remove-Item -LiteralPath $f, "$f.err" -Force -ErrorAction SilentlyContinue }
}

# Runs a tool by name and returns whether it succeeded. -Quiet hides its output.
function Invoke-Tool([string]$Name, [string[]]$Arguments, [switch]$Quiet) {
    $exe = Find-Tool $Name
    if (-not $exe) { return $false }
    if ($Quiet) { return ((Read-Tool $exe $Arguments).Code -eq 0) }
    (Start-Tool $exe $Arguments) -eq 0
}

function Get-Agents { @('claude', 'codex' | Where-Object { Find-Tool $_ }) }
function Get-AgentName([string]$Agent) { @{ claude = 'Claude Code'; codex = 'Codex' }[$Agent] }

# The arguments that add an MCP server to an agent for this user.
function Get-AddArgs([string]$Agent, [string]$Server, [string[]]$Command) {
    $scope = if ($Agent -eq 'claude') { @('--scope', 'user') } else { @() }
    @('mcp', 'add') + $scope + @($Server, '--') + $Command
}

function Get-RulesFile([string]$Agent) {
    if ($Agent -eq 'claude') { return (Join-Path $env:USERPROFILE '.claude\CLAUDE.md') }
    $dir = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
    Join-Path $dir 'AGENTS.md'
}

# Runs from the user folder so a project's own MCP servers don't count.
function Test-Registered([string]$Agent, [string]$Server) {
    Push-Location $env:USERPROFILE
    try { Invoke-Tool $Agent @('mcp', 'get', $Server) -Quiet } finally { Pop-Location }
}

function Test-BrowserConnected {
    $exe = Find-Tool 'browse'
    if (-not $exe) { return $false }
    try { return [bool](((Read-Tool $exe @('status', '--json')).Text | ConvertFrom-Json).extension.browserConnected) }
    catch { return $false }
}

# On Windows, cua-driver only works while its background helper is running.
function Test-HelperRunning { Invoke-Tool 'cua-driver' @('status') -Quiet }

# --- Rules block. Everything outside the two marker lines is left as it was. ---

function Read-RulesFile([string]$Path) {
    $r = @{ Text = ''; Bom = $false }
    if (-not (Test-Path -LiteralPath $Path)) { return $r }
    $bytes = [IO.File]::ReadAllBytes($Path)
    $r.Bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $skip = if ($r.Bom) { 3 } else { 0 }
    try { $r.Text = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes, $skip, $bytes.Length - $skip) }
    catch { throw "$Path is not saved as UTF-8. Re-save it as UTF-8 in Notepad, then re-run." }
    return $r
}

function Get-RulesBlock([string]$NewLine) {
    $body = (Read-RulesFile (Join-Path $Kit 'rules\browser-tools.md')).Text -replace "`r`n", "`n"
    ("$RulesStart`n" + $body.TrimEnd("`n") + "`n$RulesEnd") -replace "`n", $NewLine
}

# Position of the existing block, or $null. Throws if the markers are damaged.
function Find-RulesBlock([string]$Text, [string]$Path) {
    $s = [regex]::Matches($Text, '(?m)^' + [regex]::Escape($RulesStart) + '(?=\r?$)')
    $e = [regex]::Matches($Text, '(?m)^' + [regex]::Escape($RulesEnd) + '(?=\r?$)')
    if ($s.Count -eq 0 -and $e.Count -eq 0) { return $null }
    if ($s.Count -ne 1 -or $e.Count -ne 1 -or $e[0].Index -lt $s[0].Index) {
        throw "$Path has damaged claude-bot markers. Delete that block by hand, then re-run."
    }
    @{ Start = $s[0].Index; Length = $e[0].Index + $e[0].Length - $s[0].Index }
}

function Test-Rules([string]$Path) {
    $t = (Read-RulesFile $Path).Text
    $b = Find-RulesBlock $t $Path
    if (-not $b) { return $false }
    ($t.Substring($b.Start, $b.Length) -replace "`r`n", "`n") -ceq (Get-RulesBlock "`n")
}

function Save-RulesFile([string]$Path, [string]$Text, [bool]$Bom) {
    if (Test-Path -LiteralPath $Path) { Copy-Item -LiteralPath $Path "$Path.claude-bot-backup" -Force }
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($Bom)))
}

function Add-Rules([string]$Path) {
    if (Test-Rules $Path) { return }
    $f = Read-RulesFile $Path
    $t = $f.Text
    $nl = if ($t -and $t -notmatch "`r`n") { "`n" } else { "`r`n" }
    $block = Get-RulesBlock $nl
    $b = Find-RulesBlock $t $Path
    if ($b) { $new = $t.Substring(0, $b.Start) + $block + $t.Substring($b.Start + $b.Length) }
    elseif ($t) {
        $gap = if ($t.EndsWith("`n")) { $nl } else { $nl + $nl }
        $new = $t + $gap + $block + $nl
    }
    else { $new = $block + $nl }
    Save-RulesFile $Path $new $f.Bom
}

function Remove-Rules([string]$Path) {
    $f = Read-RulesFile $Path
    $b = Find-RulesBlock $f.Text $Path
    if (-not $b) { return }
    $after = $f.Text.Substring($b.Start + $b.Length) -replace '^\r?\n', ''
    Save-RulesFile $Path ($f.Text.Substring(0, $b.Start) + $after) $f.Bom
}
