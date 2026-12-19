# patch_0.8.17b.3b-esc-canexecute.ps1 - Esc closes lightbox via CanExecute
Write-Host "=== MiniCodex patch 0.8.17b.3b-esc-canexecute STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.17b.3b-esc-canexecute'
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
$vmFile        = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'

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
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"

# STEP 1: Backup
Log "STEP 1: backup 2 files"
Copy-Item -LiteralPath $axFile -Destination (Join-Path $backupDir "LibraryView.axaml.bak_$version") -Force
Copy-Item -LiteralPath $vmFile -Destination (Join-Path $backupDir "LibraryViewModel.cs.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"

$vm = [System.IO.File]::ReadAllText($vmFile)
$ax = [System.IO.File]::ReadAllText($axFile)

# C# gate 1: IsLightboxOpen setter line (unique - only one)
$csharpOld1 = '    public bool IsLightboxOpen { get => _isLightboxOpen; private set { _isLightboxOpen = value; Raise(); } }'
$cnt1 = [regex]::Matches($vm, [regex]::Escape($csharpOld1)).Count
Log "  gate1: IsLightboxOpen setter count = $cnt1 (must be 1)"
Assert ($cnt1 -eq 1) "IsLightboxOpen setter count=$cnt1 - structure unexpected"

# C# gate 2: CloseLightboxCommand declaration
$csharpOld2 = '    public ICommand CloseLightboxCommand => _closeLightboxCommand ??= new RelayCommand(CloseLightbox);'
$cnt2 = [regex]::Matches($vm, [regex]::Escape($csharpOld2)).Count
Log "  gate2: CloseLightboxCommand declaration count = $cnt2 (must be 1)"
Assert ($cnt2 -eq 1) "CloseLightboxCommand declaration count=$cnt2"

# C# gate 3: canExecute not yet present
$cnt3 = [regex]::Matches($vm, [regex]::Escape('new RelayCommand(CloseLightbox, () => IsLightboxOpen)')).Count
Log "  gate3: canExecute variant count = $cnt3 (must be 0)"
Assert ($cnt3 -eq 0) "canExecute variant already present - patch may already be applied"

# XAML gate 1: Panel.KeyBindings opening + first Enter binding (unique)
$xamlOld = '        <Panel.KeyBindings>' + "`r`n" + '            <KeyBinding Gesture="Enter" Command="{Binding ConfirmRenameTagCommand}" />'
$cnt4 = [regex]::Matches($ax, [regex]::Escape($xamlOld)).Count
Log "  gate4: Panel.KeyBindings opening + Enter anchor count = $cnt4 (must be 1)"
Assert ($cnt4 -eq 1) "KeyBindings opening anchor count=$cnt4"

# XAML gate 2: our Escape binding not yet inserted
$cnt5 = [regex]::Matches($ax, [regex]::Escape('            <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />')).Count
Log "  gate5: lightbox Escape binding count = $cnt5 (must be 0)"
Assert ($cnt5 -eq 0) "lightbox Escape binding already present - patch may already be applied"

# STEP 3: C# - add canExecute to command
Log "STEP 3: C# - add canExecute to CloseLightboxCommand"
$csharpNew2 = '    public ICommand CloseLightboxCommand => _closeLightboxCommand ??= new RelayCommand(CloseLightbox, () => IsLightboxOpen);'
$vm = Replace-Exact -Content $vm -Old $csharpOld2 -New $csharpNew2 -ExpectedCount 1
Log "  step3: canExecute added"

# STEP 4: C# - refresh CanExecute in setter
Log "STEP 4: C# - raise CanExecuteChanged in IsLightboxOpen setter"
$csharpNew1 = '    public bool IsLightboxOpen { get => _isLightboxOpen; private set { _isLightboxOpen = value; Raise(); (_closeLightboxCommand as RelayCommand)?.RaiseCanExecuteChanged(); } }'
$vm = Replace-Exact -Content $vm -Old $csharpOld1 -New $csharpNew1 -ExpectedCount 1
Log "  step4: CanExecute refresh added"

[System.IO.File]::WriteAllText($vmFile, $vm, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote LibraryViewModel.cs"

# STEP 5: XAML - insert Escape KeyBinding at top
Log "STEP 5: XAML - insert Escape -> CloseLightboxCommand before ConfirmRenameTag"
$xamlNew = '        <Panel.KeyBindings>' + "`r`n" +
           '            <KeyBinding Gesture="Escape" Command="{Binding CloseLightboxCommand}" />' + "`r`n" +
           '            <KeyBinding Gesture="Enter" Command="{Binding ConfirmRenameTagCommand}" />'
$ax = Replace-Exact -Content $ax -Old $xamlOld -New $xamlNew -ExpectedCount 1
[System.IO.File]::WriteAllText($axFile, $ax, (New-Object System.Text.UTF8Encoding($false)))
Log "  step5: XAML updated"

# STEP 6: Build
Log "STEP 6: build gatekeeper (App.csproj, Debug)"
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

# STEP 7: CHANGELOG
Log "STEP 7: CHANGELOG"
$marker = '<!-- patch 0.8.17b.3b-esc-canexecute applied -->'
$entry = @'
## 0.8.17b.3b - Esc closes lightbox via CanExecute

- LibraryViewModel.CloseLightboxCommand: added canExecute () => IsLightboxOpen.
- IsLightboxOpen setter: raises CanExecuteChanged on command.
- LibraryView.axaml: added Escape -> CloseLightboxCommand at TOP of Panel.KeyBindings.
- Behaviour: lightbox open -> Esc fires lightbox close (Handled=true); lightbox closed -> Esc falls through to existing bindings (CancelRenameTag, ClearSelection, etc.) unchanged.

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
Write-Host "  - Open lightbox, press Esc -> closes."
Write-Host "  - Esc in library (no lightbox): still clears selection (unchanged)."
Write-Host "  - Esc during tag rename: still cancels rename (unchanged)."