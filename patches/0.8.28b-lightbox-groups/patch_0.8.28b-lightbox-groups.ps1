# patch_0.8.28b-lightbox-groups.ps1 - Iteration 3.1: multi-image Lightbox (Reference + Photo groups)
$version = '0.8.28b-lightbox-groups'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir = Join-Path $projectRoot "patches\$version"
$backupDir = Join-Path $patchDir 'backup'
$logPath = Join-Path $patchDir "patch_$version.log"
$ErrorActionPreference = 'Stop'
Write-Host "=== MiniCodex patch $version STARTING ==="

New-Item -ItemType Directory -Force -Path $patchDir | Out-Null

function Log {
    param([string]$msg)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([string]$name, [bool]$cond)
    if ($cond) { Log "  $name : OK" }
    else { Log "  $name : FAIL"; throw "Assert failed: $name" }
}

function Replace-Exact {
    param([string]$path, [string]$old, [string]$new, [int]$expected = 1)
    $content = [System.IO.File]::ReadAllText($path)
    $cnt = [regex]::Matches($content, [regex]::Escape($old)).Count
    if ($cnt -ne $expected) { throw "Replace-Exact '${path}': expected $expected occurrence(s), found $cnt" }
    $content = $content.Replace($old, $new)
    [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
    Log ("  replaced in {0} ({1} occurrence(s))" -f (Split-Path -Leaf $path), $cnt)
}

Set-Location -LiteralPath $projectRoot

$vmPath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LibraryViewModel.cs'
$newFilePath = Join-Path $projectRoot 'src\MiniCodex.App\ViewModels\LightboxItem.cs'
$appCsproj = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'

Log "projectRoot = $projectRoot"
Log "vmPath      = $vmPath"
Log "newFilePath = $newFilePath"

# STEP 1: backup
Log "STEP 1: backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
Copy-Item -LiteralPath $vmPath -Destination (Join-Path $backupDir 'LibraryViewModel.cs') -Force
Log "  backed up 1 file"

$vmContent = [System.IO.File]::ReadAllText($vmPath)
$nl = "`r`n"
if (-not $vmContent.Contains("`r`n") -and $vmContent.Contains("`n")) { $nl = "`n" }
$nlDesc = 'CRLF'; if ($nl -eq "`n") { $nlDesc = 'LF' }
Log "  nl=$nlDesc"

# STEP 2: pre-flight
Log "STEP 2: pre-flight checks"

$g1 = -not (Test-Path -LiteralPath $newFilePath)
Log "  gate1: LightboxItem.cs does not exist = $g1"; Assert "gate1" $g1

$oldFieldsLines = @(
    '    private Bitmap? _lightboxImage;',
    '    public Bitmap? LightboxImage { get => _lightboxImage; private set { _lightboxImage = value; Raise(); } }'
)
$oldFields = $oldFieldsLines -join $nl
$g2 = [regex]::Matches($vmContent, [regex]::Escape($oldFields)).Count
Log "  gate2: old _lightboxImage block = $g2 (must be 1)"; Assert "gate2" ($g2 -eq 1)

$oldOpenLines = @(
    '            IsLightboxOpen = true;',
    '            LightboxImage = await Task.Run(() =>',
    '            {',
    '                using var stream = System.IO.File.OpenRead(asset.AbsolutePath);',
    '                return Bitmap.DecodeToWidth(stream, 1920);',
    '            });'
)
$oldOpen = $oldOpenLines -join $nl
$g3 = [regex]::Matches($vmContent, [regex]::Escape($oldOpen)).Count
Log "  gate3: old OpenAssetLightbox body = $g3 (must be 1)"; Assert "gate3" ($g3 -eq 1)

$oldCloseLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        LightboxImage?.Dispose();',
    '        LightboxImage = null;',
    '        IsLightboxOpen = false;',
    '    }'
)
$oldClose = $oldCloseLines -join $nl
$g4 = [regex]::Matches($vmContent, [regex]::Escape($oldClose)).Count
Log "  gate4: old CloseLightbox block = $g4 (must be 1)"; Assert "gate4" ($g4 -eq 1)

$g5 = [regex]::Matches($vmContent, [regex]::Escape('LightboxGroups')).Count
Log "  gate5: LightboxGroups count = $g5 (must be 0)"; Assert "gate5" ($g5 -eq 0)

$g6 = [regex]::Matches($vmContent, [regex]::Escape('LoadCurrentLightboxBitmapAsync')).Count
Log "  gate6: LoadCurrentLightboxBitmapAsync count = $g6 (must be 0)"; Assert "gate6" ($g6 -eq 0)

# STEP 3: create LightboxItem.cs
Log "STEP 3: create LightboxItem.cs"
$newFileLines = @(
    'using System.Collections.ObjectModel;',
    'using System.Linq;',
    'using Avalonia.Media.Imaging;',
    'using MiniCodex.Core.Models;',
    '',
    'namespace MiniCodex.App.ViewModels;',
    '',
    'public class LightboxItem',
    '{',
    '    public Asset Asset { get; }',
    '    public string FileName { get; }',
    '    public string SizeText { get; }',
    '    public Bitmap? Bitmap { get; private set; }',
    '',
    '    public LightboxItem(Asset asset)',
    '    {',
    '        Asset = asset;',
    '        FileName = System.IO.Path.GetFileName(asset.AbsolutePath);',
    '        SizeText = FormatSize(asset.AbsolutePath);',
    '    }',
    '',
    '    public async Task EnsureBitmapAsync()',
    '    {',
    '        if (Bitmap != null) return;',
    '        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;',
    '        Bitmap? bmp = null;',
    '        try',
    '        {',
    '            bmp = await Task.Run(() =>',
    '            {',
    '                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);',
    '                return Bitmap.DecodeToWidth(stream, 1920);',
    '            });',
    '        }',
    '        catch (Exception ex)',
    '        {',
    '            MiniCodex.Core.Logging.Log.Exception("[LightboxItem] EnsureBitmapAsync failed", ex);',
    '            return;',
    '        }',
    '        if (bmp != null)',
    '        {',
    '            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() => Bitmap = bmp);',
    '        }',
    '    }',
    '',
    '    public void Dispose()',
    '    {',
    '        Bitmap?.Dispose();',
    '        Bitmap = null;',
    '    }',
    '',
    '    private static string FormatSize(string path)',
    '    {',
    '        try',
    '        {',
    '            if (!System.IO.File.Exists(path)) return string.Empty;',
    '            long bytes = new System.IO.FileInfo(path).Length;',
    '            string[] units = { "B", "KB", "MB", "GB" };',
    '            double size = bytes;',
    '            int u = 0;',
    '            while (size >= 1024 && u < units.Length - 1) { size /= 1024; u++; }',
    '            return u == 0 ? string.Format("{0} {1}", (long)size, units[u]) : string.Format("{0:0.#} {1}", size, units[u]);',
    '        }',
    '        catch { return string.Empty; }',
    '    }',
    '}',
    '',
    'public class LightboxGroup',
    '{',
    '    public string Key { get; }',
    '    public string DisplayName { get; }',
    '    public ObservableCollection<LightboxItem> Items { get; }',
    '    public int CurrentIndex { get; set; }',
    '    public LightboxItem? CurrentItem => Items.Count > 0 && CurrentIndex >= 0 && CurrentIndex < Items.Count ? Items[CurrentIndex] : null;',
    '',
    '    public LightboxGroup(string key, string displayName, IEnumerable<Asset> assets)',
    '    {',
    '        Key = key;',
    '        DisplayName = displayName;',
    '        Items = new ObservableCollection<LightboxItem>(assets.Select(a => new LightboxItem(a)));',
    '    }',
    '}',
    ''
)
$newFileContent = ($newFileLines -join $nl)
[System.IO.File]::WriteAllText($newFilePath, $newFileContent, (New-Object System.Text.UTF8Encoding($false)))
Log ("  wrote LightboxItem.cs ({0} bytes)" -f ([System.IO.File]::ReadAllBytes($newFilePath).Length))

# STEP 4: replace fields block
Log "STEP 4: replace VM fields block"
$newFieldsLines = @(
    '    public ObservableCollection<LightboxGroup> LightboxGroups { get; } = new();',
    '',
    '    private int _lightboxGroupIndex;',
    '    public int LightboxGroupIndex { get => _lightboxGroupIndex; private set { _lightboxGroupIndex = value; Raise(); Raise(nameof(CurrentLightboxGroup)); } }',
    '',
    '    public LightboxGroup? CurrentLightboxGroup => LightboxGroups.Count > 0 && _lightboxGroupIndex >= 0 && _lightboxGroupIndex < LightboxGroups.Count ? LightboxGroups[_lightboxGroupIndex] : null;',
    '',
    '    public Bitmap? LightboxImage => CurrentLightboxGroup?.CurrentItem?.Bitmap;',
    '    public string LightboxFileNameText => CurrentLightboxGroup?.CurrentItem?.FileName ?? string.Empty;',
    '    public string LightboxFileSizeText => CurrentLightboxGroup?.CurrentItem?.SizeText ?? string.Empty;',
    '    public string LightboxCounterText => CurrentLightboxGroup != null && CurrentLightboxGroup.Items.Count > 0 ? string.Format("{0} / {1}", CurrentLightboxGroup.CurrentIndex + 1, CurrentLightboxGroup.Items.Count) : string.Empty;',
    '    public string LightboxGroupText => CurrentLightboxGroup?.DisplayName ?? string.Empty;',
    '    public bool LightboxHasMultipleGroups => LightboxGroups.Count > 1;',
    '    public bool LightboxHasMultipleItems => (CurrentLightboxGroup?.Items.Count ?? 0) > 1;',
    '',
    '    private ICommand? _nextImageCommand;',
    '    public ICommand NextImageCommand => _nextImageCommand ??= new RelayCommand(async () => await NextImageAsync(), () => IsLightboxOpen && LightboxHasMultipleItems);',
    '    private ICommand? _prevImageCommand;',
    '    public ICommand PrevImageCommand => _prevImageCommand ??= new RelayCommand(async () => await PrevImageAsync(), () => IsLightboxOpen && LightboxHasMultipleItems);',
    '    private ICommand? _nextGroupCommand;',
    '    public ICommand NextGroupCommand => _nextGroupCommand ??= new RelayCommand(async () => await NavigateGroupAsync(1), () => IsLightboxOpen && LightboxHasMultipleGroups);',
    '    private ICommand? _prevGroupCommand;',
    '    public ICommand PrevGroupCommand => _prevGroupCommand ??= new RelayCommand(async () => await NavigateGroupAsync(-1), () => IsLightboxOpen && LightboxHasMultipleGroups);'
)
$newFields = $newFieldsLines -join $nl
Replace-Exact $vmPath $oldFields $newFields 1

# STEP 5: replace OpenAssetLightbox body
Log "STEP 5: replace OpenAssetLightbox body"
$newOpenLines = @(
    '            DisposeLightboxGroups();',
    '            LightboxGroups.Clear();',
    '            System.Collections.Generic.IReadOnlyList<Asset> all = System.Array.Empty<Asset>();',
    '            if (AppServices.Assets != null) all = await AppServices.Assets.GetByModelAsync(asset.ModelId);',
    '            var refs = new System.Collections.Generic.List<Asset>();',
    '            var photos = new System.Collections.Generic.List<Asset>();',
    '            foreach (var a in all)',
    '            {',
    '                var p = a.AbsolutePath;',
    '                if (!(p.EndsWith(".png", StringComparison.OrdinalIgnoreCase) ||',
    '                      p.EndsWith(".jpg", StringComparison.OrdinalIgnoreCase) ||',
    '                      p.EndsWith(".jpeg", StringComparison.OrdinalIgnoreCase) ||',
    '                      p.EndsWith(".webp", StringComparison.OrdinalIgnoreCase) ||',
    '                      p.EndsWith(".gif", StringComparison.OrdinalIgnoreCase))) continue;',
    '                var t = (a.AssetType ?? string.Empty).ToLowerInvariant();',
    '                if (t == "photo") photos.Add(a);',
    '                else if (t == "reference" || t.Length == 0) refs.Add(a);',
    '            }',
    '            if (refs.Count > 0) LightboxGroups.Add(new LightboxGroup("reference", Loc("Card.AssetType.Reference", "Reference"), refs));',
    '            if (photos.Count > 0) LightboxGroups.Add(new LightboxGroup("photo", Loc("Card.AssetType.Photo", "Photo"), photos));',
    '            int gi = 0, ii = 0; bool found = false;',
    '            for (int g = 0; g < LightboxGroups.Count && !found; g++)',
    '            {',
    '                for (int i = 0; i < LightboxGroups[g].Items.Count; i++)',
    '                {',
    '                    if (LightboxGroups[g].Items[i].Asset.Id == asset.Id) { gi = g; ii = i; found = true; break; }',
    '                }',
    '            }',
    '            _lightboxGroupIndex = gi;',
    '            if (LightboxGroups.Count > 0 && LightboxGroups[gi].Items.Count > 0) LightboxGroups[gi].CurrentIndex = ii;',
    '            Raise(nameof(LightboxGroupIndex));',
    '            Raise(nameof(CurrentLightboxGroup));',
    '            IsLightboxOpen = true;',
    '            await LoadCurrentLightboxBitmapAsync();',
    '            RaiseLightboxTextProps();'
)
$newOpen = $newOpenLines -join $nl
Replace-Exact $vmPath $oldOpen $newOpen 1

# STEP 6: replace CloseLightbox method (with helpers)
Log "STEP 6: replace CloseLightbox method + helpers"
$newCloseLines = @(
    '    private void CloseLightbox()',
    '    {',
    '        DisposeLightboxGroups();',
    '        LightboxGroups.Clear();',
    '        _lightboxGroupIndex = 0;',
    '        Raise(nameof(LightboxGroupIndex));',
    '        Raise(nameof(CurrentLightboxGroup));',
    '        IsLightboxOpen = false;',
    '        RaiseLightboxTextProps();',
    '    }',
    '',
    '    private void DisposeLightboxGroups()',
    '    {',
    '        foreach (var g in LightboxGroups)',
    '            foreach (var it in g.Items)',
    '                it.Dispose();',
    '    }',
    '',
    '    private async Task LoadCurrentLightboxBitmapAsync()',
    '    {',
    '        var item = CurrentLightboxGroup?.CurrentItem;',
    '        if (item == null) return;',
    '        await item.EnsureBitmapAsync();',
    '        Raise(nameof(LightboxImage));',
    '    }',
    '',
    '    private async Task NextImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        g.CurrentIndex = (g.CurrentIndex + 1) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }',
    '',
    '    private async Task PrevImageAsync()',
    '    {',
    '        var g = CurrentLightboxGroup;',
    '        if (g == null || g.Items.Count <= 1) return;',
    '        g.CurrentIndex = (g.CurrentIndex - 1 + g.Items.Count) % g.Items.Count;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }',
    '',
    '    private async Task NavigateGroupAsync(int delta)',
    '    {',
    '        if (LightboxGroups.Count <= 1) return;',
    '        int newIdx = (_lightboxGroupIndex + delta + LightboxGroups.Count) % LightboxGroups.Count;',
    '        LightboxGroupIndex = newIdx;',
    '        if (CurrentLightboxGroup != null) CurrentLightboxGroup.CurrentIndex = 0;',
    '        await LoadCurrentLightboxBitmapAsync();',
    '        RaiseLightboxTextProps();',
    '    }',
    '',
    '    private void RaiseLightboxTextProps()',
    '    {',
    '        Raise(nameof(LightboxImage));',
    '        Raise(nameof(LightboxFileNameText));',
    '        Raise(nameof(LightboxFileSizeText));',
    '        Raise(nameof(LightboxCounterText));',
    '        Raise(nameof(LightboxGroupText));',
    '        Raise(nameof(LightboxHasMultipleGroups));',
    '        Raise(nameof(LightboxHasMultipleItems));',
    '        RaiseLightboxCommands();',
    '    }',
    '',
    '    private void RaiseLightboxCommands()',
    '    {',
    '        (_nextImageCommand as RelayCommand)?.RaiseCanExecuteChanged();',
    '        (_prevImageCommand as RelayCommand)?.RaiseCanExecuteChanged();',
    '        (_nextGroupCommand as RelayCommand)?.RaiseCanExecuteChanged();',
    '        (_prevGroupCommand as RelayCommand)?.RaiseCanExecuteChanged();',
    '    }'
)
$newClose = $newCloseLines -join $nl
Replace-Exact $vmPath $oldClose $newClose 1

# STEP 7: build gatekeeper
Log "STEP 7: build gatekeeper (App.csproj, Debug)"
$buildOut = & dotnet build $appCsproj -p:NuGetAudit=false -v minimal 2>&1
$buildExit = $LASTEXITCODE
$buildOut | ForEach-Object { Log "  $_" }
if ($buildExit -ne 0) { throw "build failed with exit code $buildExit" }
Log "  build OK (exit 0)"

# STEP 8: CHANGELOG
Log "STEP 8: prepend CHANGELOG"
if (Test-Path -LiteralPath $changelogPath) {
    $cl = [System.IO.File]::ReadAllText($changelogPath)
    $clNl = "`r`n"
    if (-not $cl.Contains("`r`n") -and $cl.Contains("`n")) { $clNl = "`n" }
    $marker = '<!-- patch ' + $version + ' applied -->'
    if ($cl.Contains($marker)) {
        Log "  CHANGELOG already contains marker, skip"
    } else {
        $entryLines = @(
            $marker,
            '## 0.8.28b-lightbox-groups - 2026-12-12',
            '',
            '- Lightbox (Iteration 3.1): multi-image with 2 groups (Reference, Photo)',
            '  - VM: LightboxGroups, CurrentLightboxGroup, LightboxImage (computed)',
            '  - Text props: LightboxFileNameText, LightboxFileSizeText, LightboxCounterText, LightboxGroupText',
            '  - Commands: NextImageCommand, PrevImageCommand, NextGroupCommand, PrevGroupCommand',
            '- New file: LightboxItem.cs (LightboxItem + LightboxGroup classes)',
            '- LibraryViewModel: rewrite OpenAssetLightbox (group load) + CloseLightbox (dispose groups)',
            '- XAML unchanged (old {Binding LightboxImage} still works via computed property)',
            ''
        )
        $entry = $entryLines -join $clNl
        $newCl = $entry + $clNl + $cl
        [System.IO.File]::WriteAllText($changelogPath, $newCl, (New-Object System.Text.UTF8Encoding($false)))
        Log "  prepended CHANGELOG"
    }
} else {
    Log "  CHANGELOG.md not found, skip"
}

Log "=== patch $version DONE ==="