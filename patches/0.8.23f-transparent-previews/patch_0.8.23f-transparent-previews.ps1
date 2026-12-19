# patch_0.8.23f-transparent-previews.ps1 - Make PNG previews transparent
$version     = '0.8.23f-transparent-previews'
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
    if (-not $Condition) { Write-LogLine ("ASSERT FAILED: " + $Label); throw $Label }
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

# STEP 1: pre-flight
Write-LogLine 'STEP 1: pre-flight'
$stylePath = Join-Path $projectRoot 'src\MiniCodex.Core\Services\RenderStyle.cs'
$genPath   = Join-Path $projectRoot 'src\MiniCodex.Core\Services\PreviewGenerator.cs'
$chgPath   = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'RenderStyle.cs exists'    (Test-Path -LiteralPath $stylePath)
Assert-True 'PreviewGenerator.cs exists' (Test-Path -LiteralPath $genPath)
Assert-True 'CHANGELOG.md exists'       (Test-Path -LiteralPath $chgPath)

$style = Read-TextFile $stylePath
$gen   = Read-TextFile $genPath

Assert-True 'RenderStyle.cs still 0xFF1E1E1E'     ($style.Contains('0xFF1E1E1E'))
Assert-True 'RenderStyle.cs not yet transparent'  (-not $style.Contains('0x00000000'))
Assert-True 'PreviewGenerator still 0.4.5a14'    ($gen.Contains('"0.4.5a14"'))
Assert-True 'PreviewGenerator not yet 0.4.5a15'  (-not $gen.Contains('"0.4.5a15"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $stylePath -Destination (Join-Path $backupDir 'RenderStyle.cs.bak')      -Force
Copy-Item -LiteralPath $genPath   -Destination (Join-Path $backupDir 'PreviewGenerator.cs.bak') -Force
Copy-Item -LiteralPath $chgPath   -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')       -Force
Write-LogLine '  backed up'

# STEP 3: RenderStyle.cs -- transparent bg
Write-LogLine 'STEP 3: RenderStyle.cs'
$oldStyle = @'
    public uint BackgroundArgb { get; init; } = 0xFF1E1E1E;
'@
$newStyle = @'
    public uint BackgroundArgb { get; init; } = 0x00000000;
'@
$style2 = Replace-Block -Content $style -OldLines $oldStyle -NewLines $newStyle -Label 'RenderStyle.BackgroundArgb'
Write-TextFile $stylePath $style2
Write-LogLine '  RenderStyle.cs written (transparent)'

# STEP 4: PreviewGenerator.cs -- bump RendererVersion
Write-LogLine 'STEP 4: PreviewGenerator.cs'
$oldGen = @'
    private const string RendererVersion = "0.4.5a14";
'@
$newGen = @'
    private const string RendererVersion = "0.4.5a15";
'@
$gen2 = Replace-Block -Content $gen -OldLines $oldGen -NewLines $newGen -Label 'PreviewGenerator.RendererVersion'
Write-TextFile $genPath $gen2
Write-LogLine '  PreviewGenerator.cs written'

# STEP 5: verify
Write-LogLine 'STEP 5: verify'
$stylePost = Read-TextFile $stylePath
$genPost   = Read-TextFile $genPath
Assert-True 'RenderStyle.cs has 0x00000000'  ($stylePost.Contains('0x00000000'))
Assert-True 'PreviewGenerator has 0.4.5a15'  ($genPost.Contains('"0.4.5a15"'))
Write-LogLine '  verify OK'

# STEP 6: build
Write-LogLine 'STEP 6: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 7: CHANGELOG
Write-LogLine 'STEP 7: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23f-transparent-previews - __DATE__

### Changed
- RenderStyle.BackgroundArgb default: 0xFF1E1E1E -> 0x00000000 (fully transparent). PNG previews now carry an alpha channel; the card-preview background is provided by XAML (Card.ImageBackground resource).
- PreviewGenerator.RendererVersion: 0.4.5a14 -> 0.4.5a15. Forces regeneration so existing opaque PNGs are replaced.

### Notes
- Prepares ground for 0.8.23g-theme-gradient-preview (gradient Card.ImageBackground). Standalone, this patch is visually no-op: Card.ImageBackground is still solid #1E1E1E.

<!-- patch 0.8.23f-transparent-previews applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 8: summary'
Write-LogLine '  files changed: RenderStyle.cs, PreviewGenerator.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="