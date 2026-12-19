# patch_0.8.28d-lightbox-keyboard.ps1 - Iteration 3.3: keyboard navigation in Lightbox
$version = '0.8.28d-lightbox-keyboard'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [int]$expected = 1)
    $content = [System.IO.File]::ReadAllText($path)
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    if ($cnt -ne $expected) { throw "Replace-Exact '${path}': expected $expected occurrence(s), found $cnt" }
    $content = $content.Replace($old, $new)
    [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
    Log ("  replaced in {0} ({1} occurrence(s))" -f (Split-Path -Leaf $path), $cnt)
}

Set-Location -LiteralPath $projectRoot

$xamlPath = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "xamlPath    = $xamlPath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $xamlPath -Destination (Join-Path $backupDir 'LibraryView.axaml') -Force
Log "  backed up 1 file"

$xamlContent = [System.IO.File]::ReadAllText($xamlPath)
$nl = "`r`n"
if (-not $xamlContent.Contains("`r`n") -and $xamlContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$escapeLine = '                <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />'
$g1 = [regex]::Matches($xamlContent, [regex]::Escape($escapeLine)).Count
Log "  gate1: Escape KeyBinding anchor = $g1 (must be 1)"; Assert "gate1" ($g1 -eq 1)

$g2 = [regex]::Matches($xamlContent, [regex]::Escape('Gesture="Left"')).Count
Log "  gate2: Gesture=Left count = $g2 (must be 0)"; Assert "gate2" ($g2 -eq 0)

$g3 = [regex]::Matches($xamlContent, [regex]::Escape('Gesture="Right"')).Count
Log "  gate3: Gesture=Right count = $g3 (must be 0)"; Assert "gate3" ($g3 -eq 0)

$g4 = [regex]::Matches($xamlContent, [regex]::Escape('Gesture="Up"')).Count
Log "  gate4: Gesture=Up count = $g4 (must be 0)"; Assert "gate4" ($g4 -eq 0)

$g5 = [regex]::Matches($xamlContent, [regex]::Escape('Gesture="Down"')).Count
Log "  gate5: Gesture=Down count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

# STEP 3: apply
Log "STEP 3: add 4 KeyBindings"

$newBlockLines = @(
    '                <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />',
    '                <KeyBinding Gesture="Left" Command="{Binding PrevImageCommand}" />',
    '                <KeyBinding Gesture="Right" Command="{Binding NextImageCommand}" />',
    '                <KeyBinding Gesture="Up" Command="{Binding PrevGroupCommand}" />',
    '                <KeyBinding Gesture="Down" Command="{Binding NextGroupCommand}" />'
)
$newBlock = $newBlockLines -join $nl
Replace-Exact $xamlPath $escapeLine $newBlock 1

# STEP 4: build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 5: CHANGELOG
Log "STEP 5: prepend CHANGELOG"
if (Test-Path -LiteralPath $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    $clNl = "`r`n"
    if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $clNl = "`n" }
    $marker = '<!-- patch ' + $version + ' applied -->'
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG already contains marker, skip"
    } else {
        $entryLines = @(
            $marker,
            '## 0.8.28d-lightbox-keyboard - 2026-12-12',
            '',
            '- Lightbox (Iteration 3.3): keyboard navigation',
            '  - Left/Right: prev/next image within group (PrevImageCommand / NextImageCommand)',
            '  - Up/Down: prev/next group (PrevGroupCommand / NextGroupCommand)',
            '  - Escape: close (already in place since 0.8.17b.1)',
            '- LibraryView.axaml: added 4 KeyBindings to LightboxBorder.KeyBindings',
            ''
        )
        $entry = $entryLines -join $clNl
        $newCl = $entry + $clNl + $cl
        [System.IO.File]::WriteAllText($changelogPath, $newCl, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended CHANGELOG"
    }
} else {
    Log "  CHANGELOG.md not found, skip"
}

Log "=== patch $version DONE ==="