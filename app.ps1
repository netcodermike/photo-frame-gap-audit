param([Parameter(Mandatory=$true, Position=0)][string] $InputPath)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Invoke-Analysis($Payload) {
    if (!$Payload.Contains('files') -or $Payload.files -isnot [System.Collections.IList]) {
        throw 'Provide an array of filenames'
    }
    $byFolder = $false
    if ($Payload.Contains('group_by_folder')) {
        if ($Payload.group_by_folder -isnot [bool]) { throw 'group_by_folder must be true or false' }
        $byFolder = $Payload.group_by_folder
    }
    $groups = @{}
    $skipped = [System.Collections.Generic.List[string]]::new()
    foreach ($file in $Payload.files) {
        if ($file -isnot [string] -or [string]::IsNullOrWhiteSpace($file)) { throw 'Filenames must be nonempty strings' }
        $portablePath = $file.Replace('\', '/')
        $separator = $portablePath.LastIndexOf('/')
        $leaf = $portablePath.Substring($separator + 1)
        $folder = if ($separator -ge 0) { $portablePath.Substring(0, $separator + 1) } else { '' }
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($leaf)
        if ($stem -notmatch '^(.*?)([0-9]+)$') { $skipped.Add($file); continue }
        $prefix = $Matches[1]
        $index = [long]::Parse($Matches[2], [cultureinfo]::InvariantCulture)
        $key = if ($byFolder) { $folder + $prefix } else { $prefix }
        if (!$groups.ContainsKey($key)) { $groups[$key] = @{ prefix = $prefix; folder = $folder; frames = @{} } }
        $frames = $groups[$key].frames
        $frames[$index] = 1 + $frames[$index]
    }
    $missingTotal = 0D
    $duplicatesTotal = 0L
    $sequences = [System.Collections.Generic.List[object]]::new()
    foreach ($key in ($groups.Keys | Sort-Object)) {
        $group = $groups[$key]
        $indexes = @($group.frames.Keys | Sort-Object)
        $gaps = [System.Collections.Generic.List[object]]::new()
        $duplicates = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt $indexes.Count; $i++) {
            $index = $indexes[$i]
            $count = $group.frames[$index]
            if ($count -gt 1) { $duplicatesTotal += $count - 1; $duplicates.Add(@{frame=$index; files=$count}) }
            if ($i -gt 0 -and $index - $indexes[$i-1] -gt 1) {
                $gaps.Add(@{start=$indexes[$i-1]+1; end=$index-1})
                $missingTotal += [decimal]$index - $indexes[$i-1] - 1
            }
        }
        $sequence = @{prefix=$group.prefix; first=$indexes[0]; last=$indexes[-1]; gaps=$gaps; duplicates=$duplicates}
        if ($byFolder) {
            $sequence.folder = if ($group.folder -eq '/') { '/' } else { $group.folder.TrimEnd('/') }
        }
        $sequences.Add($sequence)
    }
    if ($missingTotal -le [long]::MaxValue) { $missingTotal = [long]$missingTotal }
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
