# patch_0.8.24d.3-floor-reorder.ps1 - Move cyclorama floor behind model image
$version     = '0.8.24d.3-floor-reorder'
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
# State: Image is currently above Border (bad Z-order)
Assert-True 'Old order present (Image above Border)' ($tile.Contains('<Image Source="{Binding PreviewImage}" Stretch="Uniform"/>') -and $tile.Contains('<Border IsHitTestVisible="False" VerticalAlignment="Stretch">'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $tilePath -Destination (Join-Path $backupDir 'ModelCardTile.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')       -Force
Write-LogLine '  backed up'

# STEP 3: ModelCardTile.axaml -- swap Z-order
Write-LogLine 'STEP 3: ModelCardTile.axaml -- swap Z-order'
$tileOld = @'
                        <Grid>
                            <Image Source="{Binding PreviewImage}" Stretch="Uniform"/>
                            <!-- Cyclorama floor: dark horizon behind model, fading to transparent at bottom -->
                            <Border IsHitTestVisible="False" VerticalAlignment="Stretch">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0.00" />
                                        <GradientStop Color="#00000000" Offset="0.20" />
                                        <GradientStop Color="#66000000" Offset="0.45" />
                                        <GradientStop Color="#22000000" Offset="0.85" />
                                        <GradientStop Color="#00000000" Offset="1.00" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
                        </Grid>
'@
$tileNew = @'
                        <Grid>
                            <!-- Cyclorama floor: dark horizon behind model, fading to transparent at bottom -->
                            <Border IsHitTestVisible="False" VerticalAlignment="Stretch">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0.00" />
                                        <GradientStop Color="#00000000" Offset="0.20" />
                                        <GradientStop Color="#66000000" Offset="0.45" />
                                        <GradientStop Color="#22000000" Offset="0.85" />
                                        <GradientStop Color="#00000000" Offset="1.00" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
                            <Image Source="{Binding PreviewImage}" Stretch="Uniform"/>
                        </Grid>
'@
$tile2 = Replace-Block -Content $tile -OldLines $tileOld -NewLines $tileNew -Label 'Tile.floor-Zorder'
Write-TextFile $tilePath $tile2
Write-LogLine '  Z-order fixed (Border is now behind Image)'

# STEP 4: build
Write-LogLine 'STEP 4: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
Write-LogLine '  build OK'

# STEP 5: CHANGELOG
Write-LogLine 'STEP 5: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.24d.3-floor-reorder - __DATE__

### Fixed
- ModelCardTile.axaml: cyclorama floor gradient was rendered ON TOP of the model image (Z-order bug), causing the model itself to darken and appear floating. Moved the floor Border before the Image in the Grid so the gradient is now behind the transparent PNG.

<!-- patch 0.8.24d.3-floor-reorder applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = Read-TextFile $chgPath
$nl = Get-Nl $chgRaw
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

Write-LogLine 'STEP 6: summary'
Write-LogLine '  files changed: ModelCardTile.axaml, CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="