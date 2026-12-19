# patch_0.8.24d-skia-reflection.ps1 - Add mirrored reflection below model in Skia renderer
$version     = '0.8.24d-skia-reflection'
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

# State: f.1 applied (alpha-preserving downsample present)
Assert-True 'accA present (0.8.23f.1)'          ($skia.Contains('int accR = 0, accG = 0, accB = 0, accA = 0;'))
Assert-True 'PackPremul(rr,gg,bb,aa) present'   ($skia.Contains('PackPremul(rr, gg, bb, aa)'))
# State: original projection present
Assert-True 'original fit present'              ($skia.Contains('var fit = (MathF.Min(renderW, renderH) * 0.8f) / safeMaxDim;'))
Assert-True 'original center renderH*0.5 present' ($skia.Contains('renderH * 0.5f - p.Y * scale'))
# Convergent: not yet patched
Assert-True 'reflection code not yet added'     (-not $skia.Contains('modelBottomScreenY'))
Assert-True 'BlendPremulOver not yet added'     (-not $skia.Contains('BlendPremulOver'))
Assert-True 'modelCenterY not yet defined'      (-not $skia.Contains('var modelCenterY'))
Assert-True 'PreviewGenerator still 0.4.5a16'   ($gen.Contains('"0.4.5a16"'))
Assert-True 'PreviewGenerator not yet 0.4.5a17' (-not $gen.Contains('"0.4.5a17"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $skiaPath -Destination (Join-Path $backupDir 'SkiaPreviewRenderer.cs.bak') -Force
Copy-Item -LiteralPath $genPath  -Destination (Join-Path $backupDir 'PreviewGenerator.cs.bak')    -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')            -Force
Write-LogLine '  backed up'

# STEP 3: SkiaPreviewRenderer.cs -- projection block (scale 0.82, center 43%)
Write-LogLine 'STEP 3: SkiaPreviewRenderer.cs -- projection block'
$projOld = @'
        var fit = (MathF.Min(renderW, renderH) * 0.8f) / safeMaxDim;
        var scale = fit * zoom;

        var screen = new Vector2[verts.Length];
        var depth = new float[verts.Length];
        for (int i = 0; i < verts.Length; i++)
        {
            var p = verts[i] - center;
            screen[i] = new Vector2(renderW * 0.5f + p.X * scale, renderH * 0.5f - p.Y * scale);
            depth[i] = p.Z;
        }
'@
$projNew = @'
        var fit = (MathF.Min(renderW, renderH) * 0.8f) / safeMaxDim;
        // Layer D: shrink to 82% and lift to 43% from top, leaving ~24% of frame for reflection below.
        var scale = fit * zoom * 0.82f;
        var modelCenterY = renderH * 0.43f;

        var screen = new Vector2[verts.Length];
        var depth = new float[verts.Length];
        for (int i = 0; i < verts.Length; i++)
        {
            var p = verts[i] - center;
            screen[i] = new Vector2(renderW * 0.5f + p.X * scale, modelCenterY - p.Y * scale);
            depth[i] = p.Z;
        }
'@
$skia2 = Replace-Block -Content $skia -OldLines $projOld -NewLines $projNew -Label 'Skia.projection'
Write-LogLine '  projection updated'

# STEP 4: SkiaPreviewRenderer.cs -- reflection insertion before downsample
Write-LogLine 'STEP 4: SkiaPreviewRenderer.cs -- reflection block'
$reflOld = @'
        uint[] finalPixels;
        if (supersample == 1)
        {
            finalPixels = pixels;
        }
'@
$reflNew = @'
        // Reflection (Layer D): mirror pixels below model base, with linear alpha fade.
        {
            float modelBottomScreenY = modelCenterY - (min.Y - center.Y) * scale;
            int floorY = (int)MathF.Floor(modelBottomScreenY) + 1;
            if (floorY < renderH - 1)
            {
                int reflectionSpan = renderH - floorY - 1;
                for (int y = floorY + 1; y < renderH; y++)
                {
                    int srcY = floorY - (y - floorY);
                    if (srcY < 0) break;
                    float t = (float)(y - floorY) / reflectionSpan;
                    float aScale = (1f - t) * 0.35f;
                    if (aScale <= 0.01f) break;
                    int srcRowBase = srcY * renderW;
                    int dstRowBase = y * renderW;
                    for (int x = 0; x < renderW; x++)
                    {
                        uint src = pixels[srcRowBase + x];
                        uint srcA = (src >> 24) & 0xFF;
                        if (srcA == 0) continue;
                        uint srcR = src & 0xFF;
                        uint srcG = (src >> 8) & 0xFF;
                        uint srcB = (src >> 16) & 0xFF;
                        uint newA = (uint)(srcA * aScale);
                        uint newR = (uint)(srcR * aScale);
                        uint newG = (uint)(srcG * aScale);
                        uint newB = (uint)(srcB * aScale);
                        uint refl = (newA << 24) | (newB << 16) | (newG << 8) | newR;
                        pixels[dstRowBase + x] = BlendPremulOver(pixels[dstRowBase + x], refl);
                    }
                }
            }
        }

        uint[] finalPixels;
        if (supersample == 1)
        {
            finalPixels = pixels;
        }
'@
$skia2 = Replace-Block -Content $skia2 -OldLines $reflOld -NewLines $reflNew -Label 'Skia.reflection'
Write-LogLine '  reflection block inserted'

# STEP 5: SkiaPreviewRenderer.cs -- BlendPremulOver helper
Write-LogLine 'STEP 5: SkiaPreviewRenderer.cs -- BlendPremulOver helper'
$helperOld = @'
    private static uint PackPremul(byte r, byte g, byte b, byte a = 255)
        => ((uint)a << 24) | ((uint)b << 16) | ((uint)g << 8) | r;
'@
$helperNew = @'
    private static uint PackPremul(byte r, byte g, byte b, byte a = 255)
        => ((uint)a << 24) | ((uint)b << 16) | ((uint)g << 8) | r;

    private static uint BlendPremulOver(uint dst, uint src)
    {
        uint srcA = (src >> 24) & 0xFF;
        if (srcA == 0) return dst;
        if (srcA == 255) return src;
        uint dstA = (dst >> 24) & 0xFF;
        if (dstA == 0) return src;
        uint invA = 255 - srcA;
        uint outA = srcA + (dstA * invA) / 255;
        uint outR = (src & 0xFF) + ((dst & 0xFF) * invA) / 255;
        uint outG = ((src >> 8) & 0xFF) + (((dst >> 8) & 0xFF) * invA) / 255;
        uint outB = ((src >> 16) & 0xFF) + (((dst >> 16) & 0xFF) * invA) / 255;
        if (outA > 255) outA = 255;
        if (outR > 255) outR = 255;
        if (outG > 255) outG = 255;
        if (outB > 255) outB = 255;
        return (outA << 24) | (outB << 16) | (outG << 8) | outR;
    }
'@
$skia2 = Replace-Block -Content $skia2 -OldLines $helperOld -NewLines $helperNew -Label 'Skia.BlendPremulOver'
Write-LogLine '  helper added'

Write-TextFile $skiaPath $skia2
Write-LogLine '  SkiaPreviewRenderer.cs written'

# STEP 6: PreviewGenerator.cs -- bump RendererVersion
Write-LogLine 'STEP 6: PreviewGenerator.cs -- bump 0.4.5a16 -> 0.4.5a17'
$genOld = @'
    private const string RendererVersion = "0.4.5a16";
'@
$genNew = @'
    private const string RendererVersion = "0.4.5a17";
'@
$gen2 = Replace-Block -Content $gen -OldLines $genOld -NewLines $genNew -Label 'PreviewGenerator.RendererVersion'
Write-TextFile $genPath $gen2
Write-LogLine '  PreviewGenerator.cs written'

# STEP 7: verify
Write-LogLine 'STEP 7: verify'
$skiaPost = Read-TextFile $skiaPath
$genPost  = Read-TextFile $genPath
Assert-True 'modelCenterY defined'          ($skiaPost.Contains('var modelCenterY = renderH * 0.43f;'))
Assert-True 'scale has 0.82 factor'         ($skiaPost.Contains('var scale = fit * zoom * 0.82f;'))
Assert-True 'modelBottomScreenY present'    ($skiaPost.Contains('float modelBottomScreenY = modelCenterY - (min.Y - center.Y) * scale;'))
Assert-True 'BlendPremulOver present'       ($skiaPost.Contains('private static uint BlendPremulOver(uint dst, uint src)'))
Assert-True 'reflection loops present'      ($skiaPost.Contains('pixels[dstRowBase + x] = BlendPremulOver(pixels[dstRowBase + x], refl);'))
Assert-True 'RendererVersion is 0.4.5a17'   ($genPost.Contains('"0.4.5a17"'))
Write-LogLine '  verify OK'

# STEP 8: build
Write-LogLine 'STEP 8: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 9: CHANGELOG
Write-LogLine 'STEP 9: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24d-skia-reflection - __DATE__

### Added
- SkiaPreviewRenderer: after main render, mirror pixels below model base (floorY) into the space below, with linear alpha fade (35% at floor to 0% at frame bottom). Produces a Hy3D-like "polished surface" reflection beneath the model.
- Model is now rendered at 82% scale and lifted to 43% from top (was 100% centered at 50%), leaving ~24% of frame for the reflection band.
- BlendPremulOver helper for correct premultiplied-alpha compositing of reflection over background.
- PreviewGenerator.RendererVersion: 0.4.5a16 -> 0.4.5a17 (forces regeneration of all cached previews).

### Tuning (edit SkiaPreviewRenderer.cs, rebuild needed)
- 0.82f in "scale = fit * zoom * 0.82f" = model size (0.75 smaller, 0.90 larger).
- renderH * 0.43f = model vertical center (0.40 higher, 0.46 lower).
- (1f - t) * 0.35f = reflection max alpha (0.25 subtler, 0.50 stronger).

### Notes
- XAML floor shadow from 0.8.24b still applies; it composes with the PNG reflection. If both feel too heavy, consider reducing Floor shadow Height from 50 to 30 in ModelCardTile.axaml.

<!-- patch 0.8.24d-skia-reflection applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 10: summary'
Write-LogLine '  files changed: SkiaPreviewRenderer.cs, PreviewGenerator.cs, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="