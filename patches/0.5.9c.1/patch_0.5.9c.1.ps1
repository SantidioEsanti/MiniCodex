# patch_0.5.9c.1.ps1
# 0.5.9c.1 - Fix PATCH_FORMAT.md sections 9-11 (0.5.9c lost append to WriteAllText).
#   STEP 1: Backup docs/PATCH_FORMAT.md.
#   STEP 2: Read file, verify header version (already 1.2 or bump).
#   STEP 3: Append sections 9-11 IN MEMORY, write ONCE (no AppendAllText).
#   STEP 4: Verify PATCH_TEMPLATE.ps1 (already updated by 0.5.9c).
#   STEP 5: Verify both files.
#   Final: CHANGELOG marker, summary.
# ASCII-only. Run via:
#   powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"

Write-Host "=== MiniCodex patch 0.5.9c.1 STARTING ===" -ForegroundColor Cyan

$ErrorActionPreference = 'Stop'
$version     = '0.5.9c.1'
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
$rel = $fmtPath.Substring($projectRoot.Length).TrimStart('\','/')
$dst = Join-Path $backupDir ($rel -replace '/', '\')
New-Item -ItemType Directory -Force -Path (Split-Path $dst -Parent) | Out-Null
Copy-Item -LiteralPath $fmtPath -Destination $dst -Force
Log "  backup: docs/PATCH_FORMAT.md"

$fmt = [IO.File]::ReadAllText($fmtPath, $utf8NoBom)
$origFmtLen = $fmt.Length
Log ("  loaded PATCH_FORMAT.md: " + $origFmtLen + " chars")

# ============ STEP 2: Header check (idempotent) ============
Log "STEP 2: Header version check"
$cyrVersionWord = -join @(0x0412,0x0435,0x0440,0x0441,0x0438,0x044F | ForEach-Object { [char]$_ })
$version12Line = "**" + $cyrVersionWord + ":** 1.2"

if ($fmt.Contains($version12Line)) {
    Log "  header already 1.2 - skipping bump"
} else {
    # bump 1.0 or 1.1 -> 1.2
    $bumped = $false
    foreach ($oldVer in @('1.0','1.1')) {
        $oldLine = "**" + $cyrVersionWord + ":** " + $oldVer
        if ($fmt.Contains($oldLine)) {
            $fmt = $fmt.Replace($oldLine, $version12Line)
            $bumped = $true
            Log ("  header: " + $oldVer + " -> 1.2")
            break
        }
    }
    if (-not $bumped) { Log "  WARN: header version line not 1.0/1.1/1.2 - not bumped" }
}

# date 2026-11-19 (idempotent)
if ($fmt -match '2026-11-19') {
    Log "  date already 2026-11-19 - skipping"
} else {
    $fmt = $fmt -replace '2026-11-\d+', '2026-11-19'
    Log "  date -> 2026-11-19"
}

# ============ STEP 3: Append sections 9-11 IN MEMORY, write ONCE ============
Log "STEP 3: Append sections 9-11 (in-memory, single write)"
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
| A16 | `ParameterSetName` + `Mandatory=$true` + prefix-conflicting parameter names (`-Anchor` / `-Anchors` / `-AnchorsFile`) | `Cannot convert value to SwitchParameter` on any multi-word argument | Single flat `param()` block + runtime mode check (see get-context.ps1 v0.5.9b) |
| A17 | 3+ fix-patches in a row on same root cause | Token waste; no functional progress | Change approach: full-file rewrite (see R17) |
| A18 | `$matches` / `$Matches` as variable name | `AddHashTableToNonHashTable` error on `+=` (collision with built-in `$Matches`) | Use `$symbolMatches`, `$anchorMatches`, etc. (R14) |
| A19 | Inline `if` in parenthesized expression: `(if ($x) {"a"} else {"b"})` | `if` not recognized as cmdlet | Explicit statement: `$y = ''; if ($x) { $y = 'a' } else { $y = 'b' }` |
| A20 | Cyrillic characters in a .ps1 that edits PATCH_FORMAT.md | accept-patch STEP 3c blocks: "N non-ASCII chars" | Use `[char]` codes or XML entities |
| A21 | `AppendAllText(path, x)` followed by `WriteAllText(path, oldContent)` on the same file | Append is silently lost (WriteAllText overwrites with stale in-memory copy) | Read once, modify in memory (`$fmt = $fmt + $addition`), single `WriteAllText` |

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
    $fmt = $fmt + $addition
    Log "  sections 9-11 appended in-memory (" + $addition.Length + " chars)"
}

# Single write - eliminates A21
[IO.File]::WriteAllText($fmtPath, $fmt, $utf8NoBom)
Log ("  wrote PATCH_FORMAT.md: " + (Get-Item -LiteralPath $fmtPath).Length + " bytes (single WriteAllText)")

# ============ STEP 4: Verify PATCH_TEMPLATE.ps1 (should be ready from 0.5.9c) ============
Log "STEP 4: Verify PATCH_TEMPLATE.ps1 (from 0.5.9c)"
$tplV = [IO.File]::ReadAllText($tplPath, $utf8NoBom)
Assert ($tplV.Contains('function Replace-Regex-All'))   "PATCH_TEMPLATE.ps1 missing Replace-Regex-All (0.5.9c not applied?)"
Assert ($tplV.Contains('function Replace-Regex-Once'))  "PATCH_TEMPLATE.ps1 missing Replace-Regex-Once"
Assert ($tplV.Contains('function Replace-Exact'))       "PATCH_TEMPLATE.ps1 missing Replace-Exact"
Assert ($tplV.Contains('function Step'))                "PATCH_TEMPLATE.ps1 missing Step helper"
Assert (-not ($tplV -match 'function H\('))             "PATCH_TEMPLATE.ps1 still has H()"
Log "  PATCH_TEMPLATE.ps1 OK (4 helpers, no H)"

# ============ STEP 5: Verify PATCH_FORMAT.md ============
Log "STEP 5: Verify PATCH_FORMAT.md"
$fmtV = [IO.File]::ReadAllText($fmtPath, $utf8NoBom)
Assert ($fmtV.Contains('## 9. Rules added in v1.2'))            "missing section 9"
Assert ($fmtV.Contains('## 10. Anti-patterns added in v1.2'))   "missing section 10"
Assert ($fmtV.Contains('## 11. Tool status (v1.2)'))            "missing section 11"
Assert ($fmtV.Contains('**R16**'))                              "missing R16"
Assert ($fmtV.Contains('**R17**'))                              "missing R17"
Assert ($fmtV.Contains('A16'))                                  "missing A16"
Assert ($fmtV.Contains('A17'))                                  "missing A17"
Assert ($fmtV.Contains('A18'))                                  "missing A18"
Assert ($fmtV.Contains('A19'))                                  "missing A19"
Assert ($fmtV.Contains('A20'))                                  "missing A20"
Assert ($fmtV.Contains('A21'))                                  "missing A21"
Assert ($fmtV.Contains($version12Line))                         "header version not 1.2"
Assert ($fmtV -match '2026-11-19')                              "date not 2026-11-19"
Log "  PATCH_FORMAT.md OK (v1.2, sections 9-11, R16-R17, A16-A21)"

# ============ Final: CHANGELOG ============
Log "Final: CHANGELOG"
$clPath = Join-Path $projectRoot 'CHANGELOG.md'
$marker = "<!-- patch " + $version + " applied -->"
if (Test-Path -LiteralPath $clPath) {
    $cl = [IO.File]::ReadAllText($clPath, $utf8NoBom)
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG marker already present - skipping"
    } else {
        $entry = "`r`n## " + $version + " - PATCH_FORMAT v1.2 fix" + "`r`n`r`n- Fix A21: 0.5.9c lost append (AppendAllText followed by WriteAllText with stale in-memory copy)." + "`r`n- PATCH_FORMAT.md: header 1.2 + date 2026-11-19; sections 9-11 applied via single WriteAllText." + "`r`n- Added R16 (smoke-test before delivery), R17 (change approach on 3rd fix)." + "`r`n- Added A16-A21 (ParameterSets+Mandatory+prefix, 3+ fix-patches, $Matches collision, inline if, cyrillic in PATCH_FORMAT edit, AppendAllText+WriteAllText race)." + "`r`n- PATCH_TEMPLATE.ps1: confirmed 4 helpers (from 0.5.9c)." + "`r`n" + $marker + "`r`n"
        [IO.File]::AppendAllText($clPath, $entry, $utf8NoBom)
        Log "  CHANGELOG appended"
    }
}

Log ("=== Patch " + $version + " applied ===")
Log ("Backup: " + $backupDir)
Write-Host ""
Write-Host ("Done. Backup: " + $backupDir) -ForegroundColor Green