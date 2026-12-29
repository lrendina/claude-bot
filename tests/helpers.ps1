# Tests the Windows helpers and rules block in a temporary folder.
. (Join-Path $PSScriptRoot '..\scripts\lib.ps1')
$dir = Join-Path ([IO.Path]::GetTempPath()) "claude-bot-test-$([Guid]::NewGuid().ToString('N'))"
$f = Join-Path $dir 'sub\CLAUDE.md'
$utf8 = New-Object Text.UTF8Encoding($false)
$eacute = [string][char]0xE9
function Assert([string]$Name, [bool]$Good) { if ($Good) { "ok - $Name" } else { throw "FAILED - $Name" } }
function Text { [IO.File]::ReadAllText($f, $utf8) }
try {
    Add-Rules $f
    Assert 'creates a missing file' (Test-Rules $f)
    foreach ($nl in "`n", "`r`n") {
        $orig = "Keep caf$eacute first$nl${nl}no newline at end"
        [IO.File]::WriteAllText($f, $orig, $utf8)
        Add-Rules $f; $once = Text
        Assert 'keeps existing text' ($once.StartsWith($orig + $nl + $nl))
        Assert 'keeps the line-ending style' (($once -replace $nl, '') -notmatch "[`r`n]")
        Add-Rules $f
        Assert 'second run changes nothing' ((Text) -ceq $once)
        [IO.File]::WriteAllText($f, $once.Replace('Pick the tool by the job:', 'stale line') + "last$nl", $utf8)
        Assert 'notices old rules' (-not (Test-Rules $f))
        Add-Rules $f
        Assert 'replaces old rules in place' ((Text) -ceq ($once + "last$nl"))
        Remove-Rules $f
        Assert 'remove leaves the rest' ((Text) -ceq ($orig + $nl + $nl + "last$nl"))
    }
    [IO.File]::WriteAllText($f, "$RulesEnd`n", $utf8)
    $threw = $false; try { Add-Rules $f } catch { $threw = $true }
    Assert 'refuses damaged markers' $threw
    [IO.File]::WriteAllBytes($f, [byte[]](0x63, 0xE9, 0x0A))
    $threw = $false; try { Add-Rules $f } catch { $threw = $true }
    Assert 'refuses a file it would garble' ($threw -and [IO.File]::ReadAllBytes($f).Length -eq 3)

    # Agents installed with npm are .cmd files, often under a user name with a space.
    $cmd = Join-Path $dir 'Jane Doe\fake.cmd'
    New-Item -ItemType Directory -Force (Split-Path $cmd) | Out-Null
    Set-Content -Encoding Ascii $cmd "@echo [%~1][%~2][%~3]`r`n@exit /b 3"
    $r = Read-Tool $cmd @('mcp', 'C:\Jane Doe\x.exe', '--')
    Assert 'paths with spaces arrive whole' ($r.Text.Trim() -ceq '[mcp][C:\Jane Doe\x.exe][--]')
    Assert 'exit codes are kept' ($r.Code -eq 3)
}
finally { Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue }
'All helper tests passed.'
