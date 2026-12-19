# patch_0.8.17b.4a-x-button.ps1 - X close button layout (XAML only)
Write-Host "=== MiniCodex patch 0.8.17b.4a-x-button STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.4a-x-button'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$axFile        = Join-Path $projectRoot 'src\MiniCodex.App\Views\LibraryView.axaml'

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

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup LibraryView.axaml"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight (single anchor, no false positives)
Log "STEP 2: pre-flight checks"
$content = [System.IO.File]::ReadAllText($axFile)

$oldBtn = '<Button Content="&#x00D7;" Command="{Binding CloseLightboxCommand}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="20" Background="#80000000" Foreground="White" CornerRadius="16" Width="32" Height="32" FontSize="16"/>'
$cnt = [regex]::Matches($content, [regex]::Escape($oldBtn)).Count
Log "  gate1: old X button count = $cnt (must be 1)"
Assert ($cnt -eq 1) "old X button count=$cnt - unexpected"

# STEP 3: replace (multi-line)
Log "STEP 3: replace X button (Padding=0, centered)"
$newBtn = @'
<Button Command="{Binding CloseLightboxCommand}"
                        HorizontalAlignment="Right" VerticalAlignment="Top"
                        Margin="20" Width="36" Height="36"
                        Padding="0"
                        CornerRadius="18"
                        Background="#80000000"
                        HorizontalContentAlignment="Center"
                        VerticalContentAlignment="Center"
                        Content="&#x00D7;"
                        Foreground="White"
                        FontSize="20"
                        FontWeight="Bold"/>
'@
$newBtnNorm = $newBtn.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()

$content = $content.Replace($oldBtn, $newBtnNorm)
$postCount = [regex]::Matches($content, [regex]::Escape($oldBtn)).Count
Log "  post-check: old X button count after replace = $postCount (must be 0)"
Assert ($postCount -eq 0) "old X button still present after replace"

[System.IO.File]::WriteAllText($axFile, $content, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.axaml"

# STEP 4: Build
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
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

# STEP 5: CHANGELOG
Log "STEP 5: CHANGELOG"
$marker = '<!-- patch 0.8.17b.4a-x-button applied -->'
$entry = @'
## 0.8.17b.4a - X button layout fix

- LibraryView.axaml: X close button Padding=0, Width/Height=36, CornerRadius=18, FontSize=20, HorizontalContentAlignment=Center, VerticalContentAlignment=Center.
- Fix: Fluent Button default padding was clipping the &#x00D7; glyph.

'@
if (Test-Path $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    if ($cl.Contains($marker)) { Log "  marker already present - skipping" }
    else {
        $cl2 = $entry + $marker + "`r`n`r`n" + $cl
        [System.IO.File]::WriteAllText($changelogPath, $cl2, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended entry + marker"
    }
}

Log ""
Log "=== patch $version DONE ==="