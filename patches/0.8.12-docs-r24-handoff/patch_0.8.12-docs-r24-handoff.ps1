# patch_0.8.12-docs-r24-handoff.ps1 - Add R24 lesson + fix get-context examples in HANDOFF.md
Write-Host "=== MiniCodex patch 0.8.12-docs-r24-handoff STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.12-docs-r24-handoff'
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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount"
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

$cntR24 = [regex]::Matches($content, [regex]::Escape('### R24 - Absolute paths in PowerShell commands')).Count
Log "  gate1: R24 section count = $cntR24 (must be 0)"
Assert ($cntR24 -eq 0) "R24 section already present - patch may already be applied"

$ex1 = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Symbol 'MethodName'"
$ex2 = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Exact 'public class Foo' -Before 5 -After 20"
$ex3 = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'src/.../X.cs' -Probe -AnchorsPipe 'anchor1|anchor2'"

$cnt1 = [regex]::Matches($content, [regex]::Escape($ex1)).Count
$cnt2 = [regex]::Matches($content, [regex]::Escape($ex2)).Count
$cnt3 = [regex]::Matches($content, [regex]::Escape($ex3)).Count
Log "  gate2a: example1 count = $cnt1 (must be 1)"
Log "  gate2b: example2 count = $cnt2 (must be 1)"
Log "  gate2c: example3 count = $cnt3 (must be 1)"
Assert ($cnt1 -eq 1) "example1 not found or ambiguous"
Assert ($cnt2 -eq 1) "example2 not found or ambiguous"
Assert ($cnt3 -eq 1) "example3 not found or ambiguous"

$anchorSection = '---' + $nl + $nl + '## 4. How to start the next session'
$cntA = [regex]::Matches($content, [regex]::Escape($anchorSection)).Count
Log "  gate3: section4 anchor count = $cntA (must be 1)"
Assert ($cntA -eq 1) "section4 anchor not found or ambiguous"

# STEP 3: insert R24 lesson into section 3 (before the closing --- that precedes section 4)
Log "STEP 3: insert R24 lesson into section 3"
$r24lines = @(
    '### R24 - Absolute paths in PowerShell commands'
    ''
    'All paths in PowerShell commands MUST be absolute: patches, smoke commands, and'
    'workflow examples in docs. Relative paths are forbidden because `powershell -File`'
    'inherits user cwd, not `$projectRoot`. Precedent: 0.8.10 smoke failed with MSB1009'
    '(`dotnet run --project src\...` run from `C:\Users\<user>`). Use'
    '`Join-Path $projectRoot ...` inside .ps1, or fully-qualified `D:\AI\MiniCodex\...`'
    'in docs. Full rule: PATCH_FORMAT.md section 9.'
)
$r24block = $r24lines -join $nl
$newSection = $r24block + $nl + $nl + $anchorSection
$content = Replace-Exact -Content $content -Old $anchorSection -New $newSection -ExpectedCount 1
Log "  inserted [R24 lesson]"

# STEP 4: fix 3 examples in section 4 Step 2 (absolute paths)
Log "STEP 4: fix 3 get-context examples to absolute paths"
$ex1new = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Symbol 'MethodName'"
$ex2new = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Exact 'public class Foo' -Before 5 -After 20"
$ex3new = "    & 'D:\AI\MiniCodex\tools\get-context.ps1' -File 'D:\AI\MiniCodex\src\...\X.cs' -Probe -AnchorsPipe 'anchor1|anchor2'"

$content = Replace-Exact -Content $content -Old $ex1 -New $ex1new -ExpectedCount 1
Log "  replaced [example1]"
$content = Replace-Exact -Content $content -Old $ex2 -New $ex2new -ExpectedCount 1
Log "  replaced [example2]"
$content = Replace-Exact -Content $content -Old $ex3 -New $ex3new -ExpectedCount 1
Log "  replaced [example3]"

[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $target"

# STEP 5: build gatekeeper (R19, R22, Debug; docs-only sanity)
Log "STEP 5: build gatekeeper (App.csproj, Debug; unchanged code, sanity)"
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

# STEP 6: CHANGELOG (R10)
Log "STEP 6: CHANGELOG prepend entry + marker"
$marker = '<!-- patch 0.8.12-docs-r24-handoff applied -->'
$entry = @'
## 0.8.12 - R24 in HANDOFF.md (lesson + absolute-path examples)

- HANDOFF.md section 3: added R24 lesson (absolute paths in PowerShell commands).
- HANDOFF.md section 4 Step 2: replaced 3 get-context examples with absolute paths.
- Precedent: 0.8.10 smoke MSB1009 when `dotnet run --project src\...` ran from user cwd.
- Deferred: HANDOFF.md header / P1 / P2 refresh (separate session).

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
Write-Host "No smoke required (docs-only)."