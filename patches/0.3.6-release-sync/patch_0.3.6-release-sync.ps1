# patch_0.3.6-release-sync.ps1 - Bump version to 0.3.6 and update docs
$version     = '0.3.6-release-sync'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$backupDir   = Join-Path $patchDir 'backup'
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $projectRoot

Write-Host "=== MiniCodex patch $version STARTING ==="

if (-not (Test-Path -LiteralPath $patchDir))  { New-Item -ItemType Directory -Path $patchDir  | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

function Write-LogLine {
    param([string]$Text)
    $stamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] $Text"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}
function Assert-True {
    param([string]$Label, [bool]$Condition)
    if (-not $Condition) { Write-LogLine ("ASSERT FAILED: " + $Label); throw $Label }
}
function Get-Nl {
    param([string]$Content)
    if ($Content.Contains("`r`n")) { return "`r`n" }
    return "`n"
}
function Replace-Block {
    param([string]$Content, [string]$OldLines, [string]$NewLines, [string]$Label)
    $nl  = Get-Nl $Content
    $old = $OldLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $new = $NewLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $cnt = [regex]::Matches($Content, [regex]::Escape($old)).Count
    Assert-True ("{0} anchor count = {1} (must be 1)" -f $Label, $cnt) ($cnt -eq 1)
    return $Content.Replace($old, $new)
}
function Read-TextFile { param([string]$Path) return [System.IO.File]::ReadAllText($Path) }
function Write-TextFile {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

# STEP 1: pre-flight
Write-LogLine 'STEP 1: pre-flight'
$csprojPath = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$chgPath    = Join-Path $projectRoot 'CHANGELOG.md'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'

Assert-True 'csproj exists'  (Test-Path -LiteralPath $csprojPath)
Assert-True 'CHANGELOG exists' (Test-Path -LiteralPath $chgPath)
Assert-True 'HANDOFF exists' (Test-Path -LiteralPath $handoffPath)

$csproj  = Read-TextFile $csprojPath
$chg     = Read-TextFile $chgPath
$handoff = Read-TextFile $handoffPath

Assert-True 'Version is 0.3.5' ($csproj.Contains('<Version>0.3.5</Version>'))
Assert-True 'HANDOFF is v0.3.5' ($handoff.Contains('# HANDOFF - MiniCodex v0.3.5'))
Assert-True 'CHANGELOG starts with 0.8.22' ($chg.Contains('## 0.8.22-docs-session-close-2'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $csprojPath -Destination (Join-Path $backupDir 'MiniCodex.App.csproj.bak') -Force
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Copy-Item -LiteralPath $handoffPath -Destination (Join-Path $backupDir 'HANDOFF.md.bak') -Force
Write-LogLine '  backed up 3 files'

# STEP 3: csproj -- bump versions
Write-LogLine 'STEP 3: csproj -- bump versions'
$csprojOld = @'
    <Version>0.3.5</Version>
    <AssemblyVersion>0.3.5.0</AssemblyVersion>
    <FileVersion>0.3.5.0</FileVersion>
    <InformationalVersion>0.3.5</InformationalVersion>
'@
$csprojNew = @'
    <Version>0.3.6</Version>
    <AssemblyVersion>0.3.6.0</AssemblyVersion>
    <FileVersion>0.3.6.0</FileVersion>
    <InformationalVersion>0.3.6</InformationalVersion>
'@
$csproj2 = Replace-Block -Content $csproj -OldLines $csprojOld -NewLines $csprojNew -Label 'csproj.versions'
Write-TextFile $csprojPath $csproj2
Write-LogLine '  csproj updated'

# STEP 4: HANDOFF -- update header
Write-LogLine 'STEP 4: HANDOFF -- update header'
$handoffOld = @'
# HANDOFF - MiniCodex v0.3.5

Date: 2026-12-09
Project version: 0.3.5 (released on GitHub)
'@
$handoffNew = @'
# HANDOFF - MiniCodex v0.3.6

Date: 2026-12-11
Project version: 0.3.6 (released on GitHub)
'@
$handoff2 = Replace-Block -Content $handoff -OldLines $handoffOld -NewLines $handoffNew -Label 'HANDOFF.header'
Write-TextFile $handoffPath $handoff2
Write-LogLine '  HANDOFF updated'

# STEP 5: CHANGELOG -- prepend release entry
Write-LogLine 'STEP 5: CHANGELOG -- prepend 0.3.6 entry'
$chgOld = @'
## 0.8.22-docs-session-close-2
'@
$chgNew = @'
## 0.3.6-release-sync

### Changed
- Release version 0.3.6 (Studio UX Update). Portable-only release (win-x64).
- Visual polish: diagonal gradients, cyclorama floor, Skia reflections, transparent PNG previews.
- Added `theme.json` with full color customization + `ShadowEnabled` toggle.
- Added `tools/theme-editor.html` (developer-only, not in release binaries).
- Fixed: localization of numbers/units, `FindDuplicates` raw key, Skia alpha channel loss.

<!-- patch 0.3.6-release-sync applied -->

## 0.8.22-docs-session-close-2
'@
$chg2 = Replace-Block -Content $chg -OldLines $chgOld -NewLines $chgNew -Label 'CHANGELOG.prepend'
Write-TextFile $chgPath $chg2
Write-LogLine '  CHANGELOG updated'

# STEP 6: build sanity check (Debug)
Write-LogLine 'STEP 6: build sanity (Debug)'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 7: summary
Write-LogLine 'STEP 7: summary'
Write-LogLine '  files changed: MiniCodex.App.csproj, HANDOFF.md, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="