# patch_0.8.24d.2-floor-tune.ps1 - Fix cyclorama horizon
$version     = '0.8.24d.2-floor-tune'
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
Assert-True 'Old floor block present' ($tile.Contains('<Border VerticalAlignment="Bottom" Height="100" IsHitTestVisible="False">'))
Write-LogLine '  pre-flight OK'

# STEP 2: backup
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $tilePath -Destination (Join-Path $backupDir 'ModelCardTile.axaml.bak') -Force
Copy-Item -LiteralPath $chgPath  -Destination (Join-Path $backupDir 'CHANGELOG.md.bak')       -Force
Write-LogLine '  backed up'

# STEP 3: ModelCardTile.axaml -- stretch floor + fix horizon
Write-LogLine 'STEP 3: ModelCardTile.axaml -- stretch floor + fix horizon'
$tileOld = @'
                            <!-- Cyclorama floor: transparent top -> dark mid -> light bottom glow -->
                            <Border VerticalAlignment="Bottom" Height="100" IsHitTestVisible="False">
                                <Border.Background>
                                    <LinearGradientBrush StartPoint="0%,0%" EndPoint="0%,100%">
                                        <GradientStop Color="#00000000" Offset="0" />
                                        <GradientStop Color="#55000000" Offset="0.65" />
                                        <GradientStop Color="#33FFFFFF" Offset="1" />
                                    </LinearGradientBrush>
                                </Border.Background>
                            </Border>
'@
$tileNew = @'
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
'@
$tile2 = Replace-Block -Content $tile -OldLines $tileOld -NewLines $tileNew -Label 'Tile.floor'
Write-TextFile $tilePath $tile2
Write-LogLine '  tile updated'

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


## 0.8.24d.2-floor-tune - __DATE__

### Fixed
- Cyclorama floor gradient: removed the bright #33FFFFFF bottom glow (it was brighter than the sky, causing the model to appear floating). Replaced with a dark horizon (#66000000) at 45% and a subtle fade to transparent (#22000000 at 85%, #00000000 at 100%). The Border now stretches to cover the whole image area instead of a fixed Height="100", so the horizon aligns with the model base.

<!-- patch 0.8.24d.2-floor-tune applied -->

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