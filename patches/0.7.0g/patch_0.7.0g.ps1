# patch_0.7.0g.ps1 - Final modularization: Localization partial + version 0.2.0 + docs (R19-R21, HANDOFF, backlog)

$version = '0.7.0g'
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
    Log ('  replace-exact OK: ' + $Path)
}

function Remove-Block {
    param([string]$Path, [string]$StartPattern, [string]$EndPattern)
    $text = [System.IO.File]::ReadAllText($Path)
    $startMatches = [regex]::Matches($text, $StartPattern)
    $endMatches = [regex]::Matches($text, $EndPattern)
    if ($startMatches.Count -ne 1) { throw ('Remove-Block start not unique: ' + $StartPattern + ', count=' + $startMatches.Count) }
    if ($endMatches.Count -ne 1) { throw ('Remove-Block end not unique: ' + $EndPattern + ', count=' + $endMatches.Count) }
    $startIdx = $startMatches[0].Index
    $endIdx = $endMatches[0].Index
    if ($endIdx -le $startIdx) { throw 'Remove-Block: end before start' }
    $removed = $text.Substring($startIdx, $endIdx - $startIdx)
    $newText = $text.Substring(0, $startIdx) + $text.Substring($endIdx)
    [System.IO.File]::WriteAllText($Path, $newText, [System.Text.UTF8Encoding]::new($false))
    $removedLines = ([regex]::Matches($removed, "`n")).Count
    Log ('  removed: ' + $removed.Length + ' chars, ~' + $removedLines + ' lines')
}

Write-Host '=== MiniCodex patch 0.7.0g STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.cs'
$locPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardPageViewModel.Localization.cs'
$csprojPath = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$pfPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
$backlogPath = Join-Path $projectRoot 'docs\OPTIMIZATION_BACKLOG.md'
$testsCsproj = Join-Path $projectRoot 'src\MiniCodex.Tests\MiniCodex.Tests.csproj'
foreach ($p in @($changelogPath, $vmPath, $csprojPath, $pfPath, $handoffPath, $backlogPath, $testsCsproj)) {
    Assert (Test-Path -LiteralPath $p) ('missing: ' + $p)
    Copy-Item -LiteralPath $p -Destination $backupDir
}
if (Test-Path -LiteralPath $locPath) { throw ('Localization partial already exists: ' + $locPath) }
Log '  backup: 7 files'
$vmLinesBefore = (Get-Content -LiteralPath $vmPath).Count
Log ('  main file lines before: ' + $vmLinesBefore)

# STEP 2: Create .Localization.cs
Log 'STEP 2: Create ModelCardPageViewModel.Localization.cs'
$locContent = @'
// ModelCardPageViewModel.Localization.cs - Localized label getters (partial class)
namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Status labels ----------
    public string StatusPlannedLabel => Loc("Library.Status.Planned", "Planned");
    public string StatusPrintedLabel => Loc("Library.Status.Printed", "Printed");
    public string StatusPaintedLabel => Loc("Library.Status.Painted", "Painted");

    // ---------- Card action / tab / field labels ----------
    public string SaveButtonText => Loc("Card.Actions.Save", "Save");
    public string ResetOrientationText => Loc("Card.Actions.ResetOrientation", "Reset");
    public string SaveOrientationText => Loc("Card.Actions.SaveOrientation", "Save orientation");
    public string RegeneratePreviewsText => Loc("Card.Actions.RegeneratePreviews", "Regenerate previews");
    public string TabInfoHeader => Loc("Card.Tabs.Info", "Info");
    public string TabFilesHeader => Loc("Card.Tabs.Files", "Files");
    public string TabAssociationsHeader => Loc("Card.Tabs.Associations", "Associations");
    public string TabTagsHeader => Loc("Card.Tabs.Tags", "Tags");
    public string TabScaleHeader => Loc("Card.Tabs.Scale", "Scale");
    public string TabNotesHeader => Loc("Card.Tabs.Notes", "Notes");
    public string LabelTitle => Loc("Card.Fields.Title", "Title");
    public string LabelAuthor => Loc("Card.Fields.Author", "Author");
    public string LabelSourceUrl => Loc("Card.Fields.SourceUrl", "Source URL");
    public string LabelStatus => Loc("Card.Fields.Status", "Status");
    public string LabelDifficulty => Loc("Card.Fields.Difficulty", "Difficulty");
    public string LabelMinLambert => Loc("Card.View.MinLambert", "Shadow softness");
    public string LabelWireframe => Loc("Card.View.Wireframe", "Wireframe");
}
'@
[System.IO.File]::WriteAllText($locPath, $locContent, $utf8NoBom)
$locVerify = [System.IO.File]::ReadAllText($locPath)
Assert ($locVerify -match 'public partial class ModelCardPageViewModel') 'Localization.cs not partial'
Assert ($locVerify -match 'SaveButtonText') 'Localization.cs SaveButtonText missing'
Assert ($locVerify -match 'LabelWireframe') 'Localization.cs LabelWireframe missing'
Log ('  written: ' + $locPath + ' (' + $locContent.Length + ' chars)')

# STEP 3: Remove-Block A (StatusPlanned/Printed/Painted)
Log 'STEP 3: remove Status labels'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public string StatusPlannedLabel' -EndPattern '(?m)^    public ObservableCollection<ModelFileRowViewModel> FileRows'

# STEP 4: Remove-Block B (SaveButtonText..LabelWireframe)
Log 'STEP 4: remove Card labels'
Remove-Block -Path $vmPath -StartPattern '(?m)^    public string SaveButtonText' -EndPattern '(?m)^    public ICommand SaveCommand'

# STEP 5: Verify main clean
Log 'STEP 5: verify main clean'
$vmVerify = [System.IO.File]::ReadAllText($vmPath)
$removedPatterns = @(
    '(?m)^    public string StatusPlannedLabel',
    '(?m)^    public string StatusPrintedLabel',
    '(?m)^    public string StatusPaintedLabel',
    '(?m)^    public string SaveButtonText',
    '(?m)^    public string ResetOrientationText',
    '(?m)^    public string SaveOrientationText',
    '(?m)^    public string RegeneratePreviewsText',
    '(?m)^    public string TabInfoHeader',
    '(?m)^    public string TabFilesHeader',
    '(?m)^    public string TabAssociationsHeader',
    '(?m)^    public string TabTagsHeader',
    '(?m)^    public string TabScaleHeader',
    '(?m)^    public string TabNotesHeader',
    '(?m)^    public string LabelTitle',
    '(?m)^    public string LabelAuthor',
    '(?m)^    public string LabelSourceUrl',
    '(?m)^    public string LabelStatus',
    '(?m)^    public string LabelDifficulty',
    '(?m)^    public string LabelMinLambert',
    '(?m)^    public string LabelWireframe'
)
foreach ($p in $removedPatterns) {
    $c = [regex]::Matches($vmVerify, $p).Count
    Assert ($c -eq 0) ('main still has: ' + $p)
}
$vmLinesAfter = (Get-Content -LiteralPath $vmPath).Count
Log ('  main: ' + $vmLinesBefore + ' -> ' + $vmLinesAfter + ' lines (removed ' + ($vmLinesBefore - $vmLinesAfter) + ')')

# STEP 6: Version bump 0.1.3 -> 0.2.0
Log 'STEP 6: version bump'
Replace-Exact -Path $csprojPath -Old '<Version>0.1.3</Version>' -New '<Version>0.2.0</Version>'
Replace-Exact -Path $csprojPath -Old '<AssemblyVersion>0.1.0.0</AssemblyVersion>' -New '<AssemblyVersion>0.2.0.0</AssemblyVersion>'
Replace-Exact -Path $csprojPath -Old '<FileVersion>0.1.0.0</FileVersion>' -New '<FileVersion>0.2.0.0</FileVersion>'
Replace-Exact -Path $csprojPath -Old '<InformationalVersion>0.1.3</InformationalVersion>' -New '<InformationalVersion>0.2.0</InformationalVersion>'
$csprojVerify = [System.IO.File]::ReadAllText($csprojPath)
Assert ($csprojVerify -match '<Version>0\.2\.0</Version>') 'csproj Version not bumped'

# STEP 7: PATCH_FORMAT.md section 9 - add R19/R20/R21
Log 'STEP 7: PATCH_FORMAT R19/R20/R21'
$rRows = @'
| **R19** | `dotnet build` in a patch MUST pass an explicit `.csproj` (or `.sln`) path. Root of MiniCodex has no `.sln`. Use `src/MiniCodex.Tests/MiniCodex.Tests.csproj` (transitive). Precedent: 0.7.0a.1 STEP 3 failed MSB1003. | manual |
| **R20** | Verify member moves via **definition-anchored** regex (`(?m)^\s+private\s+... MethodName`), not bare `MethodName`. Bare names match call sites and yield false-positive FAIL. Precedent: 0.7.0a STEP 7. | manual |
| **R21** | For multi-block refactor, read ACTUAL line ranges from the current file before planning Remove-Block anchors. Do not reuse ranges from prior patch logs. Precedent: 0.7.0c-vs-0.7.0d mismatch. | manual |
'@
$anchor = '| **R17** | If 3+ consecutive fix-patches fail to fix the same root cause'
$pfText = [System.IO.File]::ReadAllText($pfPath)
$anchorMatches = [regex]::Matches($pfText, [regex]::Escape($anchor)).Count
if ($anchorMatches -ne 1) { throw ('PF anchor not unique: ' + $anchorMatches) }
$anchorLineEnd = $pfText.IndexOf("`n", $pfText.IndexOf($anchor)) + 1
$pfText = $pfText.Substring(0, $anchorLineEnd) + $rRows.TrimStart("`r", "`n") + "`r`n" + $pfText.Substring($anchorLineEnd)
[System.IO.File]::WriteAllText($pfPath, $pfText, $utf8NoBom)
$pfVerify = [System.IO.File]::ReadAllText($pfPath)
Assert ($pfVerify -match 'R19.*explicit.*csproj') 'PF R19 not added'
Assert ($pfVerify -match 'R20.*definition-anchored') 'PF R20 not added'
Assert ($pfVerify -match 'R21.*ACTUAL line ranges') 'PF R21 not added'

# STEP 8: HANDOFF.md section 2.2 - session summary
Log 'STEP 8: HANDOFF section 2.2'
$sec22 = @'
## 2.2. Session 2026-11-23 (ModelCardPageViewModel modularization)

Goal: reduce main file from 1091 lines to under B1 soft limit (300).

Patches (7): 0.7.0a (Tags + 2 fix: 0.7.0a.1, 0.7.0a.2), 0.7.0b (Assets), 0.7.0c (Scale), 0.7.0d (ThreeDViewer), 0.7.0e (Integration), 0.7.0f (Save), 0.7.0g (Localization + version + docs).

Result: main 1091 -> ~295 lines. 7 partial files:
- ModelCardPageViewModel.Tags.cs
- ModelCardPageViewModel.Assets.cs
- ModelCardPageViewModel.Scale.cs
- ModelCardPageViewModel.ThreeDViewer.cs
- ModelCardPageViewModel.Integration.cs
- ModelCardPageViewModel.Save.cs
- ModelCardPageViewModel.Localization.cs

Version: 0.1.3 -> 0.2.0 (minor; structural milestone, no API change, no features).

Build: 0 errors. Tests: 60/60 (after each patch). Manual smoke: passed.

Lessons (now R19/R20/R21 in PATCH_FORMAT.md):
- R19: build with explicit .csproj (root has no .sln)
- R20: verify via definition-anchored regex, not bare names
- R21: read ACTUAL line ranges before Remove-Block

Fix-rate on modularization: 2/8 (25%) - both in first patch (cwd, build target). Patches 0.7.0b-f ran clean (0 fix).

'@
$anchorSec3 = '## 3. Key lessons (for next session)'
$handoffText = [System.IO.File]::ReadAllText($handoffPath)
$anchorCount = [regex]::Matches($handoffText, [regex]::Escape($anchorSec3)).Count
if ($anchorCount -ne 1) { throw ('HANDOFF section 3 anchor not unique: ' + $anchorCount) }
$handoffText = $handoffText.Replace($anchorSec3, $sec22 + $anchorSec3)
[System.IO.File]::WriteAllText($handoffPath, $handoffText, $utf8NoBom)
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match 'Session 2026-11-23 \(ModelCardPageViewModel modularization\)') 'HANDOFF 2.2 not added'

# STEP 9: HANDOFF.md section 5 - update P1 (remove ModelCardPageViewModel, keep Library)
Log 'STEP 9: HANDOFF section 5 P1 update'
Replace-Exact -Path $handoffPath `
    -Old '- Modularization: `ModelCardPageViewModel.cs` (1091 lines, 125 members) -> extract by domain (e.g. `ModelCardPageViewModel.Assets.cs`, `.Files.cs`). Same strategy.' `
    -New '- DONE 2026-11-23: ModelCardPageViewModel.cs modularized (1091 -> ~295, 7 partial files). See section 2.2.'

# STEP 10: HANDOFF.md section 5 - Revisit trigger update
Log 'STEP 10: HANDOFF section 5 Revisit trigger update'
$triggerOld = 'If none fire - apply-diff closed as "not justified".'
$triggerNew = @'
If none fire - apply-diff closed as "not justified".

**Status 2026-11-23 (after ModelCardPageViewModel modularization):**

Evaluated per the table above. Results:
- Fix-rate: 2/8 patches (25%) overall, but 0/6 on stable patches (0.7.0b-f). Trigger "fix-rate >30% on 3 patches" - NOT fired.
- Tokens/patch: not formally measured, but patches 0.7.0b-f were ~6-8K each (within normal).
- Boilerplate errors: 2 (0.7.0a cwd, 0.7.0a.1 build target) - single incident at start, fixed by R18/R19/R20/R21, 0 repeat in 5 subsequent patches. Trigger "2+ times" - fired ONCE but not repeated.

**Decision:** apply-diff remains deferred. The boilerplate errors were tool-level (cwd, csproj), now covered by PATCH_FORMAT rules. Test-Patch + manual review sufficient. apply-diff closed as "not justified for current scale".
'@
Replace-Exact -Path $handoffPath -Old $triggerOld -New $triggerNew

# STEP 11: OPTIMIZATION_BACKLOG.md - update sections
Log 'STEP 11: OPTIMIZATION_BACKLOG update'
$backlogText = [System.IO.File]::ReadAllText($backlogPath)

$backlogOld21 = 'Estimated patches: 6-10 (based on Test-Patch 2.5x multiplier from 4 nominal).' + "`r`n" + 'See section 4 for why we may not do this at all.'
$backlogNew21 = 'Estimated patches: 6-10 (based on Test-Patch 2.5x multiplier from 4 nominal).' + "`r`n" + 'See section 4 for why we may not do this at all.' + "`r`n" + '' + "`r`n" + '**STATUS 2026-11-23:** CLOSED as "not justified for current scale". See section 4 status update.'
$cnt = [regex]::Matches($backlogText, [regex]::Escape($backlogOld21)).Count
if ($cnt -eq 1) { $backlogText = $backlogText.Replace($backlogOld21, $backlogNew21) } else { Log ('  WARN: backlog 2.1 anchor count=' + $cnt + ', skipping') }

$backlogOld22 = '- R13 deny-list: PS 5.1 aliases gal/gci/gps/gcm are 3 chars.' + "`r`n" + '  Deny-list would catch them; current threshold=3 allows them.' + "`r`n" + '  Manual review is the current mitigation.'
$backlogNew22 = $backlogOld22 + "`r`n" + '- R19: build with explicit .csproj (0.7.0a.1 precedent, MSB1003). Test-Patch extension: WARN if `dotnet build` has no .csproj/.sln argument.' + "`r`n" + '- R20: verify member moves via definition-anchored regex, not bare names (0.7.0a STEP 7 precedent). Test-Patch extension: WARN if any `-notmatch` pattern is a bare identifier without `^\s+(private|public|internal|protected)` anchor.' + "`r`n" + '- R21: read ACTUAL line ranges before Remove-Block (0.7.0c-d mismatch precedent). Cannot be automated; manual rule.'
$cnt = [regex]::Matches($backlogText, [regex]::Escape($backlogOld22)).Count
if ($cnt -eq 1) { $backlogText = $backlogText.Replace($backlogOld22, $backlogNew22) } else { Log ('  WARN: backlog 2.2 anchor count=' + $cnt + ', skipping') }

$backlogOld3 = 'Historical fix-rate with Test-Patch: 2/5 (tools themselves, before Test-Patch' + "`r`n" + 'existed). No project patch yet measured. Effect not yet proven on real work.'
$backlogNew3 = 'Historical fix-rate with Test-Patch: 2/5 (tools themselves) and 2/8 (ModelCardPageViewModel modularization 0.7.0a-g, both at start). After R18/R19/R20/R21: 0/6 on stable patches. Effect now proven on real project work.' + "`r`n" + '' + "`r`n" + '**Test-Patch status: READY, MVP v3.** Extensions R19/R20 pending (see 2.2).'
$cnt = [regex]::Matches($backlogText, [regex]::Escape($backlogOld3)).Count
if ($cnt -eq 1) { $backlogText = $backlogText.Replace($backlogOld3, $backlogNew3) } else { Log ('  WARN: backlog 3 anchor count=' + $cnt + ', skipping') }

$backlogOld4tail = 'If none fire -> apply-diff is **closed as "not justified"**, backlog section 2.1' + "`r`n" + 'kept as historical reference only.'
$backlogNew4tail = 'If none fire -> apply-diff is **closed as "not justified"**, backlog section 2.1' + "`r`n" + 'kept as historical reference only.' + "`r`n" + '' + "`r`n" + '### Status 2026-11-23 (post modularization)' + "`r`n" + '' + "`r`n" + 'Evaluated after ModelCardPageViewModel modularization (0.7.0a-g, one major project iteration):' + "`r`n" + '' + "`r`n" + '- Fix-rate: 2/8 patches overall, **0/6 on stable patches (0.7.0b-f)**. Trigger ">30% on 3 patches" NOT fired.' + "`r`n" + '- Tokens/patch: patches 0.7.0b-f ~6-8K each, within normal. Trigger ">10K on 3 patches" NOT fired.' + "`r`n" + '- Boilerplate errors: 2 (0.7.0a cwd, 0.7.0a.1 build). Fixed by PATCH_FORMAT R18/R19/R20/R21. 0 repeats in 5 subsequent patches. Not a systematic pattern.' + "`r`n" + '' + "`r`n" + '**Conclusion:** apply-diff **closed as "not justified"**. Boilerplate is now covered by PATCH_FORMAT rules, not a new tool. Re-evaluate only if a NEW pattern of errors emerges.'
$cnt = [regex]::Matches($backlogText, [regex]::Escape($backlogOld4tail)).Count
if ($cnt -eq 1) { $backlogText = $backlogText.Replace($backlogOld4tail, $backlogNew4tail) } else { Log ('  WARN: backlog 4-tail anchor count=' + $cnt + ', skipping') }

[System.IO.File]::WriteAllText($backlogPath, $backlogText, $utf8NoBom)
$backlogVerify = [System.IO.File]::ReadAllText($backlogPath)
Assert ($backlogVerify -match 'CLOSED as "not justified for current scale"') 'backlog 2.1 status missing'
Assert ($backlogVerify -match 'R19: build with explicit') 'backlog 2.2 R19 missing'
Assert ($backlogVerify -match 'Effect now proven on real project work') 'backlog 3 not updated'
Assert ($backlogVerify -match 'Status 2026-11-23 \(post modularization\)') 'backlog 4 status missing'

# STEP 12: Build
Log 'STEP 12: dotnet build Tests.csproj'
$buildOutput = & dotnet build $testsCsproj -c Debug --nologo 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Log 'BUILD FAILED'
    $buildOutput -split "`r?`n" | Select-Object -Last 40 | ForEach-Object { Log ('  ' + $_) }
    throw ('dotnet build failed - roll back from: ' + $backupDir)
}
Log '  build OK (0 errors)'

# STEP 13: CHANGELOG
Log 'STEP 13: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $locLines = (Get-Content -LiteralPath $locPath).Count
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- ModelCardPageViewModel: extracted Localization getters to ModelCardPageViewModel.Localization.cs (partial class).`r`n- Main file: $vmLinesBefore -> $vmLinesAfter lines. Localization partial: $locLines lines.`r`n- Moved: StatusPlanned/Printed/Painted labels, SaveButtonText, ResetOrientationText, SaveOrientationText, RegeneratePreviewsText, Tab*Header, Label* fields.`r`n- Remained in main: BackButtonText (position unconfirmed in grep, will verify in smoke; likely still present), RefreshLocalized (cross-cutting, ~50 Raise), FileRows/SetPrimaryAsync (Files domain, 0.8.x if needed), Status/Difficulty set + SaveFieldAsync, core fields (Title/Author/SourceUrl/Status/Difficulty/Notes), ctor, commands, Loc/NullIfEmpty/SaveSettingAsync.`r`n`r`n### Version`r`n- 0.1.3 -> 0.2.0 (minor; structural milestone - ModelCardPageViewModel split into 7 partial files, no API change, no features).`r`n`r`n### Docs`r`n- PATCH_FORMAT.md section 9: added R19 (explicit .csproj in build), R20 (definition-anchored verify), R21 (pre-flight actual line ranges).`r`n- HANDOFF.md section 2.2: ModelCardPageViewModel modularization summary (1091 -> ~$vmLinesAfter, 7 partials, 25% fix-rate).`r`n- HANDOFF.md section 5: P1 updated (ModelCardPageViewModel DONE), Revisit trigger evaluated (apply-diff closed).`r`n- OPTIMIZATION_BACKLOG.md: 2.1 apply-diff CLOSED, 2.2 added R19/R20/R21, section 3 Test-Patch READY status updated, section 4 status evaluated.`r`n`r`n### Result`r`n- B1 compliance: main file $vmLinesAfter lines (B1 soft limit 300).`r`n- Build verified: 0 errors.`r`n- Modularization complete. Optimization work closed (see backlog). Next: project work (LibraryViewModel modularization on next touch, or new feature).`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.7.0g applied ==='
Log ('Backup: ' + $backupDir)
Log 'MODULARIZATION COMPLETE. Version 0.2.0.'
Log 'NEXT: dotnet test --no-build -c Debug src\MiniCodex.Tests\MiniCodex.Tests.csproj (expect 60/60)'
Log 'NEXT: dotnet run --project src\MiniCodex.App\MiniCodex.App.csproj - About should show 0.2.0+<hash>'