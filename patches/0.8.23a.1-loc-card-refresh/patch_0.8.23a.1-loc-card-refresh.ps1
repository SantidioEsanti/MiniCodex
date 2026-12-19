# patch_0.8.23a.1-loc-card-refresh.ps1 - Recompute card hover texts on language switch
$version     = '0.8.23a.1-loc-card-refresh'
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
$mcvPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\ModelCardViewModel.cs'
$chgPath = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'ModelCardViewModel.cs exists' (Test-Path -LiteralPath $mcvPath)
Assert-True 'CHANGELOG.md exists' (Test-Path -LiteralPath $chgPath)

$mcv = Read-TextFile $mcvPath
$h = (Get-FileHash -LiteralPath $mcvPath -Algorithm SHA256).Hash.Substring(0,16)
Write-LogLine ("  ModelCardViewModel.cs SHA16 = " + $h)

# Convergent guard: 0.8.23a applied? (FormatSize uses Card.Units.B)
Assert-True '0.8.23a applied (FormatSize uses Card.Units)' ($mcv.Contains('"Card.Units.B"'))
# Not yet applied?
Assert-True 'RecomputeDisplayTexts not present' (-not $mcv.Contains('RecomputeDisplayTexts'))
Assert-True '_totalSizeBytes not present' (-not $mcv.Contains('_totalSizeBytes'))
# 0.8.23a-produced block (culture var + formatted PolygonsText) must be present
Assert-True '0.8.23a block present (var culture in LoadDetailsAsync)' ($mcv.Contains('var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;'))
Write-LogLine '  pre-flight OK'

# ---------- STEP 2: backup ----------
Write-LogLine 'STEP 2: backup'
Copy-Item -LiteralPath $mcvPath -Destination (Join-Path $backupDir 'ModelCardViewModel.cs.bak') -Force
Write-LogLine '  backed up ModelCardViewModel.cs'
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up CHANGELOG.md'

# ---------- STEP 3: add raw-number fields + RecomputeDisplayTexts ----------
Write-LogLine 'STEP 3: ModelCardViewModel.cs -- raw fields + RecomputeDisplayTexts()'
$anchorFields = @'
    private string _fileCountText = string.Empty;
    public string FileCountText { get => _fileCountText; private set { _fileCountText = value; Raise(); } }
'@
$replaceFields = @'
    private string _fileCountText = string.Empty;
    public string FileCountText { get => _fileCountText; private set { _fileCountText = value; Raise(); } }

    private long _totalSizeBytes = -1;
    private long _polygonCount   = -1;
    private int  _fileCount      = -1;

    private void RecomputeDisplayTexts()
    {
        if (_totalSizeBytes < 0) return;
        var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
        TotalSizeText = FormatSize(_totalSizeBytes);
        PolygonsText  = string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), _polygonCount);
        FileCountText = string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), _fileCount);
        HasMultipleFiles = _fileCount > 1;
        Raise(nameof(HasMultipleFiles));
    }
'@
$mcv2 = Replace-Block -Content $mcv -OldLines $anchorFields -NewLines $replaceFields -Label 'ModelCardViewModel.fileCountText-block'
Write-LogLine '  fields inserted'

# ---------- STEP 4: LoadDetailsAsync -- store raw + call Recompute ----------
Write-LogLine 'STEP 4: ModelCardViewModel.cs -- LoadDetailsAsync'
$anchorLoad = @'
                    var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
                    TotalSizeText = FormatSize(totalSize);
                    PolygonsText = string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), totalPoly);
                    HasMultipleFiles = allFiles.Count > 1;
                    Raise(nameof(HasMultipleFiles));
                    FileCountText = string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), allFiles.Count);
'@
$replaceLoad = @'
                    _totalSizeBytes = totalSize;
                    _polygonCount   = totalPoly;
                    _fileCount      = allFiles.Count;
                    RecomputeDisplayTexts();
'@
$mcv2 = Replace-Block -Content $mcv2 -OldLines $anchorLoad -NewLines $replaceLoad -Label 'ModelCardViewModel.LoadDetailsAsync-block'
Write-LogLine '  LoadDetailsAsync body replaced'

# ---------- STEP 5: RefreshLocalized -- call Recompute ----------
Write-LogLine 'STEP 5: ModelCardViewModel.cs -- RefreshLocalized'
$anchorRefresh = @'
    public void RefreshLocalized()
    {
        Raise(nameof(ContextMenuOpenCard));
        Raise(nameof(ContextMenuCopyPath));
        Raise(nameof(ContextMenuAddTag));
        Raise(nameof(ContextMenuRemoveFromLibrary));
        Raise(nameof(QuickActionToSlicer));
        Raise(nameof(QuickActionToEditor));
        Raise(nameof(QuickActionShowInFolder));
        Raise(nameof(MoreActionsTooltip));
    }
'@
$replaceRefresh = @'
    public void RefreshLocalized()
    {
        Raise(nameof(ContextMenuOpenCard));
        Raise(nameof(ContextMenuCopyPath));
        Raise(nameof(ContextMenuAddTag));
        Raise(nameof(ContextMenuRemoveFromLibrary));
        Raise(nameof(QuickActionToSlicer));
        Raise(nameof(QuickActionToEditor));
        Raise(nameof(QuickActionShowInFolder));
        Raise(nameof(MoreActionsTooltip));
        RecomputeDisplayTexts();
    }
'@
$mcv2 = Replace-Block -Content $mcv2 -OldLines $anchorRefresh -NewLines $replaceRefresh -Label 'ModelCardViewModel.RefreshLocalized'
Write-LogLine '  RefreshLocalized updated'

Write-TextFile $mcvPath $mcv2
Write-LogLine '  ModelCardViewModel.cs written'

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


## 0.8.23a.1-loc-card-refresh - __DATE__

### Fixed
- ModelCardViewModel.RefreshLocalized did not recompute TotalSizeText / PolygonsText / FileCountText after language switch, so a card hover kept showing numbers formatted for the previous locale (e.g. 4,6 MB / 95 998 when UI showed English).
- Raw values are now cached as _totalSizeBytes / _polygonCount / _fileCount and re-formatted via RecomputeDisplayTexts() on RefreshLocalized.

<!-- patch 0.8.23a.1-loc-card-refresh applied -->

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
Write-LogLine '    src/MiniCodex.App/ViewModels/ModelCardViewModel.cs'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="