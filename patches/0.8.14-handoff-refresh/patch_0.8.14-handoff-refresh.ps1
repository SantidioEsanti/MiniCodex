# patch_0.8.14-handoff-refresh.ps1 - Refresh HANDOFF.md to 2026-12-07 (session close)
Write-Host "=== MiniCodex patch 0.8.14-handoff-refresh STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.14-handoff-refresh'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$target        = Join-Path $projectRoot 'docs\HANDOFF.md'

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

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($Content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60 chars of anchor: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $target"

# STEP 1: Backup (R5, R6)
Log "STEP 1: backup HANDOFF.md"
$bkPath = Join-Path $backupDir "HANDOFF.md.bak_$version"
Copy-Item -LiteralPath $target -Destination $bkPath -Force
Log "  backed up -> $bkPath"

# STEP 2: Pre-flight (R21, A1, A9)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($target)
$sha = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
Log "  SHA256 prefix: $($sha.Substring(0,16))"

$nl = "`r`n"
if ($content.Contains("`n") -and -not $content.Contains("`r`n")) { $nl = "`n" }
Log "  line-ending: $(if ($nl -eq "`r`n") { 'CRLF' } else { 'LF' })"

# sanity: R24 from 0.8.12 present
$cntR24 = [regex]::Matches($content, [regex]::Escape('### R24 - Absolute paths in PowerShell commands')).Count
Log "  gate0: R24 section count = $cntR24 (must be 1, from 0.8.12)"
Assert ($cntR24 -eq 1) "R24 section missing - 0.8.12 must be applied first"

# gate: header block present and unique
$hdrOld = '# HANDOFF - MiniCodex v0.1.3' + $nl + $nl + 'Date: 2026-11-19' + $nl + 'Project version: 0.1.3' + $nl + 'Status: 60/60 tests, 0 warnings, 0 errors' + $nl + 'Companion doc: docs/PATCH_FORMAT.md v1.2 (patch rules)'
$cntHdr = [regex]::Matches($content, [regex]::Escape($hdrOld)).Count
Log "  gate1: header block count = $cntHdr (must be 1)"
Assert ($cntHdr -eq 1) "header block not found or ambiguous"

# gate: v0.3.0 not yet in header
$cntNew = [regex]::Matches($content, [regex]::Escape('# HANDOFF - MiniCodex v0.3.0')).Count
Log "  gate2: v0.3.0 header count = $cntNew (must be 0)"
Assert ($cntNew -eq 0) "header already refreshed - patch may already be applied"

# STEP 3: Header refresh
Log "STEP 3: header refresh"
$hdrNew = @'
# HANDOFF - MiniCodex v0.2.0

Date: 2026-12-07
Project version: 0.2.0 (0.3.0 release pending, deferred to separate session)
Status: tests pending re-run; latest patch build OK (App.csproj -c Debug, R22)
Companion doc: docs/PATCH_FORMAT.md v1.2 (rules R1-R24)
'@
$hdrNewNorm = $hdrNew.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $hdrOld -New $hdrNewNorm -ExpectedCount 1
Log "  replaced [header]"

# STEP 4: P1 -> CLOSED
Log "STEP 4: P1 status update"
$p1Old = @'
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
'@
$p1New = @'
### P1 - UI Performance Analysis (CLOSED 2026-12-05)

Status: CLOSED. All measurements in docs/PERF_BASELINE.md sections 4-5.

Highlights: warm reload 4.8s -> 6ms (800x); cold storm 8.8min -> 3.4min (2.6x); UI thread no longer blocked; managed heap 660MB -> 22MB.

Delivered (0.8.1a - 0.8.9): instrumentation, virtualization (0.8.3), card reuse (0.8.7a), bitmap cache (0.8.6), scan UI freeze fix (0.8.7b), top-bar WrapPanel (0.8.8b.4), hover throttle (0.8.4b).
'@
$p1OldNorm = $p1Old.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$p1NewNorm = $p1New.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $p1OldNorm -New $p1NewNorm -ExpectedCount 1
Log "  replaced [P1]"

# STEP 5: P2 -> CLOSED (apply-diff decision kept as-is)
Log "STEP 5: P2 status update"
$p2Old = @'
### P2 - deferred optimization (see OPTIMIZATION_BACKLOG.md)

- `tools/apply-diff.ps1` (JSON-spec, A.1-A.4) - deferred pending trigger
- Test-Patch extensions (R16 word-bounds WARN, R5a inline if, R13 deny-list) - deferred
- `tools/build-watch.ps1`, `tools/metrics.ps1` - deferred
'@
$p2New = @'
### P2 - deferred optimization (CLOSED 2026-11-23; apply-diff not justified)

Status: CLOSED. Decision: apply-diff remains deferred, not justified for current scale (see Revisit trigger below).

- `tools/apply-diff.ps1` - closed as "not justified"
- Test-Patch extensions (R16 word-bounds WARN, R5a inline if, R13 deny-list) - deferred
- `tools/build-watch.ps1`, `tools/metrics.ps1` - deferred
'@
$p2OldNorm = $p2Old.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$p2NewNorm = $p2New.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $p2OldNorm -New $p2NewNorm -ExpectedCount 1
Log "  replaced [P2]"

# STEP 6: P3 - insert new section before Cleanup
Log "STEP 6: P3 new section"
$cleanupAnchor = '### Cleanup (unchanged)'
$cntCleanup = [regex]::Matches($content, [regex]::Escape($cleanupAnchor)).Count
Log "  gate3: cleanup anchor count = $cntCleanup (must be 1)"
Assert ($cntCleanup -eq 1) "Cleanup anchor not found or ambiguous"

$p3New = @'
### P3 - Minor optimizations (2026-12-07)

Status: 2/5 closed (see PERF_BASELINE.md sections 6 and 6.1).

Closed:
- Hover throttle (0.8.4b)
- Dynamic preview semaphore (0.8.10): Math.Max(1, Math.Min(cores - 1, 8))
- GC.Collect per GenerateAll (0.8.13b): closed as not reproducible (3/3 samples < 0.2ms; gc2_delta=0 during 4.8s SlowFrame)

Open (Low, deferred):
- Off-screen rubber-band selection
- Hy3D memory pressure (edge case)
- 400MB BitmapCache insufficient

New investigations (Medium, see PERF_BASELINE.md section 6.1):
- 0.8.13 PreviewStorm cold-1281 slowdown (needs A/B vs 0.8.9)

### Cleanup (unchanged)
'@
$p3NewNorm = $p3New.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $cleanupAnchor -New $p3NewNorm -ExpectedCount 1
Log "  inserted [P3 section]"

# STEP 7: section 6 open questions - mark #1 and #4
Log "STEP 7: section 6 open questions"
$q1Old = '1. apply-diff.ps1 vs .ps1 patches. Diff-first is faster but harder for logic (backup, conditions). Pilot on one feature will decide.'
$q1New = '1. ~~apply-diff.ps1 vs .ps1 patches.~~ CLOSED 2026-11-23: apply-diff remains deferred, not justified for current scale.'
$content = Replace-Exact -Content $content -Old $q1Old -New $q1New -ExpectedCount 1
Log "  replaced [Q1]"

$q4Old = @'
4. Modularization candidates (B1 soft limit 300; not enforced automatically; trigger = on next touch).
   a) LibraryViewModel.cs (1184 lines): extract LibraryViewModel.Tags.cs (partial).
   b) ModelCardPageViewModel.cs (1091 lines, 125 members): extract ModelCardPageViewModel.Assets.cs and .Files.cs (partial).
'@
$q4New = @'
4. Modularization candidates (B1 soft limit 300; not enforced automatically; trigger = on next touch).
   a) LibraryViewModel.cs (1226 lines): P1.5 candidate, not yet started. Defer until profiling proves a specific subdomain blocks UI.
   b) ~~ModelCardPageViewModel.cs (1091 lines, 125 members): extract partials.~~ DONE 2026-11-23: 302 lines main + 7 partials (0.7.0a-g).
'@
$q4OldNorm = $q4Old.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$q4NewNorm = $q4New.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $q4OldNorm -New $q4NewNorm -ExpectedCount 1
Log "  replaced [Q4]"

# STEP 8: section 7 metrics refresh
Log "STEP 8: section 7 metrics"
$mOld = @'
| Metric | Now | Target |
|---|---|---|
| Fix-rate | 78% (pilot) | <=20% |
| Tokens per session start | 19K | <=15K |
| Manual steps per patch | 2 | 2 |
| AI time per patch | ~5 min | ~3 min |
| Tools broken | - | 0 (R16) |
'@
$mNew = @'
| Metric | 2026-12-07 | Target |
|---|---|---|
| Fix-rate (session 2026-12-05..07) | 0/6 (all clean) | <=20% |
| Tokens per session start | ~19K (HANDOFF_PACK) | <=15K |
| Manual steps per patch | 2 (Ctrl+C, Ctrl+V) | 2 |
| Tools broken | 0 | 0 (R16) |
'@
$mOldNorm = $mOld.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$mNewNorm = $mNew.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $mOldNorm -New $mNewNorm -ExpectedCount 1
Log "  replaced [metrics]"

# STEP 9: patch history rename + append
Log "STEP 9: patch history"
$phOld = '## Patch history reference (this session)'
$phNew = '## Patch history reference (session 2026-11-17..19, tools)'
$content = Replace-Exact -Content $content -Old $phOld -New $phNew -ExpectedCount 1
Log "  renamed [patch history old header]"

$endAnchor = '| 0.5.9c.1 | SUCCESS: PATCH_FORMAT.md sections 9-11 via single WriteAllText |'
$cntEnd = [regex]::Matches($content, [regex]::Escape($endAnchor)).Count
Log "  gate4: end-anchor count = $cntEnd (must be 1)"
Assert ($cntEnd -eq 1) "end-anchor not found or ambiguous"

$newHist = @'
| 0.5.9c.1 | SUCCESS: PATCH_FORMAT.md sections 9-11 via single WriteAllText |

## Patch history reference (session 2026-12-05..07, P1/P3 closure)

| Patch | Result |
|---|---|
| 0.8.10-dynamic-semaphore | Adaptive preview concurrency (Math.Max(1, Math.Min(cores-1, 8))) |
| 0.8.11-docs-r24-absolute-paths | R24 added to PATCH_FORMAT.md section 9 |
| 0.8.12-docs-r24-handoff | R24 lesson in section 3 + absolute-path examples in section 4 |
| 0.8.13a-gc-instrumentation | [PERF] GC.Collect took=X timing wrapper |
| 0.8.13b-gc-collect-close-as-not-repro | GC.Collect closed (not repro); 0.8.13 slowdown opened in PERF_BASELINE 6.1 |
| 0.8.14-handoff-refresh | This patch: HANDOFF.md state refresh to 2026-12-07 |
'@
$newHistNorm = $newHist.Replace("`r`n","`n").Replace("`n",$nl).TrimEnd()
$content = Replace-Exact -Content $content -Old $endAnchor -New $newHistNorm -ExpectedCount 1
Log "  appended [patch history 0.8.x]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 10: build gatekeeper (R19, R22, Debug; docs-only sanity)
Log "STEP 10: build gatekeeper (App.csproj, Debug; unchanged code, sanity)"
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

# STEP 11: CHANGELOG (R10)
Log "STEP 11: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.14-handoff-refresh applied -->'
$entry = @'
## 0.8.14 - HANDOFF.md state refresh (session close 2026-12-07)

- Header: v0.1.3/2026-11-19 -> v0.2.0/2026-12-07 (milestone 0.3.0 pending).
- P1 CLOSED (all perf evidence in PERF_BASELINE sections 4-5).
- P2 CLOSED (apply-diff not justified).
- P3 new section: 2/5 closed (hover throttle 0.8.4b, dynamic semaphore 0.8.10, GC.Collect 0.8.13b).
- Section 6: Q1 and Q4b closed; Q4a (LibraryViewModel) remains P1.5.
- Section 7: metrics refresh for 2026-12-07.
- Patch history: renamed "this session" -> "session 2026-11-17..19"; added 0.8.10-0.8.14 table.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) {
        Log "  marker already present - skipping CHANGELOG"
    } else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
} else {
    Log "  WARN: CHANGELOG.md not found - skipping"
}

Log ""
Log "=== patch $version DONE ==="
Write-Host ""
Write-Host "Next: run handoff-pack to regenerate HANDOFF_PACK.md with fresh checksums:"
Write-Host "  powershell -ExecutionPolicy Bypass -File 'D:\AI\MiniCodex\tools\handoff-pack.ps1'"