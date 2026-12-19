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

**STATUS 2026-11-23:** CLOSED as "not justified for current scale". See section 4 status update.

### 2.2 Test-Patch extensions (v4+)

- R16 word-bounds heuristic: WARN if regex pattern matches identifier
  without \b. Known false positives on $ anchors.
- R5a inline `if (...) { Log 'STEP N' }`: currently not parsed.
  Rare pattern, skip unless encountered twice.
- post-write window: 2000 chars is arbitrary. Consider configurable.
- R13 deny-list: PS 5.1 aliases gal/gci/gps/gcm are 3 chars.
  Deny-list would catch them; current threshold=3 allows them.
  Manual review is the current mitigation.
- R19: build with explicit .csproj (0.7.0a.1 precedent, MSB1003). Test-Patch extension: WARN if `dotnet build` has no .csproj/.sln argument.
- R20: verify member moves via definition-anchored regex, not bare names (0.7.0a STEP 7 precedent). Test-Patch extension: WARN if any `-notmatch` pattern is a bare identifier without `^\s+(private|public|internal|protected)` anchor.
- R21: read ACTUAL line ranges before Remove-Block (0.7.0c-d mismatch precedent). Cannot be automated; manual rule.
- R22: build target MUST be App.csproj (full UI + transitive Core/Data/Render), NOT Tests.csproj (references only Core/Data/Render). Test-Patch extension: WARN if build target ends with `.Tests.csproj`.
- Note on nameof: `nameof(X)` requires X in scope (CS0103 if missing). Compiler catches; no separate audit needed. Earlier plan for a nameof-audit was based on incorrect assumption (nameof is "silent"); that audit was overly strict and caused 0.7.0g.1 false FAIL. Do not re-implement.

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

Historical fix-rate with Test-Patch: 2/5 (tools themselves) and 2/8 (ModelCardPageViewModel modularization 0.7.0a-g, both at start). After R18/R19/R20/R21: 0/6 on stable patches. Effect now proven on real project work.

**Test-Patch status: READY, MVP v3.** Extensions R19/R20 pending (see 2.2).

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

### Status 2026-11-23 (post modularization)

Evaluated after ModelCardPageViewModel modularization (0.7.0a-g, one major project iteration):

- Fix-rate: 2/8 patches overall, **0/6 on stable patches (0.7.0b-f)**. Trigger ">30% on 3 patches" NOT fired.
- Tokens/patch: patches 0.7.0b-f ~6-8K each, within normal. Trigger ">10K on 3 patches" NOT fired.
- Boilerplate errors: 2 (0.7.0a cwd, 0.7.0a.1 build). Fixed by PATCH_FORMAT R18/R19/R20/R21. 0 repeats in 5 subsequent patches. Not a systematic pattern.

**Conclusion:** apply-diff **closed as "not justified"**. Boilerplate is now covered by PATCH_FORMAT rules, not a new tool. Re-evaluate only if a NEW pattern of errors emerges.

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