# patch_0.5.9c.ps1
# 0.5.9c - Update PATCH_FORMAT.md (R16/R17/A16/A17/A18/A19) + PATCH_TEMPLATE.ps1.
#   STEP 1: Backup docs/PATCH_FORMAT.md, tools/PATCH_TEMPLATE.ps1.
#   STEP 2: Bump PATCH_FORMAT.md header version via [char] codes (R7 demo).
#   STEP 3: Append sections 9-11 (rules, anti-patterns, tool status).
#   STEP 4: Full rewrite PATCH_TEMPLATE.ps1 (Replace-Regex-All helper).
#   STEP 5: Verify both files.
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9c STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9c'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$stamp       = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir   = Join-Path $projectRoot ('backups\' + $version + '_' + $stamp)
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')
$utf8NoBom   = [Text.UTF8Encoding]::new($false)

if (-not (Test-Path $projectRoot)) { throw "Project root not found: $projectRoot" }
New-Item -ItemType Directory -Force -Path $patchDir  | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}
function Assert([bool]$cond, [string]$msg) {
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Backup ============
Log "STEP 1: Backup"
$fmtPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'
$tplPath = Join-Path $projectRoot 'tools\PATCH_TEMPLATE.ps1'
if (-not (Test-Path -LiteralPath $fmtPath)) { throw "Not found: $fmtPath" }
if (-not (Test-Path -LiteralPath $tplPath)) { throw "Not found: $tplPath" }
foreach ($src in @($fmtPath, $tplPath)) {
    $rel = $src.Substring($projectRoot.Length).TrimStart('\','/')
    $dst = Join-Path $backupDir ($rel -replace '/', '\')
    New-Item -ItemType Directory -Force -Path (Split-Path $dst -Parent) | Out-Null
    Copy-Item -LiteralPath $src -Destination $dst -Force
    Log ("  backup: " + $rel)
}

# ============ STEP 2: Bump PATCH_FORMAT.md header (via [char] codes) ============
Log "STEP 2: Bump header version and date"

# Cyrillic word for 'Version' in PATCH_FORMAT.md header (6 chars)
# R7 demo: never put cyrillic directly in .ps1 - use [char] codes.
$cyrVersionWord = -join @(0x0412,0x0435,0x0440,0x0441,0x0438,0x044F | ForEach-Object { [char]$_ })

$fmt = [IO.File]::ReadAllText($fmtPath, $utf8NoBom)
$origFmtLen = $fmt.Length
Log ("  loaded: " + $origFmtLen + " chars")

# Split into lines, modify first 10 lines only (header)
$fmtLines = $fmt -split "`n"
$versionBumped = $false
$dateBumped = $false
for ($i = 0; $i -lt [Math]::Min(10, $fmtLines.Count); $i++) {
    $line = $fmtLines[$i]

    # Version line: try 1.0 and 1.1 -> 1.2
    foreach ($old in @('1.0', '1.1')) {
        $oldVerLine = "**" + $cyrVersionWord + ":** " + $old
        $newVerLine = "**" + $cyrVersionWord + ":** 1.2"
        if ($line.Contains($oldVerLine)) {
            $line = $line.Replace($oldVerLine, $newVerLine)
            $versionBumped = $true
            Log ("  version: " + $old + " -> 1.2")
            break
        }
    }

    # Date line: 2026-11-XX -> 2026-11-19
    if ($line -match '2026-11-\d+') {
        $line = $line -replace '2026-11-\d+', '2026-11-19'
        $dateBumped = $true
        Log "  date -> 2026-11-19"
    }

    $fmtLines[$i] = $line
}
$fmt = $fmtLines -join "`n"

if (-not $versionBumped) {
    Log "  WARN: version line not found in header (expected 1.0 or 1.1) - header not bumped"
}
if (-not $dateBumped) {
    Log "  WARN: date 2026-11-XX not found in header"
}

# ============ STEP 3: Append sections 9-11 ============
Log "STEP 3: Append sections 9-11"
$appendMark = '## 9. Rules added in v1.2'
if ($fmt.Contains($appendMark)) {
    Log "  section 9 already present - skipping"
} else {
    $addition = @'

---

## 9. Rules added in v1.2 (post fix-cascade lessons)

| # | Rule | Where checked |
|---|---|---|
| **R16** | New .ps1 tool is accepted only after: (1) applied via `accept-patch -CreateRoot` in temp folder; (2) 3+ smoke tests on real files with expected output; (3) `Get-Command $script` - every parameter has correct type (no [switch] where [string] expected); (4) every regex is word-bounded (`\b` for identifiers). | manual, before delivery |
| **R17** | If 3+ consecutive fix-patches fail to fix the same root cause - change the approach, not the pattern. Full-file rewrite (`WriteAllText`) is allowed for `tools/*.ps1` when `Replace-Exact` chains consistently miss the actual root cause. Precedent: get-context.ps1 ParameterSets bug took 6 fix-patches; full rewrite took 1. | manual, on 3rd fix |

## 10. Anti-patterns added in v1.2

| # | Anti-pattern | Symptom | Replacement |
|---|---|---|---|
| A16 | `ParameterSetName` + `Mandatory=$true` + prefix-conflicting parameter names (`-Anchor` / `-Anchors` / `-AnchorsFile`) | `Cannot convert value to SwitchParameter` on any multi-word argument; works for 3-word but fails for 4-word | Single flat `param()` block + runtime mode check (see get-context.ps1 v0.5.9b) |
| A17 | 3+ fix-patches in a row on same root cause | Token waste (6 patches to fix ParameterSets); no functional progress | Change approach: full-file rewrite (see R17). Do not attempt 4th `Replace-Exact` fix. |
| A18 | `$matches` / `$Matches` as variable name | `AddHashTableToNonHashTable` error on `+=` (collision with built-in `$Matches` hashtable set by `-match`) | Use `$symbolMatches`, `$anchorMatches`, etc. (already R14) |
| A19 | Inline `if` in parenthesized expression: `(if ($x) {"a"} else {"b"})` | `if` not recognized as cmdlet (PS 5.1 does not support inline if in expression context) | Explicit statement: `$y = ''; if ($x) { $y = 'a' } else { $y = 'b' }` |
| A20 | Cyrillic characters in a .ps1 that edits PATCH_FORMAT.md itself | accept-patch STEP 3c blocks: "N non-ASCII chars" | Use `[char]` codes (`-join @(0x0412,... | % {[char]$_})`) or XML entities |

## 11. Tool status (v1.2)

| Tool | Purpose | Status |
|---|---|---|
| `tools/accept-patch.ps1` | Clipboard runner + 10 validation checks | ready |
| `tools/PATCH_TEMPLATE.ps1` | Patch skeleton + `Replace-Exact` + `Replace-Regex-All`/`-Once` | ready |
| `tools/handoff-pack.ps1` | Session start pack (A5) | ready |
| `tools/get-context.ps1` | Fragment retrieval (A2) - Exact / Symbol / Probe modes | ready |
| `tools/Test-Patch.ps1` | Extended linter (R4-R6, R13, R16) | P1 |
| `tools/apply-diff.ps1` | Diff-first patches (C2) | P1 |
| `tools/build-watch.ps1` | Build cache watcher (C4) | P2 |
| `tools/metrics.ps1` | Session metrics | P2 |
'@
    [IO.File]::AppendAllText($fmtPath, $addition, $utf8NoBom)
    Log "  appended sections 9-11"
}

# Write updated header back
[IO.File]::WriteAllText($fmtPath, $fmt, $utf8NoBom)
Log ("  wrote PATCH_FORMAT.md: " + (Get-Item -LiteralPath $fmtPath).Length + " bytes")

# ============ STEP 4: Full rewrite PATCH_TEMPLATE.ps1 ============
Log "STEP 4: Rewrite PATCH_TEMPLATE.ps1"

$tpl = [IO.File]::ReadAllText($tplPath, $utf8NoBom)
if (-not $tpl.Contains('function Replace-Exact')) {
    throw "PATCH_TEMPLATE.ps1 is not the expected version (no 'function Replace-Exact')"
}

$newTpl = @'
# patch_{version}.ps1
# {version} - {one-line title}
#   STEP 1: Backup.
#   STEP 2: {step}
#   STEP N: {step}
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\patches\{version}\patch_{version}.ps1"
# Or via accept-patch runner:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"
#
# Helper naming (R13): function names must be >=4 chars, must not collide with
# built-in PS 5.1 aliases (h=Get-History, w=Where-Object, r=Invoke-History, ...).
# Use: Log, Assert, Replace-Exact, Replace-Regex-All, Replace-Regex-Once, Step.

Write-Host "=== MiniCodex patch {version} STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '{version}'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$stamp       = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupDir   = Join-Path $projectRoot ('backups\' + $version + '_' + $stamp)
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')
$utf8NoBom   = [Text.UTF8Encoding]::new($false)

if (-not (Test-Path $projectRoot)) { throw "Project root not found: $projectRoot" }
New-Item -ItemType Directory -Force -Path $patchDir  | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}
function Step([string]$msg) {
    Log ("STEP: " + $msg)
}
function Assert([bool]$cond, [string]$msg) {
    if (-not $cond) { throw ("ASSERT FAILED: " + $msg) }
}

# Replace-Exact: exactly one occurrence, else fail. Use for C#/XAML anchors.
function Replace-Exact([string]$content, [string]$old, [string]$new, [string]$tag) {
    $oldN     = $old     -replace "`r?`n", "`n"
    $newN     = $new     -replace "`r?`n", "`n"
    $contentN = $content -replace "`r?`n", "`n"
    $cnt = [regex]::Matches($contentN, [regex]::Escape($oldN)).Count
    Assert ($cnt -eq 1) ("anchor '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-exact OK: " + $tag)
    return (($contentN.Replace($oldN, $newN)) -replace "`n", "`r`n")
}

# Replace-Regex-All: expect exactly N matches (N >= 1), replace all.
# Use for identifier renames where count is known. Guards against over-match.
function Replace-Regex-All([string]$content, [string]$pattern, [string]$replacement, [int]$expectedCount, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -eq $expectedCount) ("regex '" + $tag + "' matched " + $cnt + " times (expected " + $expectedCount + ")")
    Log ("  replace-regex-all OK: " + $tag + " (" + $cnt + ")")
    return [regex]::Replace($content, $pattern, $replacement)
}

# Replace-Regex-Once: expect exactly 1 match, replace 1.
function Replace-Regex-Once([string]$content, [string]$pattern, [string]$replacement, [string]$tag) {
    $cnt = [regex]::Matches($content, $pattern).Count
    Assert ($cnt -eq 1) ("regex '" + $tag + "' matched " + $cnt + " times (expected 1)")
    Log ("  replace-regex-once OK: " + $tag)
    return [regex]::Replace($content, $pattern, $replacement)
}

Log ("=== MiniCodex patch " + $version + " ===")

# ============ STEP 1: Backup ============
Step "1: Backup"
foreach ($rel in @()) {
    if (-not $rel) { continue }
    $src = Join-Path $projectRoot ($rel -replace '/', '\')
    if (Test-Path -LiteralPath $src) {
        $dst = Join-Path $backupDir ($rel -replace '/', '\')
        New-Item -ItemType Directory -Force -Path (Split-Path $dst -Parent) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Log ("  backup: " + $rel)
    }
}

# ============ STEP 2..N: Work ============
Step "2: Work"
# Example (replace with actual changes):
# $path = Join-Path $projectRoot 'src\MiniCodex.App\SomeFile.cs'
# $c = [IO.File]::ReadAllText($path, $utf8NoBom)
# $c = Replace-Exact $c 'old exact block' 'new exact block' 'some-anchor'
# [IO.File]::WriteAllText($path, $c, $utf8NoBom)

# ============ Final: CHANGELOG ============
Step "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    $marker = "<!-- patch " + $version + " applied -->"
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - {title}`r`n`r`n- {detail}`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
} else {
    Log "  CHANGELOG.md not found - marker not appended"
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green
'@

# Parse-check new template
$parseTokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseInput($newTpl, [ref]$parseTokens, [ref]$parseErrors)
$errCount = 0
if ($parseErrors) { $errCount = $parseErrors.Count }
Assert ($errCount -eq 0) ("new template has " + $errCount + " parse errors")
Log "  new template parses OK"

[IO.File]::WriteAllText($tplPath, $newTpl, $utf8NoBom)
Log ("  wrote PATCH_TEMPLATE.ps1: " + (Get-Item -LiteralPath $tplPath).Length + " bytes")

# ============ STEP 5: Verify ============
Log "STEP 5: Verify"
$fmtV = [IO.File]::ReadAllText($fmtPath, $utf8NoBom)
Assert ($fmtV.Contains('## 9. Rules added in v1.2'))                 "verify: PATCH_FORMAT.md missing section 9"
Assert ($fmtV.Contains('## 10. Anti-patterns added in v1.2'))        "verify: PATCH_FORMAT.md missing section 10"
Assert ($fmtV.Contains('## 11. Tool status (v1.2)'))                 "verify: PATCH_FORMAT.md missing section 11"
Assert ($fmtV.Contains('**R16**'))                                   "verify: PATCH_FORMAT.md missing R16"
Assert ($fmtV.Contains('**R17**'))                                   "verify: PATCH_FORMAT.md missing R17"
Assert ($fmtV.Contains('A16'))                                       "verify: PATCH_FORMAT.md missing A16"
Assert ($fmtV.Contains('A17'))                                       "verify: PATCH_FORMAT.md missing A17"
Assert ($fmtV.Contains('A18'))                                       "verify: PATCH_FORMAT.md missing A18"
Assert ($fmtV.Contains('A19'))                                       "verify: PATCH_FORMAT.md missing A19"
Assert ($fmtV.Contains('A20'))                                       "verify: PATCH_FORMAT.md missing A20"
Log "  PATCH_FORMAT.md OK (sections 9-11, R16-R17, A16-A20)"

$tplV = [IO.File]::ReadAllText($tplPath, $utf8NoBom)
Assert ($tplV.Contains('function Replace-Regex-All'))                 "verify: PATCH_TEMPLATE.ps1 missing Replace-Regex-All"
Assert ($tplV.Contains('function Replace-Regex-Once'))                "verify: PATCH_TEMPLATE.ps1 missing Replace-Regex-Once"
Assert ($tplV.Contains('function Replace-Exact'))                     "verify: PATCH_TEMPLATE.ps1 missing Replace-Exact"
Assert ($tplV.Contains('function Step'))                              "verify: PATCH_TEMPLATE.ps1 missing Step helper"
Assert (-not ($tplV -match 'function H\('))                           "verify: PATCH_TEMPLATE.ps1 still has H() (alias conflict)"
Log "  PATCH_TEMPLATE.ps1 OK (4 helpers, no H)"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - PATCH_FORMAT v1.2 + PATCH_TEMPLATE rewrite" + "`r`n`r`n- PATCH_FORMAT.md: header bumped to 1.2 via [char] codes (R7)." + "`r`n- Added R16 (smoke-test before delivery), R17 (change approach on 3rd fix)." + "`r`n- Added A16 (ParameterSets+Mandatory+prefix), A17 (3+ fix-patches), A18 ($Matches collision), A19 (inline if), A20 (cyrillic in PATCH_FORMAT edit)." + "`r`n- Section 11: tool status snapshot." + "`r`n- PATCH_TEMPLATE.ps1: full rewrite with Replace-Exact, Replace-Regex-All, Replace-Regex-Once, Step." + "`r`n- Removed H() (alias conflict)." + "`r`n- Self-demonstrating: first v0.5.9c attempt had 18 non-ASCII chars, blocked by accept-patch R7. Fixed via [char] codes." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green