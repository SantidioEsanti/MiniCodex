# patch_0.8.22-docs-session-close-2.ps1 - Add rules R31-R33
Write-Host "=== MiniCodex patch 0.8.22-docs-session-close-2 STARTING ==="
$ErrorActionPreference = 'Stop'
$projectRoot = 'D:\AI\MiniCodex'
$version = '0.8.22-docs-session-close-2'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$formatPath = Join-Path $projectRoot 'docs\PATCH_FORMAT.md'

New-Item -ItemType Directory -Path $patchDir -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

function Log { param([string]$msg) Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg"; [System.IO.File]::AppendAllText($logPath, "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg`r`n") }
function Assert { param([bool]$cond, [string]$msg) if (-not $cond) { Log "ASSERT FAILED: $msg"; throw $msg } }

Log "STEP 1: backup PATCH_FORMAT.md"
Copy-Item -LiteralPath $formatPath -Destination (Join-Path $backupDir "PATCH_FORMAT.md.bak_$version") -Force

Log "STEP 2: insert R31-R33 into PATCH_FORMAT.md"
$format = [System.IO.File]::ReadAllText($formatPath)
$oldEnd = '## 10. Anti-patterns added in v1.2'
$newRules = @'
| **R31** | For sync/state patches, use **convergent-set** (desired state, minimal ops) instead of stateful-replace. Be idempotent, no-op if already there. Precedent: 0.8.19 (4 fails on stateful, fixed with convergent). | manual |
| **R32** | Never use nested triple backticks inside a `.ps1` that will be pasted via chat. Use 4-space indentation for Markdown code blocks. Precedent: 0.8.19 release notes script failed parsing. | manual |
| **R33** | `dotnet build` inside `.ps1` must use `-p:NuGetAudit=false` to prevent ~150s timeouts if NuGet API is unreachable. Precedent: 0.8.21 hung for 158s. | manual |

## 10. Anti-patterns added in v1.2
'@
$format = $format.Replace($oldEnd, $newRules)
[System.IO.File]::WriteAllText($formatPath, $format, (New-Object System.Text.UTF8Encoding($false)))

Log "STEP 3: build gatekeeper (with NuGetAudit=false)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo -p:NuGetAudit=false 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) { Write-Host $ln; [System.IO.File]::AppendAllText($logPath, "$ln`r`n") }
} finally { Pop-Location }
Assert ($buildExit -eq 0) "dotnet build failed"

Log "STEP 4: prepend CHANGELOG"
$marker = '<!-- patch 0.8.22-docs-session-close-2 applied -->'
$entry = @"
## 0.8.22-docs-session-close-2

- PATCH_FORMAT.md: added rules R31 (convergent-set), R32 (no nested backticks), R33 (NuGetAudit=false).
- Closed out session 2026-12-09 (UI redesign, v0.3.5 release, performance fixes).

"@ + $marker + "`r`n`r`n"
$cl = [System.IO.File]::ReadAllText($changelogPath)
if ($cl -notmatch '0.8.22-docs-session-close-2') {
    [System.IO.File]::WriteAllText($changelogPath, $entry + $cl, (New-Object System.Text.UTF8Encoding($false)))
}

Log "=== patch $version DONE ==="