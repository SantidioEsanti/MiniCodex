# patch_0.8.24b-floor-shadow.ps1 - Add soft shadow at bottom of card preview
$version     = '0.8.24b-floor-shadow'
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
$tilePath = Join-Path $projectRoot 'src\MiniCodex.App\Views\ModelCardTile.axaml'
$chgPath  = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'ModelCardTile.axaml exists' (Test-Path -LiteralPath $tilePath)
Assert-True 'CHANGELOG.md exists'        (Test-Path -LiteralPath $chgPath)

$tile = Read-TextFile $tilePath

# Must have original Image block (not yet floor-shadowed)
Assert-True 'Original Image block present' ($tile.Contains('<Image Source="{Binding PreviewImage}" Stretch="Uniform"/>'))
# Convergent: floor shadow not yet applied
Assert-True 'Floor shadow not yet applied' (-not $tile.Contains('IsHitTestVisible="False"'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $tilePath -Destination (Join-Path $backupDir 'ModelCardTile.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')       -Force
Write-LogLine '  backed up'

# STEP 3: ModelCardTile.axaml -- add floor shadow
Write-LogLine 'STEP 3: ModelCardTile.axaml -- floor shadow'
$tileOld = @'
                    <Border Background="{DynamicResource Card.ImageBackground}" CornerRadius="11,11,0,0" ClipToBounds="True">
                        <Image Source="{Binding PreviewImage}" Stretch="Uniform"/>
                    </Border>
'@
$tileNew = @'
                    <Border Background="{DynamicResource Card.ImageBackground}" CornerRadius="11,11,0,0" ClipToBounds="True">
                        <Grid>
                            <Image Source="{Binding PreviewImage}" Stretch="Uniform"/>
                            <!-- Floor shadow: model appears to stand on a surface -->
                            <Border VerticalAlignment="Bottom" Height="50" IsHitTestVisible="False">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0" />
                                        <GradientStop Color="#55000000" Offset="1" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
                        </Grid>
                    </Border>
'@
$tile2 = Replace-Block -Content $tile -OldLines $tileOld -NewLines $tileNew -Label 'ModelCardTile.ImageBlock'
Write-TextFile $tilePath $tile2
Write-LogLine '  floor shadow added'

# STEP 4: verify
Write-LogLine 'STEP 4: verify'
$tilePost = Read-TextFile $tilePath
Assert-True 'Grid wrapper present'    ($tilePost.Contains('<Grid>'))
Assert-True 'Floor shadow Border present' ($tilePost.Contains('<Border VerticalAlignment="Bottom" Height="50" IsHitTestVisible="False">'))
Assert-True 'Gradient stops present' ($tilePost.Contains('<GradientStop Color="#55000000" Offset="1" />'))
Write-LogLine '  verify OK'

# STEP 5: build
Write-LogLine 'STEP 5: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 6: CHANGELOG
Write-LogLine 'STEP 6: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24b-floor-shadow - __DATE__

### Changed
- ModelCardTile.axaml: wrapped preview Image in a Grid and added a 50px bottom overlay Border with a vertical LinearGradientBrush (#00000000 -> #55000000). Models now appear to stand on a surface instead of floating in the preview frame.

### Notes
- The overlay is IsHitTestVisible=False, so clicks pass through to the card as before.
- If the shadow looks too strong / too weak, adjust the second GradientStop Color (#55000000 -> #33000000 for subtle, #77000000 for stronger) or the Height (50 -> 60 for taller fade).
- Complements 0.8.24a.3-linear-warm-cool. Next step: C (per-model tint) or Iteration 2 (Settings UX).

<!-- patch 0.8.24b-floor-shadow applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 7: summary'
Write-LogLine '  files changed: ModelCardTile.axaml, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="