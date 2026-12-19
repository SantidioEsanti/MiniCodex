# patch_0.8.23f.1-skia-alpha.ps1 - Preserve alpha in supersample downsample
$version     = '0.8.23f.1-skia-alpha'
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
$skiaPath = Join-Path $projectRoot 'src\MiniCodex.Render\Rendering\SkiaPreviewRenderer.cs'
$genPath  = Join-Path $projectRoot 'src\MiniCodex.Core\Services\PreviewGenerator.cs'
$chgPath  = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'SkiaPreviewRenderer.cs exists' (Test-Path -LiteralPath $skiaPath)
Assert-True 'PreviewGenerator.cs exists'    (Test-Path -LiteralPath $genPath)
Assert-True 'CHANGELOG.md exists'           (Test-Path -LiteralPath $chgPath)

$skia = Read-TextFile $skiaPath
$gen  = Read-TextFile $genPath
$hSkia = (Get-FileHash -LiteralPath $skiaPath -Algorithm SHA256).Hash.Substring(0,16)
$hGen  = (Get-FileHash -LiteralPath $genPath  -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  SkiaPreviewRenderer.cs SHA16 = " + $hSkia)
Write-LogLine ("  PreviewGenerator.cs SHA16 = " + $hGen)

# State checks (convergent)
Assert-True 'Skia old downsample block present' ($skia.Contains('int accR = 0, accG = 0, accB = 0;'))
Assert-True 'Skia new downsample not yet applied' (-not $skia.Contains('int accR = 0, accG = 0, accB = 0, accA = 0;'))
Assert-True 'PreviewGenerator still 0.4.5a15'    ($gen.Contains('"0.4.5a15"'))
Assert-True 'PreviewGenerator not yet 0.4.5a16'  (-not $gen.Contains('"0.4.5a16"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $skiaPath -Destination (Join-Path $backupDir 'SkiaPreviewRenderer.cs.bak') -Force
Copy-Item -LiteralPath $genPath  -Destination (Join-Path $backupDir 'PreviewGenerator.cs.bak')    -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')            -Force
Write-LogLine '  backed up'

# STEP 3: SkiaPreviewRenderer.cs -- preserve alpha in downsample
Write-LogLine 'STEP 3: SkiaPreviewRenderer.cs -- alpha-preserving downsample'
$oldBlock = @'
                    int accR = 0, accG = 0, accB = 0;
                    for (int dy = 0; dy < supersample; dy++)
                    {
                        int rowBase = (y * supersample + dy) * renderW;
                        for (int dx = 0; dx < supersample; dx++)
                        {
                            var p = pixels[rowBase + x * supersample + dx];
                            accR += (int)(p & 0xFF);
                            accG += (int)((p >> 8) & 0xFF);
                            accB += (int)((p >> 16) & 0xFF);
                        }
                    }
                    byte rr = (byte)(accR / n);
                    byte gg = (byte)(accG / n);
                    byte bb = (byte)(accB / n);
                    finalPixels[y * width + x] = PackPremul(rr, gg, bb);
'@
$newBlock = @'
                    int accR = 0, accG = 0, accB = 0, accA = 0;
                    for (int dy = 0; dy < supersample; dy++)
                    {
                        int rowBase = (y * supersample + dy) * renderW;
                        for (int dx = 0; dx < supersample; dx++)
                        {
                            var p = pixels[rowBase + x * supersample + dx];
                            accR += (int)(p & 0xFF);
                            accG += (int)((p >> 8) & 0xFF);
                            accB += (int)((p >> 16) & 0xFF);
                            accA += (int)((p >> 24) & 0xFF);
                        }
                    }
                    byte rr = (byte)(accR / n);
                    byte gg = (byte)(accG / n);
                    byte bb = (byte)(accB / n);
                    byte aa = (byte)(accA / n);
                    finalPixels[y * width + x] = PackPremul(rr, gg, bb, aa);
'@
$skia2 = Replace-Block -Content $skia -OldLines $oldBlock -NewLines $newBlock -Label 'SkiaPreviewRenderer.downsample'
Write-TextFile $skiaPath $skia2
Write-LogLine '  SkiaPreviewRenderer.cs written'

# STEP 4: PreviewGenerator.cs -- bump version
Write-LogLine 'STEP 4: PreviewGenerator.cs -- bump RendererVersion'
$oldGen = @'
    private const string RendererVersion = "0.4.5a15";
'@
$newGen = @'
    private const string RendererVersion = "0.4.5a16";
'@
$gen2 = Replace-Block -Content $gen -OldLines $oldGen -NewLines $newGen -Label 'PreviewGenerator.RendererVersion'
Write-TextFile $genPath $gen2
Write-LogLine '  PreviewGenerator.cs written'

# STEP 5: verify
Write-LogLine 'STEP 5: verify'
$skiaPost = Read-TextFile $skiaPath
$genPost  = Read-TextFile $genPath
Assert-True 'Skia has accA'             ($skiaPost.Contains('int accR = 0, accG = 0, accB = 0, accA = 0;'))
Assert-True 'Skia has aa byte'          ($skiaPost.Contains('byte aa = (byte)(accA / n);'))
Assert-True 'Skia passes aa to PackPremul' ($skiaPost.Contains('PackPremul(rr, gg, bb, aa)'))
Assert-True 'PreviewGenerator has 0.4.5a16' ($genPost.Contains('"0.4.5a16"'))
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


## 0.8.23f.1-skia-alpha - __DATE__

### Fixed
- SkiaPreviewRenderer: supersampling downsample loop lost alpha channel (accA not accumulated, PackPremul defaulted a=255). Transparent backgrounds produced solid-black opaque PNGs. Now accumulates A and passes it to PackPremul, preserving transparency end-to-end.
- PreviewGenerator.RendererVersion: 0.4.5a15 -> 0.4.5a16 (forces regeneration of cached previews written by 0.8.23f, which had black backgrounds).

### After
- Light theme: card preview shows vertical gradient #606060 -> #303030 with the model on top.
- Dark theme: gradient #252525 -> #121212.

<!-- patch 0.8.23f.1-skia-alpha applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 8: summary'
Write-LogLine '  files changed: SkiaPreviewRenderer.cs, PreviewGenerator.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="