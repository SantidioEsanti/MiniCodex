# patch_0.6.1.ps1 - Documentation: pause optimization, add backlog, plan modularization

$version = '0.6.1'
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
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 occurrence in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + $Path)
}

Write-Host '=== MiniCodex patch 0.6.1 STARTING ==='

# STEP 1: Backup
Log 'STEP 1: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$handoffPath = Join-Path $projectRoot 'docs\HANDOFF.md'
$docPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$backlogPath = Join-Path $projectRoot 'docs\OPTIMIZATION_BACKLOG.md'
Assert (Test-Path -LiteralPath $changelogPath) 'CHANGELOG.md missing'
Assert (Test-Path -LiteralPath $handoffPath) 'docs/HANDOFF.md missing'
Assert (Test-Path -LiteralPath $docPath) 'docs/PATCH_FORMAT.md missing'
if (Test-Path -LiteralPath $backlogPath) { throw ('OPTIMIZATION_BACKLOG.md already exists: ' + $backlogPath) }
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Copy-Item -LiteralPath $handoffPath -Destination $backupDir
Copy-Item -LiteralPath $docPath -Destination $backupDir
Log ('  backup: ' + $changelogPath)
Log ('  backup: ' + $handoffPath)
Log ('  backup: ' + $docPath)

# STEP 2: Create docs/OPTIMIZATION_BACKLOG.md
Log 'STEP 2: docs/OPTIMIZATION_BACKLOG.md'
$backlogContent = @'
# OPTIMIZATION_BACKLOG - MiniCodex

Status: paused 2026-11-22. Read only when Revisit trigger fires (see section 4).
Companion: docs/HANDOFF.md section 5, docs/PATCH_FORMAT.md section 11.

---

## 1. Why paused

Two optimization sessions (2026-11-17..19, 2026-11-21..22) delivered six working tools
and PATCH_FORMAT v1.2, but the project itself (v0.1.3) has not moved in two days.

Key finding: the 78% fix-rate in session 1 was a **reliability** problem (cwd,
regex, $matches collision, append race), not a **volume** problem. Test-Patch.ps1
attacks reliability. apply-diff.ps1 would attack volume only - it would not have
prevented any of the 7 historical fix-patches.

Decision: stop optimization. Resume project work. Re-evaluate after one major
project iteration (feature end-to-end).

---

## 2. Deferred plans (full detail)

### 2.1 apply-diff.ps1 - JSON-spec patches (A.1-A.4)

Agreed architecture: declarative JSON spec, not unified diff.

Rationale:
- No git/patch.exe dependency
- Reuses Test-Patch.ps1 as gatekeeper (R16)
- Boilerplate is 65% of a typical patch (~75 of 115 lines)
- Diff-first does not address reliability, only volume

Spec shape (~30 lines):
{
  "version": "0.7.0a",
  "title": "Add feature X",
  "backup": ["src/File1.cs", "CHANGELOG.md"],
  "replacements": [{"file": "src/File1.cs", "old": "...", "new": "..."}],
  "creates": [{"file": "src/New.cs", "content": "..."}],
  "verifies": [{"file": "src/File1.cs", "contains": "..."}]
}

Scope: replace + create + verify only. No delete/copy/condition in MVP.

Flow:
1. AI writes patch_0.7.0a.json
2. apply-diff.ps1 reads spec, validates schema
3. Generates full patch_0.7.0a.ps1 (header + helpers + backup + steps + verify + CHANGELOG)
4. Runs Test-Patch.ps1 on generated .ps1 (gatekeeper)
5. On PASS, calls accept-patch.ps1 flow (preview, y/N, backup, verify)

Estimated patches: 6-10 (based on Test-Patch 2.5x multiplier from 4 nominal).
See section 4 for why we may not do this at all.

### 2.2 Test-Patch extensions (v4+)

- R16 word-bounds heuristic: WARN if regex pattern matches identifier
  without \b. Known false positives on $ anchors.
- R5a inline `if (...) { Log 'STEP N' }`: currently not parsed.
  Rare pattern, skip unless encountered twice.
- post-write window: 2000 chars is arbitrary. Consider configurable.
- R13 deny-list: PS 5.1 aliases gal/gci/gps/gcm are 3 chars.
  Deny-list would catch them; current threshold=3 allows them.
  Manual review is the current mitigation.

### 2.3 tools/build-watch.ps1

dotnet watch build in background, eliminate build wait during iteration.
Value: median build ~8s, so saves little. Low priority. Not started.

### 2.4 tools/metrics.ps1

Parse patches/*/patch_*.log and *.meta.json, produce session metrics:
- patches per session
- fix-patch ratio (X.Y.Z.N / X.Y.Z)
- tokens/patch (estimated from log size)
Value: measurable, but only worth building once we have 5+ project patches.

---

## 3. What already works (do not rebuild)

| Tool | Purpose | Status |
|---|---|---|
| tools/handoff-pack.ps1 | Session start pack | READY |
| tools/get-context.ps1 | Fragment retrieval | READY |
| tools/accept-patch.ps1 | 10 validation checks + clipboard runner | READY |
| tools/PATCH_TEMPLATE.ps1 | Skeleton + Replace-Exact + Replace-Regex-* | READY |
| tools/Test-Patch.ps1 | Pre-flight linter v3 | READY (MVP v3) |
| docs/PATCH_FORMAT.md | R1-R18, A1-A22 | v1.2 |

Historical fix-rate with Test-Patch: 2/5 (tools themselves, before Test-Patch
existed). No project patch yet measured. Effect not yet proven on real work.

---

## 4. Revisit trigger (conditions to resume optimization)

Resume only after **one major project iteration** (feature end-to-end).
During that iteration, measure per patch: fix-rate, tokens, manual steps.
Log to docs/HANDOFF.md section 7.

Triggers (any one fires -> resume apply-diff A.1):

| Condition | Action |
|---|---|
| Fix-rate > 30% on 3 patches despite Test-Patch | Priority: extend Test-Patch, NOT apply-diff |
| Tokens/patch > 10K on 3 consecutive patches | apply-diff justified, start A.1 |
| Boilerplate errors (cwd, header, encoding) 2+ times | apply-diff justified, start A.1 |

If none fire -> apply-diff is **closed as "not justified"**, backlog section 2.1
kept as historical reference only.

---

## 5. How to re-evaluate

When trigger fires:
1. Update HANDOFF.md section 5 (move apply-diff back to P1)
2. Re-read this document section 2.1
3. Write patch 0.7.0a (apply-diff skeleton) per A.1
4. Smoke on 2-3 historical patches (0.5.7 Replace-Exact, 0.6.0a.2 WriteAllText,
   0.6.0c Replace-Exact+WriteAllText) - covers all replacement types.

If no trigger fires after project iteration: archive this file, do not delete
(it documents why we stopped).
'@
[System.IO.File]::WriteAllText($backlogPath, $backlogContent, $utf8NoBom)
$backlogVerify = [System.IO.File]::ReadAllText($backlogPath)
Assert ($backlogVerify -match 'OPTIMIZATION_BACKLOG') 'backlog missing header'
Assert ($backlogVerify -match 'Revisit trigger') 'backlog missing revisit section'
Log ('  written: ' + $backlogPath + ' (' + $backlogContent.Length + ' chars)')

# STEP 3: HANDOFF section 5 rewrite (structural replace by section markers)
Log 'STEP 3: HANDOFF section 5 rewrite'
$handoff = [System.IO.File]::ReadAllText($handoffPath)
$startMarker = '## 5. Next steps (priorities)'
$endMarker = '## 6. Open questions'
$startCount = [regex]::Matches($handoff, [regex]::Escape($startMarker)).Count
$endCount = [regex]::Matches($handoff, [regex]::Escape($endMarker)).Count
if ($startCount -ne 1) { throw ('section 5 start marker not unique: ' + $startCount) }
if ($endCount -ne 1) { throw ('section 6 marker not unique: ' + $endCount) }
$startIdx = $handoff.IndexOf($startMarker)
$endIdx = $handoff.IndexOf($endMarker)
if ($endIdx -le $startIdx) { throw 'section markers out of order' }
$newSection5 = @'
## 5. Next steps (priorities)

Status 2026-11-22: tools work paused. See "Revisit trigger" below and `docs/OPTIMIZATION_BACKLOG.md`.

### P1 - project work (TBD)

Next patch is a project feature or refactor (not tooling). Candidates:

- Modularization: `LibraryViewModel.cs` (1184 lines) -> extract `LibraryViewModel.Tags.cs` (partial). Trigger: on next touch. B1 soft limit (300) not enforced automatically.
- Modularization: `ModelCardPageViewModel.cs` (1091 lines, 125 members) -> extract by domain (e.g. `ModelCardPageViewModel.Assets.cs`, `.Files.cs`). Same strategy.
- New feature: TBD (roadmap not yet defined in this doc).

### P2 - deferred optimization (see OPTIMIZATION_BACKLOG.md)

- `tools/apply-diff.ps1` (JSON-spec, A.1-A.4) - deferred pending trigger
- Test-Patch extensions (R16 word-bounds WARN, R5a inline if, R13 deny-list) - deferred
- `tools/build-watch.ps1`, `tools/metrics.ps1` - deferred

### Cleanup (unchanged)

- Check .gitignore: backups/, dist/, data/, *.log - not committed; patches/, docs/context/ - committed.
- Delete patches/0.5.9a.2, 0.5.9a.2.1, 0.5.9a.2.2 (failed attempts) - keep as history (R17 precedent).
- Temp files: C:\Temp\mcx-test (if left over).

### Revisit trigger (optimization return)

Return to optimization only after **one major project iteration** (feature end-to-end). During that iteration measure: fix-rate, tokens/patch, manual steps. Trigger conditions for applying apply-diff:

| Trigger | Action |
|---|---|
| Fix-rate > 30% on 3 patches despite Test-Patch | Extend Test-Patch, not apply-diff |
| Tokens/patch > 10K on 3 consecutive patches | apply-diff justified, A.1 |
| Boilerplate errors (cwd, header) 2+ times | apply-diff justified, A.1 |

If none fire - apply-diff closed as "not justified".

'@
$handoff = $handoff.Substring(0, $startIdx) + $newSection5 + $handoff.Substring($endIdx)
[System.IO.File]::WriteAllText($handoffPath, $handoff, $utf8NoBom)
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match 'tools work paused') 'HANDOFF new section 5 missing paused text'
Assert ($handoffVerify -notmatch 'P1 - tools that unblock workflow') 'HANDOFF old P1 header still present'
Assert ($handoffVerify -match 'Revisit trigger \(optimization return\)') 'HANDOFF revisit trigger missing'
Log '  HANDOFF section 5 rewritten'

# STEP 4: HANDOFF section 2.1 insert
Log 'STEP 4: HANDOFF section 2.1 insert'
$anchor = '## 3. Key lessons (for next session)'
$anchorCount = [regex]::Matches($handoff, [regex]::Escape($anchor)).Count
if ($anchorCount -ne 1) { throw ('section 3 anchor not unique: ' + $anchorCount) }
$newSection21 = @'
## 2.1. Session 2026-11-21..22

Goal: pre-flight patch validation (reduce fix-rate).

Delivered:
- `tools/Test-Patch.ps1` v3 - pre-flight linter: R4 (used=>defined helpers), R5a (backup before modify), R6 (backup subset, variables->WARN), R13 (func names >=3), post-write (WARN heuristic). Status: READY.
- PATCH_FORMAT.md R18 - cwd inheritance for `powershell -File` (precedent: 0.6.0a).
- PATCH_FORMAT.md section 12 - known limitations of Test-Patch.
- HANDOFF.md section 4 Step 3 - AI runs Test-Patch before sending.

Patches (6): 0.6.0a (failed cwd), 0.6.0a.1 (fixed cwd), 0.6.0a.2 (rule semantics per smoke), 0.6.0b (workflow docs), 0.6.0c (post-write regex), 0.6.1 (this - docs + backlog).

Lesson: rules must match practice (smoke on 5 historical patches). Fix-rate on tools themselves: 2/6 patches needed fix-patches.

Decision: optimization paused. Project work resumes. See section 5 and OPTIMIZATION_BACKLOG.md.

'@
$handoff = $handoff.Replace($anchor, $newSection21 + $anchor)
[System.IO.File]::WriteAllText($handoffPath, $handoff, $utf8NoBom)
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match '## 2\.1\. Session 2026-11-21') 'HANDOFF section 2.1 missing'
Log '  HANDOFF section 2.1 inserted'

# STEP 5: HANDOFF section 4 Step 1 - add backlog line
Log 'STEP 5: HANDOFF section 4 Step 1'
$old = '- docs/context/symbols.json      (machine-readable manifest)'
$new = $old + "`r`n- docs/OPTIMIZATION_BACKLOG.md  (deferred optimization, only if Revisit trigger fires)"
Replace-Exact -Path $handoffPath -Old $old -New $new
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match 'OPTIMIZATION_BACKLOG\.md  \(deferred optimization') 'HANDOFF step 1 backlog line missing'

# STEP 6: HANDOFF section 6 p.4 - add ModelCardPageViewModel candidate
Log 'STEP 6: HANDOFF section 6 p.4'
$old = '4. Modularization of LibraryViewModel.cs (1184 lines). B1 (soft limit 300) is a rule, not a project. On next touch, extract to LibraryViewModel.Tags.cs (partial). Not now.'
$new = '4. Modularization candidates (B1 soft limit 300; not enforced automatically; trigger = on next touch).' + "`r`n" + '   a) LibraryViewModel.cs (1184 lines): extract LibraryViewModel.Tags.cs (partial).' + "`r`n" + '   b) ModelCardPageViewModel.cs (1091 lines, 125 members): extract ModelCardPageViewModel.Assets.cs and .Files.cs (partial).'
Replace-Exact -Path $handoffPath -Old $old -New $new
$handoffVerify = [System.IO.File]::ReadAllText($handoffPath)
Assert ($handoffVerify -match 'ModelCardPageViewModel\.cs \(1091 lines') 'HANDOFF section 6 p.4 ModelCard update missing'

# STEP 7: PATCH_FORMAT section 11 - apply-diff status
Log 'STEP 7: PATCH_FORMAT section 11'
$old = '| `tools/apply-diff.ps1` | Diff-first patches (C2) | P1 |'
$new = '| `tools/apply-diff.ps1` | Diff-first patches (C2) | P2 (deferred, see OPTIMIZATION_BACKLOG.md) |'
Replace-Exact -Path $docPath -Old $old -New $new
$docVerify = [System.IO.File]::ReadAllText($docPath)
Assert ($docVerify -match 'P2 \(deferred, see OPTIMIZATION_BACKLOG') 'PATCH_FORMAT apply-diff status not updated'

# STEP 8: CHANGELOG
Log 'STEP 8: CHANGELOG'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Changed`r`n- Optimization work paused. Project work resumes. See HANDOFF section 5 and OPTIMIZATION_BACKLOG.md.`r`n- HANDOFF section 5 rewritten: P1 = project work (TBD), P2 = deferred optimization, Revisit trigger section added.`r`n- HANDOFF section 2.1 added: session 2026-11-21..22 summary (Test-Patch v3 READY, 6 patches).`r`n- HANDOFF section 6 p.4: ModelCardPageViewModel.cs (1091 lines) added as modularization candidate.`r`n- PATCH_FORMAT section 11: apply-diff.ps1 P1 -> P2 (deferred).`r`n`r`n### Added`r`n- docs/OPTIMIZATION_BACKLOG.md: full deferred plans (apply-diff A.1-A.4, Test-Patch extensions, build-watch, metrics) + revisit trigger.`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 0.6.1 applied ==='
Log ('Backup: ' + $backupDir)