# patch_0.8.28b-lightbox-groups.1.ps1 - fix CS0103: Loc does not exist in LibraryViewModel
$version = '0.8.28b-lightbox-groups.1'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [int]$expected = 1)
    $content = [System.IO.File]::ReadAllText($path)
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    if ($cnt -ne $expected) { throw "Replace-Exact '${path}': expected $expected occurrence(s), found $cnt" }
    $content = $content.Replace($old, $new)
    [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
    Log ("  replaced in {0} ({1} occurrence(s))" -f (Split-Path -Leaf $path), $cnt)
}

Set-Location -LiteralPath $projectRoot

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Log "  backed up 1 file"

$vmContent = [System.IO.File]::ReadAllText($vmPath)
$nl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = [regex]::Matches($vmContent, [regex]::Escape('Loc("Card.AssetType.Reference", "Reference")')).Count
Log "  gate1: Loc(Reference) count = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($vmContent, [regex]::Escape('Loc("Card.AssetType.Photo", "Photo")')).Count
Log "  gate2: Loc(Photo) count = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$g3 = [regex]::Matches($vmContent, [regex]::Escape('App.Loc?.Get("Card.AssetType.Reference") ?? "Reference"')).Count
Log "  gate3: App.Loc(Reference) count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($vmContent, [regex]::Escape('App.Loc?.Get("Card.AssetType.Photo") ?? "Photo"')).Count
Log "  gate4: App.Loc(Photo) count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

# STEP 3: fix Reference
Log "STEP 3: replace Loc(Reference)"
Replace-Exact $vmPath 'Loc("Card.AssetType.Reference", "Reference")' 'App.Loc?.Get("Card.AssetType.Reference") ?? "Reference"' 1

# STEP 4: fix Photo
Log "STEP 4: replace Loc(Photo)"
Replace-Exact $vmPath 'Loc("Card.AssetType.Photo", "Photo")' 'App.Loc?.Get("Card.AssetType.Photo") ?? "Photo"' 1

# STEP 5: build gatekeeper
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 6: CHANGELOG
Log "STEP 6: prepend CHANGELOG"
if (Test-Path -LiteralPath $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    $clNl = "`r`n"
    if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $clNl = "`n" }
    $marker = '<!-- patch ' + $version + ' applied -->'
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG already contains marker, skip"
    } else {
        $entryLines = @(
            $marker,
            '## 0.8.28b-lightbox-groups.1 - 2026-12-12',
            '',
            '- Fix CS0103 in LibraryViewModel: Loc() helper does not exist in this class',
            '  - Replaced Loc("Card.AssetType.Reference", ...) with App.Loc?.Get(...) ?? ...',
            '  - Replaced Loc("Card.AssetType.Photo", ...) with App.Loc?.Get(...) ?? ...',
            ''
        )
        $entry = $entryLines -join $clNl
        $newCl = $entry + $clNl + $cl
        [System.IO.File]::WriteAllText($changelogPath, $newCl, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended CHANGELOG"
    }
} else {
    Log "  CHANGELOG.md not found, skip"
}

Log "=== patch $version DONE ==="