# patch_0.8.0-docs.ps1 - Actualize docs: HANDOFF session summary + P1 UI perf + PATCH_FORMAT A22 + BACKLOG R22

$version = '0.8.0-docs'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Path $patchDir -Force | Out-Null }

function Log {
    param([string]$Message)
    $ts = Get-Date -Format 'HH:mm:ss'
    $line = '[' + $ts + '] ' + $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('Assert failed: ' + $Message) }
}

function Replace-Exact {
    param([string]$Path, [string]$Old, [string]$New)
    $text = [System.IO.File]::ReadAllText($Path)
    $count = [regex]::Matches($text, [regex]::Escape($Old)).Count
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + (Split-Path $Path -Leaf))
}

Write-Host '=== MiniCodex patch 0.8.0-docs STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
$pfPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$backlogPath = Join-Path $projectRoot 'docs\OPTIMIZATION_BACKLOG.md'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
foreach ($p in @($changelogPath, $handoffPath, $pfPath, $backlogPath, $appCsproj)) {
    Assert (Test-Path -LiteralPath $p) ('missing: ' + $p)
    Copy-Item -LiteralPath $p -Destination $backupDir
}
Log '  backup: 5 files'

# STEP 2: HANDOFF section 2.2 - update finalized numbers
Log 'STEP 2: HANDOFF 2.2 finalized'
Replace-Exact -Path $handoffPath `
    -Old 'Result: main 1091 -> ~295 lines. 7 partial files:' `
    -New 'Result: main 1091 -> 302 lines. 7 partial files:'

Replace-Exact -Path $handoffPath `
    -Old 'Build: 0 errors. Tests: 60/60 (after each patch). Manual smoke: passed.' `
    -New 'Build: 0 errors on App.csproj (verified after 0.7.0g.2; earlier builds targeted Tests.csproj and did NOT cover App - see 0.7.0g.1-g.2 recovery). Tests: 60/60. Manual smoke: passed (0.2.0 in About, Notes field, Back button text, all tabs, EN/RU).'

Replace-Exact -Path $handoffPath `
    -Old 'Patches (7): 0.7.0a (Tags + 2 fix: 0.7.0a.1, 0.7.0a.2), 0.7.0b (Assets), 0.7.0c (Scale), 0.7.0d (ThreeDViewer), 0.7.0e (Integration), 0.7.0f (Save), 0.7.0g (Localization + version + docs).' `
    -New 'Patches (10): 0.7.0a (Tags + 2 fix: 0.7.0a.1, 0.7.0a.2), 0.7.0b (Assets), 0.7.0c (Scale), 0.7.0d (ThreeDViewer), 0.7.0e (Integration), 0.7.0f (Save), 0.7.0g (Localization + version + docs) + 2 recovery (0.7.0g.1, 0.7.0g.2).'

Replace-Exact -Path $handoffPath `
    -Old 'Fix-rate on modularization: 2/8 (25%) - both in first patch (cwd, build target). Patches 0.7.0b-f ran clean (0 fix).' `
    -New @'
Fix-rate on modularization: 4/10 (40%) overall, but 0/6 on stable core patches (0.7.0b-f). Recovery patches:
- 0.7.0g.1: idempotent restore of _notes/Notes/BackButtonText (Remove-Block overreach in 0.7.0g); failed only on nameof audit (overly strict, lesson learned).
- 0.7.0g.2: completed restore, fixed build gatekeeper (App.csproj, not Tests.csproj), added R22.

Critical finding (R22): Tests.csproj does NOT reference App.csproj. 0.7.0c-g "build OK" verified only Core/Data/Render. UI compilation was unverified from 0.7.0c until 0.7.0g.2. Fixed by building App.csproj in every patch.
'@

Replace-Exact -Path $handoffPath `
    -Old '- DONE 2026-11-23: ModelCardPageViewModel.cs modularized (1091 -> ~295, 7 partial files). See section 2.2.' `
    -New '- DONE 2026-11-23: ModelCardPageViewModel.cs modularized (1091 -> 302, 7 partial files). See section 2.2.'

# STEP 3: HANDOFF section 5 - P1 UI Performance as PRIMARY (ASCII-only)
Log 'STEP 3: HANDOFF 5 P1 UI Performance'
Replace-Exact -Path $handoffPath `
    -Old '### P1 - project work (TBD)' `
    -New @'
### P1 - UI Performance Analysis (PRIMARY)

Goal: reduce library output latency, improve overall UI responsiveness.

Full brief: `docs/HANDOFF_UI_PERFORMANCE.md` (next session reads it first).
User input (RU, translated): "analyze library output delays, optimize overall visual part of the program and responsiveness".

Candidates (details in HANDOFF_UI_PERFORMANCE.md):
- Baseline measurement / profiling (before any change)
- Image decode / Bitmap cache / list virtualization
- UI thread blocking (Dispatcher.UIThread.InvokeAsync vs direct)
- Debounce/throttle (search, preview loading)
- LoadAsync/ReloadModels concurrency

### P1.5 - Project work (TBD)
'@

# STEP 4: PATCH_FORMAT section 10 - add A22 (Remove-Block without content grep)
Log 'STEP 4: PATCH_FORMAT A22'
$r22Anti = '| A22 | `Remove-Block` between two unique anchors without verifying what members live between them | Silent member removal (e.g. 0.7.0g STEP 3 removed `_notes`+`Notes` between `StatusPaintedLabel` and `FileRows`; STEP 4 removed `BackButtonText` between `SaveButtonText` and `SaveCommand`). C# compiler catches CS0103 only if symbol is referenced by name - if only `nameof(X)` exists, it still errors; but if symbol is truly unused it compiles silently (latent bug). | Before multi-anchor Remove-Block, run `grep -n "private|public|internal|protected" <file>` and verify the range covers exactly the target domain. Or use per-member Remove-Block. |
'
$pfText = [System.IO.File]::ReadAllText($pfPath)
$pfAnchor = '| A21 | `AppendAllText(path, x)` followed by `WriteAllText(path, oldContent)` on the same file'
$anchorCount = [regex]::Matches($pfText, [regex]::Escape($pfAnchor)).Count
if ($anchorCount -ne 1) { throw ('PATCH_FORMAT A21 anchor not unique: ' + $anchorCount) }
$anchorEnd = $pfText.IndexOf("`n", $pfText.IndexOf($pfAnchor)) + 1
$pfText = $pfText.Substring(0, $anchorEnd) + $r22Anti + $pfText.Substring($anchorEnd)
[System.IO.File]::WriteAllText($pfPath, $pfText, $utf8NoBom)
$pfVerify = [System.IO.File]::ReadAllText($pfPath)
Assert ($pfVerify -match '\| A22 \|.*Remove-Block') 'PATCH_FORMAT A22 not added'

# STEP 5: OPTIMIZATION_BACKLOG 2.2 - R22 + nameof note
Log 'STEP 5: BACKLOG 2.2 R22 + nameof note'
$backlogOld = '- R21: read ACTUAL line ranges before Remove-Block (0.7.0c-d mismatch precedent). Cannot be automated; manual rule.'
$backlogNew = @'
- R21: read ACTUAL line ranges before Remove-Block (0.7.0c-d mismatch precedent). Cannot be automated; manual rule.
- R22: build target MUST be App.csproj (full UI + transitive Core/Data/Render), NOT Tests.csproj (references only Core/Data/Render). Test-Patch extension: WARN if build target ends with `.Tests.csproj`.
- Note on nameof: `nameof(X)` requires X in scope (CS0103 if missing). Compiler catches; no separate audit needed. Earlier plan for a nameof-audit was based on incorrect assumption (nameof is "silent"); that audit was overly strict and caused 0.7.0g.1 false FAIL. Do not re-implement.
'@
Replace-Exact -Path $backlogPath -Old $backlogOld -New $backlogNew

# STEP 6: Build App.csproj (R22)
Log 'STEP 6: dotnet build App.csproj'
$buildOutput = & dotnet build $appCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build App.csproj failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 7: CHANGELOG
Log 'STEP 7: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Docs`r`n- HANDOFF.md section 2.2: finalized modularization numbers (1091 -> 302, 10 patches, 40% fix-patches), critical finding R22 (Tests.csproj != App.csproj).`r`n- HANDOFF.md section 5: P1 changed to UI Performance Analysis (PRIMARY), P1.5 for other project work.`r`n- PATCH_FORMAT.md section 10: A22 added (Remove-Block between anchors without content grep; precedent 0.7.0g).`r`n- OPTIMIZATION_BACKLOG.md section 2.2: R22 added, nameof note added (compiler catches, no audit needed).`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.8.0-docs applied ==='
Log ('Backup: ' + $backupDir)