param([Parameter(Mandatory=$true, Position=0)][string] $InputPath)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Invoke-Analysis($Payload) {
    if (!$Payload.Contains('files') -or $Payload.files -isnot [System.Collections.IList]) {
        throw 'Provide an array of filenames'
    }
    $groups = @{}
    $skipped = [System.Collections.Generic.List[string]]::new()
    foreach ($file in $Payload.files) {
        if ($file -isnot [string] -or [string]::IsNullOrWhiteSpace($file)) { throw 'Filenames must be nonempty strings' }
        $leaf = ($file -split '[\\/]')[-1]
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($leaf)
        if ($stem -notmatch '^(.*?)([0-9]+)$') { $skipped.Add($file); continue }
        $prefix = $Matches[1]
        $index = [long]::Parse($Matches[2], [cultureinfo]::InvariantCulture)
        if (!$groups.ContainsKey($prefix)) { $groups[$prefix] = @{} }
        $groups[$prefix][$index] = 1 + $groups[$prefix][$index]
    }
    $missingTotal = $duplicatesTotal = 0L
    $sequences = [System.Collections.Generic.List[object]]::new()
    foreach ($prefix in ($groups.Keys | Sort-Object)) {
        $indexes = @($groups[$prefix].Keys | Sort-Object)
        $gaps = [System.Collections.Generic.List[object]]::new()
        $duplicates = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt $indexes.Count; $i++) {
            $index = $indexes[$i]
            $count = $groups[$prefix][$index]
            if ($count -gt 1) { $duplicatesTotal += $count - 1; $duplicates.Add(@{frame=$index; files=$count}) }
            if ($i -gt 0 -and $index - $indexes[$i-1] -gt 1) {
                $gaps.Add(@{start=$indexes[$i-1]+1; end=$index-1})
                $missingTotal += $index - $indexes[$i-1] - 1
            }
        }
        $sequences.Add(@{prefix=$prefix; first=$indexes[0]; last=$indexes[-1]; gaps=$gaps; duplicates=$duplicates})
    }
    @{sequenceCount=$groups.Count; missingCount=$missingTotal; duplicateCount=$duplicatesTotal; sequences=$sequences; skipped=$skipped}
}

try {
    $payload = Get-Content -LiteralPath $InputPath -Raw | ConvertFrom-Json -AsHashtable
    if ($payload -isnot [System.Collections.IDictionary]) { throw 'Input must be a JSON object' }
    Invoke-Analysis $payload | ConvertTo-Json -Depth 30 -Compress
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 2
}
