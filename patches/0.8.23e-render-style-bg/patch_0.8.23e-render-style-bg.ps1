# patch_0.8.23e-render-style-bg.ps1 - Render background #1E1E1E + bump RendererVersion
$version     = '0.8.23e-render-style-bg'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$backupDir   = Join-Path $patchDir 'backup'
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $projectRoot

Write-Host "=== MiniCodex patch $version STARTING ==="

if (-not (Test-Path -LiteralPath $patchDir))  { New-Item -ItemType Directory -Path $patchDir  | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

function Write-LogLine {
    param([string]$Text)
    $stamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] $Text"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert-True {
    param([string]$Label, [bool]$Condition)
    if (-not $Condition) {
        Write-LogLine ("ASSERT FAILED: " + $Label)
        throw $Label
    }
}

function Get-Nl {
    param([string]$Content)
    if ($Content.Contains("`r`n")) { return "`r`n" }
    return "`n"
}

function Replace-Block {
    param([string]$Content, [string]$OldLines, [string]$NewLines, [string]$Label)
    $nl  = Get-Nl $Content
    $old = $OldLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $new = $NewLines.Replace("`r`n", "`n").Replace("`n", $nl)
    $cnt = [regex]::Matches($Content, [regex]::Escape($old)).Count
    Assert-True ("{0} anchor count = {1} (must be 1)" -f $Label, $cnt) ($cnt -eq 1)
    return $Content.Replace($old, $new)
}

function Read-TextFile { param([string]$Path) return [System.IO.File]::ReadAllText($Path) }
function Write-TextFile {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

# ---------- STEP 1: pre-flight ----------
Write-LogLine 'STEP 1: pre-flight'
$stylePath = Join-Path $projectRoot 'src\MiniCodex.Core\Services\RenderStyle.cs'
$genPath   = Join-Path $projectRoot 'src\MiniCodex.Core\Services\PreviewGenerator.cs'
$chgPath   = Join-Path $projectRoot 'CHANGELOG.md'

Assert-True 'RenderStyle.cs exists'    (Test-Path -LiteralPath $stylePath)
Assert-True 'PreviewGenerator.cs exists' (Test-Path -LiteralPath $genPath)
Assert-True 'CHANGELOG.md exists'       (Test-Path -LiteralPath $chgPath)

$style = Read-TextFile $stylePath
$gen   = Read-TextFile $genPath

$hStyle = (Get-FileHash -LiteralPath $stylePath -Algorithm SHA256).Hash.Substring(0,16)
$hGen   = (Get-FileHash -LiteralPath $genPath   -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  RenderStyle.cs SHA16 = " + $hStyle)
Write-LogLine ("  PreviewGenerator.cs SHA16 = " + $hGen)
Assert-True 'RenderStyle.cs expected sha 419C0E09AD3EAE13' ($hStyle -eq '419C0E09AD3EAE13')
Assert-True 'PreviewGenerator.cs expected sha E1AA9377615C4597' ($hGen -eq 'E1AA9377615C4597')

# Convergent guard
Assert-True 'RenderStyle.cs still uses 0xFFE0E0E0' ($style.Contains('0xFFE0E0E0'))
Assert-True 'RenderStyle.cs not already 0xFF1E1E1E' (-not $style.Contains('0xFF1E1E1E'))
Assert-True 'PreviewGenerator still uses 0.4.5a13' ($gen.Contains('"0.4.5a13"'))
Assert-True 'PreviewGenerator not already 0.4.5a14' (-not $gen.Contains('"0.4.5a14"'))
Write-LogLine '  pre-flight OK'

# ---------- STEP 2: backup ----------
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $stylePath -Destination (Join-Path $backupDir 'RenderStyle.cs.bak')      -Force
Copy-Item -LiteralPath $genPath   -Destination (Join-Path $backupDir 'PreviewGenerator.cs.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')       -Force
Write-LogLine '  backed up RenderStyle.cs, PreviewGenerator.cs, CHANGELOG.md'

# ---------- STEP 3: RenderStyle.cs -- background ----------
Write-LogLine 'STEP 3: RenderStyle.cs'
$oldStyle = @'
    public uint BackgroundArgb { get; init; } = 0xFFE0E0E0;
'@
$newStyle = @'
    public uint BackgroundArgb { get; init; } = 0xFF1E1E1E;
'@
$style2 = Replace-Block -Content $style -OldLines $oldStyle -NewLines $newStyle -Label 'RenderStyle.BackgroundArgb'
Write-TextFile $stylePath $style2
Write-LogLine '  RenderStyle.cs written'

# ---------- STEP 4: PreviewGenerator.cs -- bump RendererVersion ----------
Write-LogLine 'STEP 4: PreviewGenerator.cs'
$oldGen = @'
    private const string RendererVersion = "0.4.5a13";
'@
$newGen = @'
    private const string RendererVersion = "0.4.5a14";
'@
$gen2 = Replace-Block -Content $gen -OldLines $oldGen -NewLines $newGen -Label 'PreviewGenerator.RendererVersion'
Write-TextFile $genPath $gen2
Write-LogLine '  PreviewGenerator.cs written'

# ---------- STEP 5: verify ----------
Write-LogLine 'STEP 5: verify'
$stylePost = Read-TextFile $stylePath
$genPost   = Read-TextFile $genPath
Assert-True 'RenderStyle.cs has 0xFF1E1E1E'   ($stylePost.Contains('0xFF1E1E1E'))
Assert-True 'RenderStyle.cs no 0xFFE0E0E0'    (-not $stylePost.Contains('0xFFE0E0E0'))
Assert-True 'PreviewGenerator has 0.4.5a14'   ($genPost.Contains('"0.4.5a14"'))
Assert-True 'PreviewGenerator no 0.4.5a13'    (-not $genPost.Contains('"0.4.5a13"'))
Write-LogLine '  verify OK'

# ---------- STEP 6: build gatekeeper (R22 + R33) ----------
Write-LogLine 'STEP 6: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
if ([regex]::Matches($buildOut, 'warning\s+NU1900').Count -gt 0) {
    Write-LogLine '  WARN: NU1900 still present'
} else {
    Write-LogLine '  build OK (no NU1900)'
}

# ---------- STEP 7: CHANGELOG ----------
Write-LogLine 'STEP 7: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23e-render-style-bg - __DATE__

### Changed
- RenderStyle.BackgroundArgb default: 0xFFE0E0E0 -> 0xFF1E1E1E (matches CardImageBackground from Theme.axaml). White STL models now render on a dark background, providing contrast against the card background in both Light and Dark themes.
- PreviewGenerator.RendererVersion: 0.4.5a13 -> 0.4.5a14. Forces regeneration of cached previews so existing PNGs with the old light-grey background are replaced.

### Notes
- Complements 0.8.23d-theme-preview-bg (which set the XAML card-preview background to #1E1E1E). Together they eliminate visible seams between the rendered PNG and the card surface.

<!-- patch 0.8.23e-render-style-bg applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

# ---------- STEP 8: summary ----------
Write-LogLine 'STEP 8: summary'
Write-LogLine '  files changed:'
Write-LogLine '    src/MiniCodex.Core/Services/RenderStyle.cs'
Write-LogLine '    src/MiniCodex.Core/Services/PreviewGenerator.cs'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="