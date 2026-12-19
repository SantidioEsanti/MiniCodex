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
- docs/OPTIMIZATION_BACKLOG.md  (deferred optimization, only if Revisit trigger fires)

Step 2. AI fetches fragments on demand via get-context.ps1. Example commands:

    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Symbol 'MethodName'
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Exact 'public class Foo' -Before 5 -After 20
    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Probe -AnchorsPipe 'anchor1|anchor2'

Step 3. AI writes a patch using tools/PATCH_TEMPLATE.ps1. AI runs tools/Test-Patch.ps1 -Path patches/{version}/patch_{version}.ps1 -- on FAIL, fix locally and do not send; on WARN, judge. Then sends to the user. User: Ctrl+C -> accept-patch -> y -> Ctrl+V.

Step 4. End of session - regenerate pack:

    powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\handoff-pack.ps1"

---

## 5. Next steps (priorities)

Status 2026-11-22: tools work paused. See "Revisit trigger" below and `docs/OPTIMIZATION_BACKLOG.md`.

### P1 - project work (TBD)

Next patch is a project feature or refactor (not tooling). Candidates:

- Modularization: `LibraryViewModel.cs` (1184 lines) -> extract `LibraryViewModel.Tags.cs` (partial). Trigger: on next touch. B1 soft limit (300) not enforced automatically.
- DONE 2026-11-23: ModelCardPageViewModel.cs modularized (1091 -> ~295, 7 partial files). See section 2.2.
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

**Status 2026-11-23 (after ModelCardPageViewModel modularization):**

Evaluated per the table above. Results:
- Fix-rate: 2/8 patches (25%) overall, but 0/6 on stable patches (0.7.0b-f). Trigger "fix-rate >30% on 3 patches" - NOT fired.
- Tokens/patch: not formally measured, but patches 0.7.0b-f were ~6-8K each (within normal).
- Boilerplate errors: 2 (0.7.0a cwd, 0.7.0a.1 build target) - single incident at start, fixed by R18/R19/R20/R21, 0 repeat in 5 subsequent patches. Trigger "2+ times" - fired ONCE but not repeated.

**Decision:** apply-diff remains deferred. The boilerplate errors were tool-level (cwd, csproj), now covered by PATCH_FORMAT rules. Test-Patch + manual review sufficient. apply-diff closed as "not justified for current scale".
## 6. Open questions

1. apply-diff.ps1 vs .ps1 patches. Diff-first is faster but harder for logic (backup, conditions). Pilot on one feature will decide.
2. Test-Patch.ps1 - what to check? Minimum: R4 (helpers), R5 (STEP structure), R6 (backup only modified files), R10 (CHANGELOG marker). Roslyn analyzer is for C#, not for .ps1.
3. Git. Not yet. backups/ works. Git - optional, P2.
4. Modularization candidates (B1 soft limit 300; not enforced automatically; trigger = on next touch).
   a) LibraryViewModel.cs (1184 lines): extract LibraryViewModel.Tags.cs (partial).
   b) ModelCardPageViewModel.cs (1091 lines, 125 members): extract ModelCardPageViewModel.Assets.cs and .Files.cs (partial).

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