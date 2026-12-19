using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using MiniCodex.Core.Models;
using MiniCodex.Core.Repositories;
using MiniCodex.Core.Services;
using MiniCodex.App.Services;
using System.Collections.ObjectModel;

namespace MiniCodex.App.ViewModels;

public class ModelCardViewModel : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public Model Model { get; }
    public string Title => Model.Title;
    public string StatusText => Model.Status ?? "";

    private readonly Bitmap?[] _previews = new Bitmap?[4];
    private int _previewIndex;
    private bool _isHovered;
    private bool _hasSlicer;
    private bool _hasEditor;
    private string? _primaryFilePath;

    public bool IsHovered
    {
        get => _isHovered;
        set { if (_isHovered != value) { _isHovered = value; Raise(); } }
    }

    // --- multi-select (0.5.6b.1) ---
    private bool _isSelected;
    public bool IsSelected
    {
        get => _isSelected;
        set { if (_isSelected != value) { _isSelected = value; Raise(); } }
    }

    public Bitmap? PreviewImage => _previews.Length > _previewIndex ? _previews[_previewIndex] : null;

    public bool CanOpenInSlicer => _hasSlicer && !string.IsNullOrEmpty(_primaryFilePath);
    public bool CanOpenInEditor => _hasEditor && !string.IsNullOrEmpty(_primaryFilePath);
    public bool HasMultipleFiles { get; private set; }

    private string _totalSizeText = string.Empty;
    public string TotalSizeText { get => _totalSizeText; private set { _totalSizeText = value; Raise(); } }

    private string _polygonsText = string.Empty;
    public string PolygonsText { get => _polygonsText; private set { _polygonsText = value; Raise(); } }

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
        PolygonsText  = FormatPolygons(_polygonCount, culture);
        FileCountText = FormatFiles(_fileCount, culture);
        HasMultipleFiles = _fileCount > 1;
        Raise(nameof(HasMultipleFiles));
    }

    private static string PluralRu(long n, string one, string few, string many)
    {
        long m10 = n % 10;
        long m100 = n % 100;
        if (m10 == 1 && m100 != 11) return one;
        if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
        return many;
    }

    private string FormatPolygons(long n, System.Globalization.CultureInfo culture)
    {
        if (culture.TwoLetterISOLanguageName == "ru")
        {
            string word = PluralRu(n, "полигон", "полигона", "полигонов");
            return string.Format(culture, "{0:N0} {1}", n, word);
        }
        if (culture.TwoLetterISOLanguageName == "en")
        {
            string word = n == 1 ? "polygon" : "polygons";
            return string.Format(culture, "{0:N0} {1}", n, word);
        }
        return string.Format(culture, Loc("Library.Hover.PolygonsFormat", "{0:N0} tris"), n);
    }

    private string FormatFiles(int n, System.Globalization.CultureInfo culture)
    {
        if (culture.TwoLetterISOLanguageName == "ru")
        {
            string word = PluralRu(n, "файл", "файла", "файлов");
            return string.Format(culture, "{0} {1}", n, word);
        }
        if (culture.TwoLetterISOLanguageName == "en")
        {
            string word = n == 1 ? "file" : "files";
            return string.Format(culture, "{0} {1}", n, word);
        }
        return string.Format(culture, Loc("Library.Hover.FilesFormat", "{0} files"), n);
    }

    public string ContextMenuOpenCard => Loc("Library.ContextMenu.OpenCard", "Open card");
    public string ContextMenuCopyPath => Loc("Library.ContextMenu.CopyPath", "Copy path");
    public string ContextMenuAddTag => Loc("Library.ContextMenu.AddTag", "Add tag");
    public string ContextMenuRemoveFromLibrary => Loc("Library.ContextMenu.RemoveFromLibrary", "Remove from library");
    public string QuickActionToSlicer => Loc("Library.QuickActions.ToSlicer", "To slicer");
    public string QuickActionToEditor => Loc("Library.QuickActions.ToEditor", "To editor");
    public string QuickActionShowInFolder => Loc("Library.QuickActions.ShowInFolder", "Show in folder");
    public string MoreActionsTooltip => Loc("Library.MoreActions", "More...");

    public ICommand OpenCommand { get; }
    public ICommand CopyPathCommand { get; }
    public ICommand AddTagCommand { get; }
    public ICommand RemoveFromLibraryCommand { get; }
    public ICommand ShowInFolderCommand { get; }
    public bool HasHoverAssets => HoverAssets.Count > 0;
    public ObservableCollection<CardAssetThumbnail> HoverAssets { get; } = new();
    public ICommand ToSlicerCommand { get; }
    public ICommand ToEditorCommand { get; }

    private readonly Action<Model> _onOpen;
    private readonly Action<Model> _onAddTag;
    private readonly Action<Model> _onRemoveFromLibrary;
    private readonly Action<ModelCardViewModel, bool, bool>? _onClick;
    private readonly IIntegrationService? _integration;
    private readonly BitmapCache? _bitmapCache;
    private readonly IAssetRepository? _assets;
    private readonly Action<Asset> _onOpenAsset;
    private bool _assetsLoaded;

    public ModelCardViewModel(
        Model model,
        Action<Model> onOpen,
        Action<Model> onAddTag,
        Action<Model> onRemoveFromLibrary,
        IIntegrationService? integration,
        bool hasSlicer,
        bool hasEditor,
        Action<ModelCardViewModel, bool, bool>? onClick = null,
        BitmapCache? bitmapCache = null,
        IAssetRepository? assets = null,
        Action<Asset>? onOpenAsset = null)
    {
        Model = model;
        _onOpen = onOpen;
        _onAddTag = onAddTag;
        _onRemoveFromLibrary = onRemoveFromLibrary;
        _integration = integration;
        _bitmapCache = bitmapCache;
        _assets = assets;
        _onOpenAsset = onOpenAsset ?? (_ => { });
        _onClick = onClick;
        _hasSlicer = hasSlicer;
        _hasEditor = hasEditor;

        OpenCommand = new RelayCommand(() => _onOpen(Model));
        CopyPathCommand = new RelayCommand(async () => await CopyPathAsync());
        AddTagCommand = new RelayCommand(() => _onAddTag(Model));
        RemoveFromLibraryCommand = new RelayCommand(() => _onRemoveFromLibrary(Model));
        ShowInFolderCommand = new RelayCommand(() => ShowInFolder());
        ToSlicerCommand = new RelayCommand(async () => await LaunchAsync(IntegrationAppKind.Slicer));
        ToEditorCommand = new RelayCommand(async () => await LaunchAsync(IntegrationAppKind.Editor));
    }

    public void EnsureHoverAssetsLoaded()
    {
        if (_assetsLoaded || _assets == null) return;
        _assetsLoaded = true;
        _ = LoadHoverAssetsAsync();
    }

    private async Task LoadHoverAssetsAsync()
    {
        try
        {
            var all = await _assets!.GetByModelAsync(Model.Id);
            var images = all.Where(a =>
                a.AbsolutePath.EndsWith(".png", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".jpg", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".jpeg", StringComparison.OrdinalIgnoreCase) ||
                a.AbsolutePath.EndsWith(".webp", StringComparison.OrdinalIgnoreCase))
                .Take(4).ToList();

            if (images.Count == 0) return;

            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() =>
            {
                foreach (var img in images)
                {
                    HoverAssets.Add(new CardAssetThumbnail(img, _onOpenAsset));
                    Raise(nameof(HasHoverAssets));
                }
            });
        }
        catch (Exception ex)
        {
            MiniCodex.Core.Logging.Log.Exception("[ModelCardViewModel] LoadHoverAssetsAsync failed", ex);
        }
    }

    // 0.5.6b.2: click plumbing (LibraryView passes ctrl/shift + this card)
    public void HandleClick(bool isCtrl, bool isShift) => _onClick?.Invoke(this, isCtrl, isShift);

    public void RotateTo(int index)
    {
        if (index < 0 || index >= _previews.Length) return;
        if (index == _previewIndex) return;
        if (_previews[index] == null) return;
        _previewIndex = index;
        Raise(nameof(PreviewImage));
    }

    public bool HasRotation => _previews.All(b => b != null);

    public void RefreshFromModel(Model fresh)
    {
        if (fresh == null) return;
        if (ReferenceEquals(Model, fresh)) return;
        if (Model.Id != fresh.Id) return;

        var titleChanged = Model.Title != fresh.Title;
        var statusChanged = Model.Status != fresh.Status;

        Model.Title = fresh.Title;
        Model.Status = fresh.Status;
        Model.Author = fresh.Author;
        Model.SourceUrl = fresh.SourceUrl;
        Model.Difficulty = fresh.Difficulty;
        Model.Notes = fresh.Notes;
        Model.RealHeightMm = fresh.RealHeightMm;
        Model.ModelHeightMm = fresh.ModelHeightMm;
        Model.ScaleRatio = fresh.ScaleRatio;
        Model.OrientationJson = fresh.OrientationJson;
        Model.UpdatedAt = fresh.UpdatedAt;

        if (titleChanged) Raise(nameof(Title));
        if (statusChanged) Raise(nameof(StatusText));
    }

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

    public async Task ReloadPreviewsAsync(
        IModelFileRepository files,
        PreviewGenerator previews,
        CancellationToken ct = default)
    {
        for (int i = 0; i < _previews.Length; i++) _previews[i] = null;
        _previewIndex = 0;
        Raise(nameof(PreviewImage));
        Raise(nameof(HasRotation));
        await LoadDetailsAsync(files, previews, ct);
    }

    public async Task LoadDetailsAsync(
        IModelFileRepository files,
        PreviewGenerator previews,
        CancellationToken ct = default)
    {
        try
        {
            var allFiles = await files.GetByModelAsync(Model.Id, ct);
            if (allFiles.Count > 0)
            {
                var totalSize = allFiles.Sum(f => f.FileSizeBytes ?? 0);
                var totalPoly = allFiles.Sum(f => (long)(f.PolygonCount ?? 0));
                await Dispatcher.UIThread.InvokeAsync(() =>
                {
                    _totalSizeBytes = totalSize;
                    _polygonCount   = totalPoly;
                    _fileCount      = allFiles.Count;
                    RecomputeDisplayTexts();
                });
            }

            if (Model.PrimaryModelFileId == null) return;
            var primary = allFiles.FirstOrDefault(f => f.Id == Model.PrimaryModelFileId);
            if (primary == null) return;
            _primaryFilePath = primary.Path;

            var (yawOff, pitchOff) = ParseOrientationOffset(Model.OrientationJson);

            var results = await previews.EnsurePreviewsAsync(
                Model.Id, primary.Path, Model.UpdatedAt, yawOff, pitchOff, false, ct);
            var loadedPreviews = new (int index, Bitmap bmp)[_previews.Length];
            var loadedCount = 0;
            for (int i = 0; i < _previews.Length && i < results.Count; i++)
            {
                var path = results[i];
                if (path == null) continue;
                var localPath = path;
                var bmp = await System.Threading.Tasks.Task.Run(() =>
                {
                    if (_bitmapCache != null && _bitmapCache.TryGet(localPath, out var cachedBmp))
                    {
                        return cachedBmp;
                    }
                    try
                    {
                        using var stream = File.OpenRead(localPath);
                        var newBmp = new Bitmap(stream);
                        if (_bitmapCache != null) _bitmapCache.Add(localPath, newBmp);
                        return newBmp;
                    }
                    catch (Exception ex)
                    {
                        MiniCodex.Core.Logging.Log.Exception("[ModelCard] Failed to load preview: " + localPath, ex);
                        return (Bitmap?)null;
                    }
                }, ct);
                if (bmp == null) continue;
                if (ct.IsCancellationRequested)
                {
                    bmp.Dispose();
                    break;
                }
                loadedPreviews[loadedCount++] = (i, bmp);
            }
            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                for (int k = 0; k < loadedCount; k++)
                {
                    var (idx, bmp) = loadedPreviews[k];
                    _previews[idx] = bmp;
                }
                Raise(nameof(PreviewImage));
                Raise(nameof(HasRotation));
                Raise(nameof(CanOpenInSlicer));
                Raise(nameof(CanOpenInEditor));
            });
        }
        catch { }
    }

    private static (float yaw, float pitch) ParseOrientationOffset(string? json)
    {
        var o = ModelOrientation.Parse(json);
        return (o.Yaw - 180f, o.Pitch - 15f);
    }

    private async Task CopyPathAsync()
    {
        if (string.IsNullOrEmpty(_primaryFilePath)) return;
        try
        {
            if (Avalonia.Application.Current?.ApplicationLifetime is Avalonia.Controls.ApplicationLifetimes.IClassicDesktopStyleApplicationLifetime desktop
                && desktop.MainWindow?.Clipboard != null)
            {
                await desktop.MainWindow.Clipboard.SetTextAsync(_primaryFilePath);
            }
        }
        catch { }
    }

    private void ShowInFolder()
    {
        if (string.IsNullOrEmpty(_primaryFilePath)) return;
        try
        {
            if (OperatingSystem.IsWindows())
                Services.FileSystemHelper.ShowInExplorer(_primaryFilePath);
        }
        catch { }
    }

    private async Task LaunchAsync(IntegrationAppKind kind)
    {
        if (_integration == null || string.IsNullOrEmpty(_primaryFilePath)) return;
        try
        {
            var apps = await _integration.GetAppsAsync();
            var first = apps.FirstOrDefault(a => a.Kind == kind && a.IsAvailable);
            if (first == null) return;
            await _integration.LaunchAsync(first.Id, _primaryFilePath);
        }
        catch { }
    }

    private static string FormatSize(long bytes)
    {
        string[] unitKeys  = { "Card.Units.B", "Card.Units.KB", "Card.Units.MB", "Card.Units.GB" };
        string[] fallbacks = { "B", "KB", "MB", "GB" };
        double v = bytes; int u = 0;
        while (v >= 1024 && u < unitKeys.Length - 1) { v /= 1024; u++; }
        var unit = App.Loc?.Get(unitKeys[u]) ?? fallbacks[u];
        var culture = App.Loc?.GetCulture() ?? System.Globalization.CultureInfo.InvariantCulture;
        return v.ToString("F1", culture) + " " + unit;
    }

    private static string Loc(string key, string fallback) => App.Loc?.Get(key) ?? fallback;
}