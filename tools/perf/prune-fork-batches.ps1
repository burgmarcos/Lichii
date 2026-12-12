# Deletes fork branches whose tip exists in upstream, in batches, via one push per batch.
param(
    [string]$Repo = 'burgmarcos/Lichii',
    [string]$Upstream = 'zortos293/Lichii',
    [int]$Batch = 100
)
$ErrorActionPreference = 'Continue'
Push-Location 'Z:\Lichii'
try {
    $up = @{}
    git ls-remote --heads "https://github.com/$Upstream.git" 2>$null | ForEach-Object {
        $p = $_ -split "`t"
        if ($p.Count -eq 2) { $up[$p[0]] = $p[1] }
    }
    $default = (gh api "repos/$Repo" --jq '.default_branch' 2>$null)
    $origin = git ls-remote --heads "https://github.com/$Repo.git" 2>$null
    $del = @()
    foreach ($r in $origin) {
        $p = $r -split "`t"
        if ($p.Count -ne 2) { continue }
        $name = $p[1] -replace '^refs/heads/', ''
        if ($name -eq $default) { continue }
        if ($up.ContainsKey($p[0])) { $del += $name }
    }
    "to delete: $($del.Count)  (default kept: $default)"
    for ($i = 0; $i -lt $del.Count; $i += $Batch) {
        $chunk = $del[$i..([Math]::Min($i + $Batch, $del.Count) - 1)]
        $gitArgs = @('push', 'origin', '--delete') + $chunk
        & git @gitArgs 2>$null | Out-Null
        "batch $([Math]::Floor($i / $Batch) + 1): $($chunk.Count) refs (exit $LASTEXITCODE)"
    }
    $left = (git ls-remote --heads "https://github.com/$Repo.git" 2>$null | Measure-Object).Count
    "remaining branches: $left"
} finally {
    Pop-Location
}
