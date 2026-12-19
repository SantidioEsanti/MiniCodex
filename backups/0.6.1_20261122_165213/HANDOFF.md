# HANDOFF - MiniCodex v0.1.3

Date: 2026-11-19
Project version: 0.1.3
Status: 60/60 tests, 0 warnings, 0 errors
Companion doc: docs/PATCH_FORMAT.md v1.2 (patch rules)

---

## 1. Project context (brief)

MiniCodex is a portable 3D-model manager for 3D printing (Windows x64, .NET 8 + Avalonia 11.2.3 + SQLite + SkiaSharp). ~11K lines C#, ~3K XAML. 60 xUnit tests. UI languages: RU + EN via lang/{en,ru}.json.

Structure:
- src/MiniCodex.App/      - Avalonia UI (ViewModels, Views)
- src/MiniCodex.Core/     - business logic (Models, Repositories, Services, Logging)
- src/MiniCodex.Data/     - SQLite (Migrations, Repositories)
- src/MiniCodex.Render/   - 3D + images (Assimp, SkiaSharp)
- src/MiniCodex.Tests/    - xUnit

---

## 2. What was done in session 2026-11-17..19

Goal: build infrastructure for faster patch-driven development (lower fix-rate, lower wall-clock time).

Tools delivered (5):

| Tool | Purpose | Status |
|---|---|---|
| tools/accept-patch.ps1 | Clipboard runner: 10 validation checks, backup, run, tail to clipboard | ready |
| docs/PATCH_FORMAT.md | Rules R1-R17, anti-patterns A1-A22 | v1.2 |
| tools/PATCH_TEMPLATE.ps1 | Patch skeleton + Replace-Exact, Replace-Regex-All, Replace-Regex-Once, Step | ready |
| tools/handoff-pack.ps1 | Session-start pack (MAP + symbols + diff + recent patches) | ready |
| tools/get-context.ps1 | Fragment retrieval: -Exact / -Symbol / -Probe | ready |

Metrics:

| Metric | Before | After |
|---|---|---|
| Tokens per session start | 150-200K | 19K (-90%) |
| Tokens per fragment read | 20-40K | 2-4K (-90%) |
| Manual steps per patch | 6 | 2 (-67%) |
| Validations before write | 0 | 10 |
| Backup | manual | automatic |
| Tail to clipboard | manual | automatic |

Session fix-rate: 7/9 (78%). High because tools were first-written-and-first-run in this session. Precedent R17: 6 fix-patches on get-context.ps1 ParameterSets bug -> full-file rewrite (1 patch).

---

## 3. Key lessons (for next session)

### R16 - Smoke tests before delivering a tool

A new .ps1 tool is accepted only after:
1. Applied via accept-patch -CreateRoot in a temp folder.
2. 3+ smoke tests on real files with expected output.
3. Get-Command $script - every parameter has correct type.
4. Every regex is word-bounded (\b for identifiers).

### R17 - 3+ fixes in a row -> change approach

If 3+ consecutive fix-patches do not fix the root cause, do a full-file rewrite (WriteAllText), not a 4th Replace-Exact. Precedent: get-context.ps1 - 6 fixes failed, full rewrite succeeded.

### A21 - AppendAllText + WriteAllText race

AppendAllText(path, x) followed by WriteAllText(path, staleContent) loses the append. Correct: content = content + addition in memory, then a single WriteAllText.

### A22 - Copy-paste from markdown block in chat

Markdown fences in chat copy-paste with escapes (\#, \*\*, \|) into the file. Nested fences (```powershell inside ```markdown) break the outer block. For documentation use a single ```text block with 4-space indented code, no nested fences.

---

## 4. How to start the next session

Step 1. AI reads:
- docs/context/HANDOFF_PACK.md   (project map, API, recent patches, TODOs, checksums)
- docs/HANDOFF.md                (this file - state, what was done)
- docs/PATCH_FORMAT.md v1.2      (patch rules)
- docs/context/symbols.json      (machine-readable manifest)

Step 2. AI fetches fragments on demand via get-context.ps1. Example commands:

    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Symbol 'MethodName'
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Exact 'public class Foo' -Before 5 -After 20
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Probe -AnchorsPipe 'anchor1|anchor2'

Step 3. AI writes a patch using tools/PATCH_TEMPLATE.ps1. AI runs tools/Test-Patch.ps1 -Path patches/{version}/patch_{version}.ps1 -- on FAIL, fix locally and do not send; on WARN, judge. Then sends to the user. User: Ctrl+C -> accept-patch -> y -> Ctrl+V.

Step 4. End of session - regenerate pack:

    powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\handoff-pack.ps1"

---

## 5. Next steps (priorities)

### P1 - tools that unblock workflow

| Tool | What it gives | Estimate |
|---|---|---|
| tools/Test-Patch.ps1 | Linter for R4-R6, R13, R16 (patch structure, required helpers, post-write verify) | ~150 lines |
| tools/apply-diff.ps1 | Diff-first patches: AI sends diff instead of .ps1 -> -60% tokens on write | ~200 lines |

### P2 - optional

| Tool | What it gives |
|---|---|
| tools/build-watch.ps1 | dotnet watch build in background -> zero build wait |
| tools/metrics.ps1 | Session metrics from patch logs |

### Cleanup (next session)

- Check .gitignore: backups/, dist/, data/, *.log - not committed; patches/, docs/context/ - committed.
- Delete patches/0.5.9a.2, 0.5.9a.2.1, 0.5.9a.2.2 (failed attempts) - or keep as history (recommended: keep, this is R17 precedent).
- Temp files: C:\Temp\mcx-test (if left over).

---

## 6. Open questions

1. apply-diff.ps1 vs .ps1 patches. Diff-first is faster but harder for logic (backup, conditions). Pilot on one feature will decide.
2. Test-Patch.ps1 - what to check? Minimum: R4 (helpers), R5 (STEP structure), R6 (backup only modified files), R10 (CHANGELOG marker). Roslyn analyzer is for C#, not for .ps1.
3. Git. Not yet. backups/ works. Git - optional, P2.
4. Modularization of LibraryViewModel.cs (1184 lines). B1 (soft limit 300) is a rule, not a project. On next touch, extract to LibraryViewModel.Tags.cs (partial). Not now.

---

## 7. Next session metrics (target)

| Metric | Now | Target |
|---|---|---|
| Fix-rate | 78% (pilot) | <=20% |
| Tokens per session start | 19K | <=15K |
| Manual steps per patch | 2 | 2 |
| AI time per patch | ~5 min | ~3 min |
| Tools broken | - | 0 (R16) |

---

End of document. Next session: read HANDOFF_PACK.md, PATCH_FORMAT.md, this file. Start with P1 prioritization.

---

## Patch history reference (this session)

| Patch | Result |
|---|---|
| 0.5.9a | get-context.ps1: Fix $matches, -AnchorsPipe, near-miss hints |
| 0.5.9a.1 | get-context.ps1: inline if, defensive Probe |
| 0.5.9a.2 | FAILED (backslash-dollar in double-quoted string, psn-check) |
| 0.5.9a.2.1 | FAILED (replace-once instead of replace-all, psn-attr = 3) |
| 0.5.9a.2.2 | FAILED (doc-param-header matched 3 times, no word boundary) |
| 0.5.9a.2.3 | FAILED (psn-attr replaced only 1 of 3) |
| 0.5.9b | SUCCESS: full atomic rewrite of get-context.ps1 (R17 applied) |
| 0.5.9c | get-context.ps1 done; PATCH_TEMPLATE.ps1 rewritten; PATCH_FORMAT.md header 1.2. FAILED: append lost by WriteAllText (A21) |
| 0.5.9c.1 | SUCCESS: PATCH_FORMAT.md sections 9-11 via single WriteAllText |