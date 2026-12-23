# PATCH_FORMAT — единый формат патчей MiniCodex

**Версия:** 1.2
**Дата:** 2026-11-19
**Статус:** обязательный к соблюдению. Проверяется автоматически в `tools/accept-patch.ps1` (10 проверок) и вручную на review (5 правил).

---

## 1. Зачем это

Три поколения методологии (v0.1.0 → v0.1.2 → v0.1.3) показали: **дрейф формата — прямая причина ошибок**. `$Version` vs `$version`, `patch.log` vs `patch_{version}.log`, три разных баннера, отсутствующие CHANGELOG-маркеры в фиксах — каждый такой случай стоил итерации. Этот документ фиксирует то, что уже работает, а не изобретает новое.

---

## 2. 13 правил

| # | Правило | Где проверяется |
|---|---|---|
| **R1** | Header: первая строка `# patch_{version}.ps1 - <одна строка>`. Баннер `Write-Host "=== MiniCodex patch {version} STARTING ==="` — первая исполняемая строка. | `accept-patch` STEP 3g (warn) |
| **R2** | Переменные: `$version` (lowercase!), `$projectRoot`, `$patchDir`, `$backupDir`, `$logPath` — в шапке. | `accept-patch` STEP 3a |
| **R3** | `$ErrorActionPreference = 'Stop'` — обязательно. | `accept-patch` STEP 3b |
| **R4** | Хелперы `Log`, `Assert`, `Replace-Exact` определены в скрипте. | вручную |
| **R5** | STEP-структура: `STEP 1` = Backup (первым!), `STEP 2..N` = work, `Final` = CHANGELOG + summary. | вручную |
| **R6** | Бэкапятся только файлы, которые патч **изменит**. Read-only не бэкапятся. | вручную |
| **R7** | `.ps1` — ASCII-only. Русский текст — через `[char]`-коды или `\uXXXX` + `MatchEvaluator`. | `accept-patch` STEP 3c |
| **R8** | Запрещено: ``` ``` ``` внутри `.ps1`; `\"` в double-quoted строках (только `@'...'@`); `String.Split` для подсчёта (только `[regex]::Matches` + `[regex]::Escape`); regex по XAML/JSON; here-strings >100 строк; here-string closers с отступом. | `accept-patch` STEP 3d, 3e |
| **R9** | Лог: `Log()` пишет в консоль + `patch_{version}.log` (UTF-8, append). **`patch.log` больше не используется.** | `accept-patch` STEP 12a |
| **R10** | CHANGELOG: маркер `<!-- patch {version} applied -->` в конце. Safety-net в `accept-patch` допишет, если забыли, но патч не должен на это рассчитывать. | `accept-patch` STEP 5, 11b |
| **R11** | Путь: `patches/{version}/patch_{version}.ps1`. Лог: `patches/{version}/patch_{version}.log`. Мета: `patches/{version}/patch_{version}.meta.json`. | `accept-patch` STEP 4 |
| **R12** | Версия: `MAJOR.MINOR.PATCH` + суффикс. `a/b/c` — шаги плана (backend → VM → XAML). `.1/.2` — фиксы предыдущего патча. Без буквы — релиз. | `accept-patch` STEP 3a (формат) |
| **R13** | Имена функций в патче — **минимум 4 символа**. Гарантирует отсутствие конфликта с built-in alias PS 5.1 (все они ≤3 символа: `h`, `w`, `r`, `ls`, `gc`, `sc`, `si`, `sl`, `gal`, `gci`, и т.д.). Рекомендуется префикс `Log-` / `Test-` / `Assert-` / `Get-` / `Step`. | вручную; `Test-Patch.ps1` позже |

---

## 3. Обязательный шаблон патча

См. `tools/PATCH_TEMPLATE.ps1`. Минимальный скелет, который проходит все 10 проверок `accept-patch`. Копируется как стартовая точка, заменяются `{version}`, `{title}`, `{steps}`.

---

## 4. Таблица антипаттернов

Из документов 2 (§1.4) и 3 (§7). Каждый — реальный инцидент.

| # | Антипаттерн | Симптом | Замена |
|---|---|---|---|
| A1 | `.Split($old)` для подсчёта | «Anchor ambiguous (14782 occurrences)» | `[regex]::Matches($c, [regex]::Escape($old)).Count` |
| A2 | `-replace "….*?…"` по XAML | `AVLN3000` (битый XML) | `Replace-Exact` с полным блоком |
| A3 | Regex по JSON | Попадание в первый `"Delete"` (блок `Common`) — сломанный JSON | Построчный state machine по `$line.Trim()` |
| A4 | `IsDefault` / `IsCancel` на кнопках с `TextBox` | Enter/Esc не работают при фокусе в поле | `<Panel.KeyBindings>` на root |
| A5 | `HorizontalContentAlignment` на `TreeViewItem` | `AVLN2000` | `Style Selector="TreeViewItem /template/ ContentPresenter#PART_HeaderPresenter"` |
| A6 | `StackPanel.Padding` | `AVLN2000` | `Padding` на родительском `Border` / `Decorator` |
| A7 | Кириллица прямо в `.ps1` без BOM | «Missing }» / «Try without Catch» (PS 5.1 читает как CP1251) | `[char]`-коды или BOM-prepend |
| A8 | `DragOver=` / `Drop=` без `DragDrop.` | `AVLN2000` | `DragDrop.DragOver=` (attached event) |
| A9 | `String.Replace` без проверки count | Тихая порча файла (0 или 2+ вхождений) | `Replace-Exact` с `cnt -eq 1` |
| A10 | `Remove-Item` в пайпе (PS 5.1) | Зависание без вывода | `foreach ($f in $files) { Remove-Item -LiteralPath $f.FullName }` |
| A11 | Here-string closer с отступом | Бессмысленные ошибки парсера | `'@` / `"@` строго в колонке 0 |
| A12 | `ConvertTo-Json` для правки lang-файлов | Переставляет ключи (PS 5.1), огромный diff | Line-based вставка с `\uXXXX` + `MatchEvaluator` |
| A13 | Односимвольные имена функций (`H`, `W`, `R`) | Конфликт с built-in alias (`Get-History`, `Where-Object`, `Invoke-History`) | Имена ≥4 символа (R13) |

---

## 5. Примеры хороших патчей

| Патч | Чему учит |
|---|---|
| `0.5.2a` | Backend-патч с pre-flight (проверка «патч ещё не применён») |
| `0.5.3b.4` | `Panel.KeyBindings` для Enter/Esc (A4) |
| `0.5.3c.2` | Line-based JSON insertion (A3, A12) |

---

## 6. Workflow

1. AI пишет `.ps1` по шаблону.
2. Пользователь: `Ctrl+C` из чата.
3. `powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"`
4. `accept-patch` валидирует (10 проверок), показывает preview, спрашивает `[y/N]`.
5. На `y` — записывает, запускает, копирует хвост лога в буфер.
6. Пользователь: `Ctrl+V` в чат — AI видит результат.

При ошибке валидации — ничего не пишется, ничего не запускается. При ошибке патча — `accept-patch` печатает команду восстановления из бэкапа, **не откатывает автоматически** (правило: ручной откат надёжнее).

---

## 7. Инструменты

| Инструмент | Назначение | Статус |
|---|---|---|
| `tools/accept-patch.ps1` | Clipboard runner + 10 проверок | ✅ готов |
| `tools/PATCH_TEMPLATE.ps1` | Скелет патча | ✅ готов |
| `tools/handoff-pack.ps1` | Пакет для старта сессии (A5) | ✅ готов |
| `tools/get-context.ps1` | Fragment retrieval (A2) | ✅ готов |
| `tools/Test-Patch.ps1` | Расширенный linter (R4, R5, R6, post-write verify) | P1 |
| `tools/metrics.ps1` | Метрики сессии | P2 |

## 8. See also

- `docs/context/HANDOFF_PACK.md` — пакет для старта сессии
- `docs/context/symbols.json` — machine-readable manifest
- `docs/HANDOFF.md` — состояние проекта
---

## 9. Rules added in v1.2 (post fix-cascade lessons)

| # | Rule | Where checked |
|---|---|---|
| **R16** | New .ps1 tool is accepted only after: (1) applied via `accept-patch -CreateRoot` in temp folder; (2) 3+ smoke tests on real files with expected output; (3) `Get-Command $script` - every parameter has correct type (no [switch] where [string] expected); (4) every regex is word-bounded (`\b` for identifiers). | manual, before delivery |
| **R17** | If 3+ consecutive fix-patches fail to fix the same root cause - change the approach, not the pattern. Full-file rewrite (`WriteAllText`) is allowed for `tools/*.ps1` when `Replace-Exact` chains consistently miss the actual root cause. Precedent: get-context.ps1 ParameterSets bug took 6 fix-patches; full rewrite took 1. | manual, on 3rd fix |
| **R19** | `dotnet build` in a patch MUST pass an explicit `.csproj` (or `.sln`) path. Root has no `.sln`. **See R22 for which csproj.** Precedent: 0.7.0a.1 STEP 3 failed MSB1003. | manual |
| **R20** | Verify member moves via **definition-anchored** regex (`(?m)^\s+private\s+... MethodName`), not bare `MethodName`. Bare names match call sites and yield false-positive FAIL. Precedent: 0.7.0a STEP 7. | manual |
| **R21** | For multi-block refactor, read ACTUAL line ranges from the current file before planning Remove-Block anchors. Do not reuse ranges from prior patch logs. Precedent: 0.7.0c-vs-0.7.0d mismatch. | manual |
| **R22** | Patch build gatekeeper MUST target `src/MiniCodex.App/MiniCodex.App.csproj` (full App + transitive Core/Data/Render). `src/MiniCodex.Tests/MiniCodex.Tests.csproj` references only Core/Data/Render, NOT App - building it does not verify App compilation. Precedent: 0.7.0c-g "build OK" but App broken; caught only when `dotnet run` ran. | manual |
| **R23** | `$PSScriptRoot` / `$PSCommandPath` are NOT available inside `param()` default expressions (empty at evaluation time). For auto-detect, declare `[string]$ProjectRoot = ''` in param, then in body: `if (-not $ProjectRoot) { ... Resolve-Path $PSScriptRoot ... }`. Precedent: 1.0.0a-init, 3 tools failed at first call in SmokeProject. | manual |
| **R18** | Patches run via `powershell -File` inherit user cwd, not `$projectRoot`. Require `Set-Location -LiteralPath $projectRoot` after resolve, or all paths via `Join-Path $projectRoot`. Precedent: 0.6.0a STEP 1 failed on `Copy-Item CHANGELOG.md` from user cwd. | manual review |
| **R24** | **All paths in PowerShell commands MUST be absolute. Relative paths are forbidden in patches, smoke commands, and workflow instructions.** Always prefix with `D:\AI\MiniCodex\` or use `Join-Path $projectRoot ...`. Precedent: 0.8.10 smoke `MSB1009` when `dotnet run --project src\...` was executed from `C:\Users\<user>`. | manual review |

| **R25** | `Border`/`UserControl`/`Window` accept exactly **1 child**. Always wrap multiple elements in `Grid`/`Panel`. Precedent: 0.8.16a2.2, 0.8.17b.1. | manual review |
| **R26** | XAML `PropertyChanged="Handler"` on AvaloniaObject compiles in Avalonia 11. Precedent: 0.8.17b.4b proved it works. | manual review |
| **R27** | `TopLevel` has no `Activate()`, only `Window`. Cast required. Precedent: 0.8.17b.4b.1. | manual review |
| **R28** | `KeyBindings` require focus in subtree. Popup steals focus on close. Use delayed `Focus()` + `TopLevel.Activate()`. Precedent: 0.8.17b.4b. | manual review |
| **R29** | Anchor for `Replace-Exact` in C# must include trailing `;` to avoid orphaned semicolons. Precedent: 0.8.17a -> 0.8.17a.1. | manual review |
| **R30** | Fluent `Button` `Padding` clips glyphs. Use `Padding="0"` + `HorizontalContentAlignment="Center"`. Precedent: 0.8.17b.3a.1 -> 0.8.17b.4a. | manual review |

| **R31** | For sync/state patches, use **convergent-set** (desired state, minimal ops) instead of stateful-replace. Be idempotent, no-op if already there. Precedent: 0.8.19 (4 fails on stateful, fixed with convergent). | manual |
| **R32** | Never use nested triple backticks inside a `.ps1` that will be pasted via chat. Use 4-space indentation for Markdown code blocks. Precedent: 0.8.19 release notes script failed parsing. | manual |
| **R33** | `dotnet build` inside `.ps1` must use `-p:NuGetAudit=false` to prevent ~150s timeouts if NuGet API is unreachable. Precedent: 0.8.21 hung for 158s. | manual |
| **R34** | PowerShell trap: `return if (...) { ... } else { ... }` - `if` is statement not expression; PS parses `return` (bare) + command `if` -> "if : not recognized". Fix: `if ($cond) { return ... } return ...`. See also A19. Precedent: 0.8.31a.1. | manual |
| **R35** | PowerShell trap: `Write-Host "..." -f (...)` parses `-f` as `-ForegroundColor` (not format operator). Wrap expression: `Write-Host ("..." -f (...))`. Precedent: 0.8.29a.1. | manual |
| **R36** | PowerShell trap: `$path:` in double-quoted string is scoped-var parse error. Use `${path}:` or single quotes. Precedent: 0.8.29a.1. | manual |
| **R37** | Mixed line endings (CRLF/LF/CR) in large files break `-split "\r\n"`. Use `[System.IO.File]::ReadAllLines()` (any EOL) or normalise first. Precedent: 0.8.30a CHANGELOG rebuild. | manual |
| **R38** | Never `-f` on template with literal `{...}` (XAML/JSON/code). `{DynamicResource ...}` is parsed as placeholder -> FormatException. Use `.Replace(__TS__, $value)`. Precedent: 0.8.31c STEP 7. | manual |
| **R39** | Never regex on JSON keys/values (e.g. "AppliedFormat": with backslash-s-star). Fragile with alignment padding (NBSP) - returns 0 matches despite visible text. Use IndexOf/Substring + ConvertFrom-Json validation before save. Precedent: 0.8.31a.3 -> .4. | manual |
| **R40** | Save-Text immediately after each replace - not batched at end of STEP. Precedent: 0.8.31a.1 STEP 3 save was in-memory only, lost on STEP 4 crash. | manual |
| **R41** | Never run patch .ps1 directly; always via accept-patch.ps1. Direct run can zero files (0 bytes). Keep backups: they are the recovery lifeline - never delete them. Precedent: 0.8.31a.2 zeroed en/ru; recovered in .5 from .1/.2 backups. | manual |
| **R42** | On partial-apply recovery, run diagnostic (state-detect: file sizes, marker counts, backup list) BEFORE writing fix patch. Precedent: 0.8.31a.3 diagnostic identified missing radio props + clean XAML/JSON. | manual |
| **R43** | Post-verify asserts MUST be unique-anchored (context prefix/suffix) OR explicit-count (`Assert-Count`). Bare pattern on generic text hits unrelated occurrences. Precedent: 4 false-positives in one session: 0.8.31i.1 (`BackgroundImageSource` = 3: prop+ctor+handler), 0.8.31k.1 (`OnBrowseBackgroundRequested` = 3: attach+detach+def), 0.8.31m.1 (`<StackPanel Orientation="Horizontal" Spacing="8">` = 2: top-bar + Scale tab), 0.8.31m.2 (`elevated` = 6 not 5). | manual |
| **R44** | CHANGELOG.patches.md markers are ASCII-only. No Cyrillic, no em-dash (U+2014). Use English or `(ru)` marker for Russian phrases. Precedent: 3 rejections: 0.8.31a.4 (em-dash in comment), 0.8.31c.1 (Russian error text), 0.8.31k.1 (Russian tab header). | manual, accept-patch STEP 3c |
| **R45** | Regex `$` anchored to end-of-line FAILS on CRLF files: `$` matches before `\n` only, not `\r\n`. Use `\r?$` OR split-by-lines (`-split "\r?\n"` + `-contains`). Precedent: 0.8.32a.1 STEP 3 `(?m)^patches/$` matched 0 on CRLF .gitignore. | manual |
| **R46** | XAML `<Style>` blocks inside `<Application.Styles>` are indented (8 spaces for `<Style>`, 12 for `<Setter>`). Anchoring on Style text with guessed indent fails. Use position-based insert: locate marker (`<Style Selector="X">`), detect line indent, insert before. Precedent: 0.8.32d.1 STEP 7 (4-space anchor on 8-space block). | manual |
| **R47** | Count-based pre-flight on generic pattern (brush name, content string) misses occurrences in OTHER tabs/sections. Always `Select-String -Context 2,2` BEFORE writing count assertion. Precedent: 0.8.32e/.32e.1 both missed tag chip (bg + x-button). | manual |
| **R48** | Global `string.Replace()` or regex on common pattern hits unrelated controls. Use context-anchored regex (e.g. `CornerRadius="6"` vs `"12"`, `HorizontalAlignment="Right"` vs `Padding=`). Precedent: 0.8.32e tag chip vs containers. | manual |
| **R49** | Pre-flight structural assert must match EXACT whitespace (same-line vs newline). `Content="X" Command="Y"` on one line != newline-separated. Precedent: 0.8.32e.2 (tag chip Content+Command on same line). | manual |
| **R50** | `Button.Content` vs `TextBlock.Text` - both can hold `"{Binding X}"` strings. Check control type before asserting. Precedent: 0.8.32e.3 (AddFileButtonText was Content=, I asserted Text=). | manual |
| **R51** | META: after 2 pre-flight fails on same file, STOP writing one-shot fixes and run full `Select-String -Context` audit of ALL tokens to be checked/modified. Precedent: 0.8.32e chain - 4 pre-flight fails (.32e/.32e.1/.32e.2/.32e.3) before success = 6 patches total where 2 would suffice. | manual |
| **R52** | Avalonia `DoubleCollection` parses COMMA-separated (`"4,4"`), not SPACE (`"4 4"`) like WPF. Affects `StrokeDashArray` and other collection-typed XAML values. Precedent: 0.8.32e.4 build AVLN1000 "4 4 not in correct format". | manual |

## 10. Anti-patterns added in v1.2

| # | Anti-pattern | Symptom | Replacement |
|---|---|---|---|
| A16 | `ParameterSetName` + `Mandatory=$true` + prefix-conflicting parameter names (`-Anchor` / `-Anchors` / `-AnchorsFile`) | `Cannot convert value to SwitchParameter` on any multi-word argument | Single flat `param()` block + runtime mode check (see get-context.ps1 v0.5.9b) |
| A17 | 3+ fix-patches in a row on same root cause | Token waste; no functional progress | Change approach: full-file rewrite (see R17) |
| A18 | `$matches` / `$Matches` as variable name | `AddHashTableToNonHashTable` error on `+=` (collision with built-in `$Matches`) | Use `$symbolMatches`, `$anchorMatches`, etc. (R14) |
| A19 | Inline `if` in parenthesized expression: `(if ($x) {"a"} else {"b"})` | `if` not recognized as cmdlet | Explicit statement: `$y = ''; if ($x) { $y = 'a' } else { $y = 'b' }` |
| A20 | Cyrillic characters in a .ps1 that edits PATCH_FORMAT.md | accept-patch STEP 3c blocks: "N non-ASCII chars" | Use `[char]` codes or XML entities |
| A21 | `AppendAllText(path, x)` followed by `WriteAllText(path, oldContent)` on the same file | Append is silently lost (WriteAllText overwrites with stale in-memory copy) | Read once, modify in memory (`$fmt = $fmt + $addition`), single `WriteAllText` |
| A22 | `Remove-Block` between two unique anchors without verifying what members live between them | Silent member removal (e.g. 0.7.0g STEP 3 removed `_notes`+`Notes` between `StatusPaintedLabel` and `FileRows`; STEP 4 removed `BackButtonText` between `SaveButtonText` and `SaveCommand`). C# compiler catches CS0103 only if symbol is referenced by name - if only `nameof(X)` exists, it still errors; but if symbol is truly unused it compiles silently (latent bug). | Before multi-anchor Remove-Block, run `grep -n "private|public|internal|protected" <file>` and verify the range covers exactly the target domain. Or use per-member Remove-Block. |
| A23 | `return if (...) { ... } else { ... }` | `if : not recognized as cmdlet` | `if ($cond) { return ... } return ...` (see R34, A19) |
| A24 | `Write-Host "..." -f (...)` | `-f` treated as `-ForegroundColor` (no format output) | `Write-Host ("..." -f (...))` (see R35) |
| A25 | `$path:` in double-quoted string | scoped-var parse error | `${path}:` (see R36) |
| A26 | `$raw -split "\r\n"` on mixed-EOL file | wrong line split (some lines merged/split) | `[System.IO.File]::ReadAllLines()` or normalise first (see R37) |
| A27 | `$template -f $tsLog` where template contains `{DynamicResource ...}` | FormatException: input string was not in a correct format | `.Replace(__TS__, $value)` (see R38) |
| A28 | `[regex]::Matches($json, ...)` on keys/values | 0 matches despite visible text (padding/NBSP) | `IndexOf` + `Substring` + `ConvertFrom-Json` check (see R39) |
| A29 | Batched `Save-Text` at end of STEP | changes lost on crash before save | `Save-Text` immediately after each replace (see R40) |
| A30 | Direct patch .ps1 run without accept-patch | can zero files (0 bytes) | always via `accept-patch.ps1` (see R41) |
| A31 | Skipping diagnostic on partial-apply | wastes iterations, patch fixes wrong state | state-detect first (see R42) |
| A32 | Bare post-verify regex on common patterns (e.g. `Classes="elevated"`, `BackgroundImageSource`, event handler names) | count=N (expected 1) -> post-verify fails, code already applied | Use unique prefix anchor (`private async Task<string?> On...`) or explicit `Assert-Count(N)` (see R43) |
| A33 | Global `string.Replace()` / regex on shared brush or content name | Unintended control modified (e.g. tag chip gets same change) | Context-anchored regex (see R48) |
| A34 | Count-based pre-flight without `Select-String -Context` first | Missing occurrence in other tab -> fix-patch cascade | grep -Context before assert (see R47) |
| A35 | Iterating one missed count per fix-patch on same file | 4+ fails deep on one file (6 patches where 2 suffice) | After 2 pre-flight fails: audit whole file (see R51) |

## 11. Tool status (v1.2)

| Tool | Purpose | Status |
|---|---|---|
| `tools/accept-patch.ps1` | Clipboard runner + 10 validation checks | ready |
| `tools/PATCH_TEMPLATE.ps1` | Patch skeleton + `Replace-Exact` + `Replace-Regex-All`/`-Once` | ready |
| `tools/handoff-pack.ps1` | Session start pack (A5) | ready |
| `tools/get-context.ps1` | Fragment retrieval (A2) - Exact / Symbol / Probe modes | ready |
| `tools/Test-Patch.ps1` | Pre-flight linter (R4, R5a, R6, R13, post-write) | ready (MVP v2) |
| `tools/apply-diff.ps1` | Diff-first patches (C2) | P2 (deferred, see OPTIMIZATION_BACKLOG.md) |
| `tools/build-watch.ps1` | Build cache watcher (C4) | P2 |
| `tools/metrics.ps1` | Session metrics | P2 |
## 12. Test-Patch.ps1 -- known limitations (MVP v2)

- **R6** -- variable-path patches yield WARN `cannot verify`. All real patches use variables. Expected, not an error.
- **R5a** -- backup STEP number may be misattributed if the word `backup` appears in a previous STEP comment. Semantic check (backup <= first modify STEP) remains valid.
- **R13** -- tool threshold 3 (matches practice: `Log` is 3 and safe). Section 2 text says 4. Tool is intentionally permissive; manual review should verify 3-char names against built-in aliases (`gal`/`gci`/`gps`/`gcm`). Deny-list = future work.
- **post-write** -- WARN not FAIL. Heuristic 2000-char window. Misses `[System.IO.File]::WriteAllText(` (regex bug, fix planned 0.6.0c). Here-string content inside `$tpContent = @'...'@` may add noise.