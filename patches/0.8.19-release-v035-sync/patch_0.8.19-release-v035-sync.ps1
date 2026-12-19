# patch_0.8.19-release-v035-sync.ps1 - Convergent sync to 0.3.5 (idempotent, state-tolerant)
Write-Host "=== MiniCodex patch 0.8.19-release-v035-sync STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.19-release-v035-sync'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$handoffPath   = Join-Path $projectRoot 'docs\HANDOFF.md'
$csprojPath    = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Get-TagValue {
    param([string]$Content, [string]$Tag)
    $m = [regex]::Match($Content, "<$Tag>([^<]+)</$Tag>")
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup 3 files"
Copy-Item -LiteralPath $csprojPath    -Destination (Join-Path $backupDir "MiniCodex.App.csproj.bak_$version") -Force
Copy-Item -LiteralPath $changelogPath -Destination (Join-Path $backupDir "CHANGELOG.md.bak_$version") -Force
Copy-Item -LiteralPath $handoffPath   -Destination (Join-Path $backupDir "HANDOFF.md.bak_$version") -Force
Log "  backed up 3 files"

# STEP 2: Read current state (diagnostic only, never aborts)
Log "STEP 2: read current state"
$csproj    = [System.IO.File]::ReadAllText($csprojPath)
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$handoff   = [System.IO.File]::ReadAllText($handoffPath)

$nl = "`r`n"
if ($changelog.Contains("`n") -and -not $changelog.Contains("`r`n")) { $nl = "`n" }
Log "  dominant line-ending in CHANGELOG: $(if ($nl -eq "`r`n") { 'CRLF' } else { 'LF' })"

$curVersion = Get-TagValue $csproj 'Version'
$curAsm     = Get-TagValue $csproj 'AssemblyVersion'
$curFile    = Get-TagValue $csproj 'FileVersion'
$curInfo    = Get-TagValue $csproj 'InformationalVersion'
Log "  csproj Version              = $curVersion"
Log "  csproj AssemblyVersion      = $curAsm"
Log "  csproj FileVersion          = $curFile"
Log "  csproj InformationalVersion = $curInfo"

$curHeader  = if ($handoff -match '(# HANDOFF - MiniCodex v[\d.]+)') { $matches[1] } else { '<not found>' }
$curProjVer = if ($handoff -match '(Project version: [\d.]+ \([^)]*\))') { $matches[1] } else { '<not found>' }
Log "  handoff header              = $curHeader"
Log "  handoff project version     = $curProjVer"

$hasKnown = $handoff.Contains('### Known issues (2026-12-09)')
Log "  handoff Known issues present = $hasKnown"

$hasV035Entry   = $changelog.Contains('## 0.8.19-release-v035-sync')
$hasV035Release = $changelog.Contains('## [0.3.5] - 2026-12-09')
Log "  changelog v035 entry present = $hasV035Entry"
Log "  changelog [0.3.5] present    = $hasV035Release"

$needCsproj    = ($curVersion -ne '0.3.5') -or ($curAsm -ne '0.3.5.0') -or ($curFile -ne '0.3.5.0') -or ($curInfo -ne '0.3.5')
$needHeader    = ($curHeader -ne '# HANDOFF - MiniCodex v0.3.5')
$needProjVer   = ($curProjVer -ne 'Project version: 0.3.5 (released on GitHub)')
$needChangelog = -not $hasV035Entry

Log "  needs: csproj=$needCsproj header=$needHeader projVer=$needProjVer changelog=$needChangelog"

if (-not ($needCsproj -or $needHeader -or $needProjVer -or $needChangelog)) {
    Log "  Already converged to 0.3.5. No-op."
    Log "=== patch $version DONE (no-op) ==="
    exit 0
}

# STEP 3: converge .csproj versions to 0.3.5
Log "STEP 3: converge .csproj versions to 0.3.5"
$csproj = [regex]::Replace($csproj, '<Version>[^<]+</Version>', '<Version>0.3.5</Version>', 1)
$csproj = [regex]::Replace($csproj, '<AssemblyVersion>[^<]+</AssemblyVersion>', '<AssemblyVersion>0.3.5.0</AssemblyVersion>', 1)
$csproj = [regex]::Replace($csproj, '<FileVersion>[^<]+</FileVersion>', '<FileVersion>0.3.5.0</FileVersion>', 1)
$csproj = [regex]::Replace($csproj, '<InformationalVersion>[^<]+</InformationalVersion>', '<InformationalVersion>0.3.5</InformationalVersion>', 1)
[System.IO.File]::WriteAllText($csprojPath, $csproj, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $csprojPath"

# STEP 4: converge HANDOFF header (idempotent)
Log "STEP 4: converge HANDOFF header"
if ($needHeader) {
    $handoff = [regex]::Replace($handoff, '# HANDOFF - MiniCodex v[\d.]+', '# HANDOFF - MiniCodex v0.3.5', 1)
    Log "  header -> v0.3.5"
}
if ($needProjVer) {
    $handoff = [regex]::Replace($handoff, 'Project version: [\d.]+ \([^)]*\)', 'Project version: 0.3.5 (released on GitHub)', 1)
    Log "  project version -> 0.3.5 (released on GitHub)"
}

# STEP 5: converge HANDOFF known-issues text
Log "STEP 5: converge HANDOFF known-issues text"
$oldRelease = 'Does not block v0.3.0 GitHub release'
$newRelease = 'Does not block v0.3.5 GitHub release'
if ($handoff.Contains($oldRelease)) {
    $handoff = $handoff.Replace($oldRelease, $newRelease)
    Log "  updated release reference to v0.3.5"
}
$oldSha = '"0.3.0+<git-sha>"'
$newSha = '"0.3.5+<git-sha>"'
if ($handoff.Contains($oldSha)) {
    $handoff = $handoff.Replace($oldSha, $newSha)
    Log "  updated sha reference to 0.3.5"
}

[System.IO.File]::WriteAllText($handoffPath, $handoff, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $handoffPath"

# STEP 6: converge CHANGELOG (prepend combined block if v035 entry absent)
Log "STEP 6: converge CHANGELOG"
if ($needChangelog) {
    $prependBlock = @'
## 0.8.19-release-v035-sync

- .csproj: Version=0.3.5, AssemblyVersion=0.3.5.0, FileVersion=0.3.5.0, InformationalVersion=0.3.5.
- CHANGELOG: prepended [0.3.5] release section (UI redesign, Lightbox, P3 closure).
- HANDOFF: header and Known issues synced to v0.3.5.
<!-- patch 0.8.19-release-v035-sync applied -->

## [0.3.5] - 2026-12-09

UI redesign and Lightbox. First release with new visual language.

### Added
- Theme.axaml design tokens (Light/Dark palettes, semantic brushes, radius/spacing/typography scales).
- ModelCardTile redesign: persistent bottom info-panel (title, size, polygons); no empty frames.
- UniformGridLayout: centered cards, equal spacing.
- Hover asset popup: lazy-loaded thumbnails on card hover.
- Fullscreen lightbox for asset viewing (Esc / background click / X to close).

### Changed
- Preview semaphore adaptive to CPU count: Math.Max(1, Math.Min(Environment.ProcessorCount - 1, 8)).
- Card height 260 -> 270 to accommodate info-panel; preview area effectively larger.

### Fixed
- GC.Collect in PreviewGenerator: closed as not-reproducible (3/3 samples < 0.2ms; gc2_delta=0 during 4.8s SlowFrame).
- Lightbox Esc handling: focus loss after popup close (fixed via delayed Focus + Window.Activate).
- X close button glyph clipping (U+2715 -> U+00D7, Padding=0, centered).

'@
    $prependNorm = $prependBlock.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd() + $nl + $nl
    $changelog = $prependNorm + $changelog
    [System.IO.File]::WriteAllText($changelogPath, $changelog, (New-Object System.Text.UTF8Encoding($false)))
    Log "  prepended v035 entry + [0.3.5] section"
} else {
    Log "  v035 entry already present, skipping"
}

# STEP 7: Post-verify (target state must be TRUE now)
Log "STEP 7: post-verify (target state)"
$csprojAfter = [System.IO.File]::ReadAllText($csprojPath)
$v1 = Get-TagValue $csprojAfter 'Version'
$v2 = Get-TagValue $csprojAfter 'AssemblyVersion'
$v3 = Get-TagValue $csprojAfter 'FileVersion'
$v4 = Get-TagValue $csprojAfter 'InformationalVersion'
Log "  post Version              = $v1"
Log "  post AssemblyVersion      = $v2"
Log "  post FileVersion          = $v3"
Log "  post InformationalVersion = $v4"
Assert ($v1 -eq '0.3.5') "post Version=$v1"
Assert ($v2 -eq '0.3.5.0') "post AssemblyVersion=$v2"
Assert ($v3 -eq '0.3.5.0') "post FileVersion=$v3"
Assert ($v4 -eq '0.3.5') "post InformationalVersion=$v4"

$handoffAfter = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffAfter.Contains('# HANDOFF - MiniCodex v0.3.5')) "post handoff header missing v0.3.5"
Assert ($handoffAfter.Contains('Project version: 0.3.5 (released on GitHub)')) "post handoff project version missing"
Log "  handoff verified"

$changelogAfter = [System.IO.File]::ReadAllText($changelogPath)
Assert ($changelogAfter.Contains('## 0.8.19-release-v035-sync')) "post changelog v035 entry missing"
Assert ($changelogAfter.Contains('## [0.3.5] - 2026-12-09')) "post changelog [0.3.5] missing"
Log "  changelog verified"

# STEP 8: Build gatekeeper
Log "STEP 8: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 9: Verify built binary version
Log "STEP 9: verify built binary version (0.3.5)"
$builtDll = Join-Path $projectRoot 'src\MiniCodex.App\bin\Debug\net8.0\MiniCodex.dll'
Assert (Test-Path -LiteralPath $builtDll) "built DLL not found: $builtDll"
$vi = (Get-Item -LiteralPath $builtDll).VersionInfo
Log "  FileVersion    = $($vi.FileVersion)"
Log "  ProductVersion = $($vi.ProductVersion)"
Assert ($vi.FileVersion -like '0.3.5*') "FileVersion not 0.3.5 (got: $($vi.FileVersion))"
Assert ($vi.ProductVersion -like '0.3.5*') "ProductVersion not 0.3.5 (got: $($vi.ProductVersion))"
Log "  binary version verified"

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected:"
Write-Host "  - Startup log: [App] === START version=0.3.5+<sha> ..."
Write-Host "  - About dialog: version shows 0.3.5"
Write-Host "  - All UI: theme, cards, lightbox work as before."