# Removes the kit's rules and disconnects its tools from Claude Code and Codex.
# Leaves the apps installed; the README says how to remove those.
. (Join-Path $PSScriptRoot 'scripts\lib.ps1')
foreach ($a in Get-Agents) {
    Remove-Rules (Get-RulesFile $a)
    foreach ($s in $Servers) {
        if (-not (Test-Registered $a $s)) { continue }
        $scope = if ($a -eq 'claude') { @('-s', 'user') } else { @() }
        if (-not (Invoke-Tool $a (@('mcp', 'remove', $s) + $scope))) { Todo "could not remove $s from $(Get-AgentName $a)" }
    }
    Ok "$(Get-AgentName $a) disconnected"
}
