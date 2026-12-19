# patch_0.8.17b.2-fix-lightbox-behavior.ps1 - Fix lightbox bg hover & force close popup
Write-Host "=== MiniCodex patch 0.8.17b.2-fix-lightbox-behavior STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.2-fix-lightbox-behavior'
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
$libFile       = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'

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

# STEP 1: Backup
Log "STEP 1: backup 2 files"
Copy-Item -LiteralPath $axFile  -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Copy-Item -LiteralPath $libFile -Destination (Join-Path $backupDir "LibraryViewModel.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$ax = [System.IO.File]::ReadAllText($axFile)
$lib = [System.IO.File]::ReadAllText($libFile)

$cntAx = [regex]::Matches($ax, [regex]::Escape('<Button Command="{Binding CloseLightboxCommand}" Background="Transparent" BorderThickness="0" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" />')).Count
Log "  gate1: ax bg button count = $cntAx (must be 1)"
Assert ($cntAx -eq 1) "ax bg button count=$cntAx"

$cntLib = [regex]::Matches($lib, [regex]::Escape('            IsLightboxOpen = true;')).Count
Log "  gate2: lib IsLightboxOpen anchor count = $cntLib (must be 1)"
Assert ($cntLib -eq 1) "lib IsLightboxOpen anchor count=$cntLib"

# STEP 3: Fix LibraryViewModel.cs (close hover popups)
Log "STEP 3: update LibraryViewModel.cs"
$lib = Replace-Exact -Content $lib `
    -Old '            IsLightboxOpen = true;' `
    -New '            foreach (var c in Cards) c.IsHovered = false;
            IsLightboxOpen = true;' -ExpectedCount 1
[System.IO.File]::WriteAllText($libFile, $lib, (New-Object System.Text.UTF8Encoding($false)))
Log "  step3: added hover reset"

# STEP 4: Fix LibraryView.axaml (transparent button, hit-test image)
Log "STEP 4: update LibraryView.axaml"
$oldBtn = '                <Button Command="{Binding CloseLightboxCommand}" Background="Transparent" BorderThickness="0" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" />'
$newBtn = @'
                <Button Command="{Binding CloseLightboxCommand}" Background="Transparent" BorderThickness="0" HorizontalAlignment="Stretch" VerticalAlignment="Stretch">
                    <Button.Styles>
                        <Style Selector="Button:pointerover /template/ ContentPresenter">
                            <Setter Property="Background" Value="Transparent" />
                        </Style>
                        <Style Selector="Button:pressed /template/ ContentPresenter">
                            <Setter Property="Background" Value="Transparent" />
                        </Style>
                    </Button.Styles>
                </Button>
'@
$newBtnNorm = $newBtn.Replace("`r`n","`n").Replace("`n","`r`n").TrimEnd()
$ax = Replace-Exact -Content $ax -Old $oldBtn -New $newBtnNorm -ExpectedCount 1
Log "  step4a: replaced bg button"

$oldImg = '                <Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="40" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>'
$newImg = '                <Image Source="{Binding LightboxImage}" Stretch="Uniform" Margin="40" HorizontalAlignment="Center" VerticalAlignment="Center"/>'
$ax = Replace-Exact -Content $ax -Old $oldImg -New $newImg -ExpectedCount 1
Log "  step4b: removed IsHitTestVisible=False from Image"

[System.IO.File]::WriteAllText($axFile, $ax, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryView.axaml"

# STEP 5: Build
Log "STEP 5: build gatekeeper (App.csproj, Debug)"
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

# STEP 6: CHANGELOG
Log "STEP 6: CHANGELOG"
$marker = '<!-- patch 0.8.17b.2-fix-lightbox-behavior applied -->'
$entry = @'
## 0.8.17b.2 - Fix lightbox hover behavior and bg color

- LibraryViewModel: OpenAssetLightbox now resets IsHovered for all cards (closes popup).
- LibraryView: transparent Button no longer gets grey background on :pointerover/:pressed.
- LibraryView: Image no longer has IsHitTestVisible=False, so clicking the image itself does not close the lightbox (only background or X).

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
Write-Host ""
Write-Host "Smoke (run manually, R24 absolute path):"
Write-Host "  dotnet run --project 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'"
Write-Host ""
Write-Host "Expected:"
Write-Host "  - Click thumbnail: popup closes, overlay appears."
Write-Host "  - Hover over overlay background: background stays dark/semi-transparent (no grey flash)."
Write-Host "  - Click image: nothing happens (does not close)."
Write-Host "  - Click background or X: closes."