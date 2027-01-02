# Shared KEY=value / positional argument parsing for the just recipes (dot-source it).
#   $p = Read-Args -Usage <text> -Positional @('TOPIC!','N') -Named @('RETRY') -Defaults @{...} -Rest $args
# Keys are UPPERCASE; a trailing ! marks one required. Returns a hashtable key -> value.
# Positionals fill the positional keys not given as KEY=, in order. An unknown KEY=,
# a surplus positional or a missing required key prints Usage and exits 2.
function Read-Args {
    param(
        [string]$Usage,
        [string[]]$Positional = @(),
        [string[]]$Named = @(),
        [hashtable]$Defaults = @{},
        [string[]]$Rest = @()
    )
    function Stop-Usage { [Console]::Error.WriteLine($Usage); exit 2 }
    $posKeys = @(); $allKeys = @(); $required = @(); $out = @{}
    foreach ($k in @($Positional) + @($Named)) {
        if (-not $k) { continue }
        $name = $k.TrimEnd('!')
        $allKeys += $name
        if ($Positional -ccontains $k) { $posKeys += $name }
        if ($k.EndsWith('!')) { $required += $name }
        $out[$name] = if ($Defaults.ContainsKey($name)) { [string]$Defaults[$name] } else { '' }
    }
    $given = @{}; $free = @()
    foreach ($a in $Rest) {
        $i = $a.IndexOf('=')
        if ($i -gt 0 -and $a.Substring(0, $i) -cmatch '^[A-Z][A-Z0-9_]*$') {
            $key = $a.Substring(0, $i)
            if ($allKeys -cnotcontains $key) { Stop-Usage }
            $out[$key] = $a.Substring($i + 1); $given[$key] = $true
        } else { $free += $a }
    }
    $slots = @($posKeys | Where-Object { -not $given.ContainsKey($_) })
    if ($free.Count -gt $slots.Count) { Stop-Usage }
    for ($i = 0; $i -lt $free.Count; $i++) { $out[$slots[$i]] = $free[$i] }
    foreach ($k in $required) { if (-not $out[$k]) { Stop-Usage } }
    return $out
}
