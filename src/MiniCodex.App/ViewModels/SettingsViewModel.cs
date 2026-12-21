using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using MiniCodex.Core.Logging;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public class SettingsViewModel : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public ObservableCollection<IntegrationAppRowViewModel> SlicerRows { get; } = new();
    public ObservableCollection<IntegrationAppRowViewModel> EditorRows { get; } = new();

    private bool _isBusy;
    public bool IsBusy
    {
        get => _isBusy;
        private set { _isBusy = value; Raise(); }
    }

    public string HeaderText => App.Loc?.Get("Settings.Title") ?? "Settings";
    public string IntegrationsHeader => App.Loc?.Get("Settings.Integrations.SectionHeader") ?? "Integrations";
    public string HintText => App.Loc?.Get("Settings.Integrations.Hint") ?? "Auto-detect or set paths manually";
    public string DetectButtonText => App.Loc?.Get("Settings.Integrations.Detect") ?? "Re-detect";
    public string SlicersHeader => App.Loc?.Get("Settings.Integrations.KindSlicer") ?? "Slicers";
    public string EditorsHeader => App.Loc?.Get("Settings.Integrations.KindEditor") ?? "Editors";
    public string ColumnNameText => App.Loc?.Get("Settings.Integrations.ColumnName") ?? "Application";
    public string ColumnPathText => App.Loc?.Get("Settings.Integrations.ColumnPath") ?? "Path";
    public string ColumnStatusText => App.Loc?.Get("Settings.Integrations.ColumnStatus") ?? "Status";
    public string ClearAllButtonText => App.Loc?.Get("Settings.Integrations.ClearAll") ?? "Clear all";

    // ---------- Appearance section (0.8.31k) ----------
    public string AppearanceHeader => App.Loc?.Get("Settings.Appearance.SectionHeader") ?? "Appearance";
    public string BackgroundImageLabel => App.Loc?.Get("Settings.Appearance.BackgroundImage") ?? "Background image";
    public string ChooseBackgroundText => App.Loc?.Get("Settings.Appearance.Choose") ?? "Choose...";
    public string ClearBackgroundText => App.Loc?.Get("Settings.Appearance.Clear") ?? "Clear";
    public string BlurRadiusLabel => App.Loc?.Get("Settings.Appearance.BlurRadius") ?? "Blur radius";
    public string DimLightLabel => App.Loc?.Get("Settings.Appearance.DimLight") ?? "Dim (light)";
    public string DimDarkLabel => App.Loc?.Get("Settings.Appearance.DimDark") ?? "Dim (dark)";

    private string _backgroundImagePath = "";
    public string BackgroundImagePath
    {
        get => _backgroundImagePath;
        set
        {
            if (_backgroundImagePath == value) return;
            _backgroundImagePath = value ?? "";
            Raise();
            Raise(nameof(HasBackgroundImage));
            Raise(nameof(BackgroundImageDisplay));
        }
    }
    public bool HasBackgroundImage => !string.IsNullOrWhiteSpace(_backgroundImagePath);
    public string BackgroundImageDisplay => string.IsNullOrWhiteSpace(_backgroundImagePath)
        ? (App.Loc?.Get("Settings.Appearance.NoImage") ?? "No image (gradient)")
        : _backgroundImagePath;

    private int _backgroundBlurRadius = 20;
    public int BackgroundBlurRadius
    {
        get => _backgroundBlurRadius;
        set
        {
            if (_backgroundBlurRadius == value) return;
            _backgroundBlurRadius = value;
            Raise();
            Raise(nameof(BackgroundBlurText));
            ScheduleBackgroundSave();
        }
    }
    public string BackgroundBlurText => _backgroundBlurRadius.ToString();

    private double _backgroundDimLight = 0.4;
    public double BackgroundDimLight
    {
        get => _backgroundDimLight;
        set
        {
            if (Math.Abs(_backgroundDimLight - value) < 0.0001) return;
            _backgroundDimLight = value;
            Raise();
            Raise(nameof(BackgroundDimLightText));
            ScheduleBackgroundSave();
        }
    }
    public string BackgroundDimLightText => _backgroundDimLight.ToString("F2", CultureInfo.InvariantCulture);

    private double _backgroundDimDark = 0.65;
    public double BackgroundDimDark
    {
        get => _backgroundDimDark;
        set
        {
            if (Math.Abs(_backgroundDimDark - value) < 0.0001) return;
            _backgroundDimDark = value;
            Raise();
            Raise(nameof(BackgroundDimDarkText));
            ScheduleBackgroundSave();
        }
    }
    public string BackgroundDimDarkText => _backgroundDimDark.ToString("F2", CultureInfo.InvariantCulture);

    public ICommand DetectCommand { get; }
    public ICommand ClearAllCommand { get; }
    public ICommand ChooseBackgroundCommand { get; }
    public ICommand ClearBackgroundCommand { get; }

    public delegate Task<string?> BrowseBackgroundHandler();
    public event BrowseBackgroundHandler? BrowseBackgroundRequested;

    private CancellationTokenSource? _bgSaveDebounceCts;

    public SettingsViewModel()
    {
        DetectCommand = new RelayCommand(async () => await ReloadAsync());
        ClearAllCommand = new RelayCommand(async () => await ClearAllAsync());
        ChooseBackgroundCommand = new RelayCommand(async () => await ChooseBackgroundAsync());
        ClearBackgroundCommand = new RelayCommand(async () => await ClearBackgroundAsync());
    }

    public async Task LoadAsync(CancellationToken ct = default)
    {
        LoadBackgroundSettings();
        await ReloadAsync(ct);
    }

    private async Task ReloadAsync(CancellationToken ct = default)
    {
        if (AppServices.IntegrationService == null) return;
        IsBusy = true;
        try
        {
            var apps = await AppServices.IntegrationService.GetAppsAsync(ct);
            SlicerRows.Clear();
            EditorRows.Clear();
            foreach (var app in apps)
            {
                var row = new IntegrationAppRowViewModel(app, OnBrowseAsync, OnClearAsync);
                if (app.Kind == IntegrationAppKind.Slicer) SlicerRows.Add(row);
                else EditorRows.Add(row);
            }
        }
        finally { IsBusy = false; }
    }

    private async Task OnBrowseAsync(IntegrationAppRowViewModel row)
    {
        // Диалог выбора файла — вызывается из View через событие;
        // ViewModel делегирует View через событие BrowseRequested.
        var handler = BrowseRequested;
        if (handler == null) return;
        var path = await handler(row);
        if (string.IsNullOrEmpty(path) || AppServices.IntegrationService == null) return;
        await AppServices.IntegrationService.SetPathAsync(row.App.Id, path);
        await ReloadAsync();
    }

    private async Task OnClearAsync(IntegrationAppRowViewModel row)
    {
        if (AppServices.IntegrationService == null) return;
        await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);
        await ReloadAsync();
    }

    private async Task ClearAllAsync()
    {
        if (AppServices.IntegrationService == null) return;
        foreach (var row in SlicerRows) await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);
        foreach (var row in EditorRows) await AppServices.IntegrationService.SetPathAsync(row.App.Id, null);
        await ReloadAsync();
    }

    private void ScheduleBackgroundSave()
    {
        _bgSaveDebounceCts?.Cancel();
        _bgSaveDebounceCts = new CancellationTokenSource();
        _ = DebouncedBackgroundSaveAsync(_bgSaveDebounceCts.Token);
    }

    private async Task DebouncedBackgroundSaveAsync(CancellationToken ct)
    {
        try
        {
            await Task.Delay(500, ct);
            await SaveBackgroundNowAsync();
        }
        catch (OperationCanceledException) { }
        catch (Exception ex) { Log.Exception("[SettingsVM] DebouncedBackgroundSaveAsync", ex); }
    }

    private async Task SaveBackgroundNowAsync()
    {
        try
        {
            if (App.Theme == null || App.Paths == null) return;
            var dataDir = App.Paths.DataDir;
            var img = _backgroundImagePath;
            var blur = _backgroundBlurRadius;
            var dimL = _backgroundDimLight;
            var dimD = _backgroundDimDark;
            await Task.Run(() => App.Theme.SaveBackgroundSettingsFile(dataDir, img, blur, dimL, dimD));
            App.Theme.LoadCustomColors(dataDir);
        }
        catch (Exception ex) { Log.Exception("[SettingsVM] SaveBackgroundNowAsync", ex); }
    }

    private void LoadBackgroundSettings()
    {
        try
        {
            if (App.Paths == null) return;
            var path = Path.Combine(App.Paths.DataDir, "theme.json");
            if (!File.Exists(path)) return;
            var text = File.ReadAllText(path);
            using var doc = System.Text.Json.JsonDocument.Parse(text);
            if (!doc.RootElement.TryGetProperty("Background", out var bg)) return;
            if (bg.TryGetProperty("Image", out var img) && img.ValueKind == System.Text.Json.JsonValueKind.String)
                _backgroundImagePath = img.GetString() ?? "";
            if (bg.TryGetProperty("BlurRadius", out var br) && br.ValueKind == System.Text.Json.JsonValueKind.Number)
                _backgroundBlurRadius = Math.Clamp((int)Math.Round(br.GetDouble()), 0, 100);
            if (bg.TryGetProperty("DimLight", out var dl) && dl.ValueKind == System.Text.Json.JsonValueKind.Number)
                _backgroundDimLight = Math.Clamp(dl.GetDouble(), 0.0, 1.0);
            if (bg.TryGetProperty("DimDark", out var dd) && dd.ValueKind == System.Text.Json.JsonValueKind.Number)
                _backgroundDimDark = Math.Clamp(dd.GetDouble(), 0.0, 1.0);

            Raise(nameof(BackgroundImagePath));
            Raise(nameof(HasBackgroundImage));
            Raise(nameof(BackgroundImageDisplay));
            Raise(nameof(BackgroundBlurRadius));
            Raise(nameof(BackgroundBlurText));
            Raise(nameof(BackgroundDimLight));
            Raise(nameof(BackgroundDimLightText));
            Raise(nameof(BackgroundDimDark));
            Raise(nameof(BackgroundDimDarkText));
        }
        catch (Exception ex) { Log.Exception("[SettingsVM] LoadBackgroundSettings", ex); }
    }

    private async Task ChooseBackgroundAsync()
    {
        var handler = BrowseBackgroundRequested;
        if (handler == null) return;
        var sourcePath = await handler();
        if (string.IsNullOrEmpty(sourcePath) || !File.Exists(sourcePath)) return;
        try
        {
            if (App.Paths == null) return;
            var backgroundsDir = Path.Combine(App.Paths.DataDir, "backgrounds");
            Directory.CreateDirectory(backgroundsDir);
            var ext = Path.GetExtension(sourcePath);
            var name = "bg-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ext;
            var dstPath = Path.Combine(backgroundsDir, name);
            File.Copy(sourcePath, dstPath, overwrite: false);

            _backgroundImagePath = "backgrounds/" + name;
            Raise(nameof(BackgroundImagePath));
            Raise(nameof(HasBackgroundImage));
            Raise(nameof(BackgroundImageDisplay));
            await SaveBackgroundNowAsync();
        }
        catch (Exception ex) { Log.Exception("[SettingsVM] ChooseBackgroundAsync", ex); }
    }

    private async Task ClearBackgroundAsync()
    {
        if (string.IsNullOrWhiteSpace(_backgroundImagePath)) return;
        _backgroundImagePath = "";
        Raise(nameof(BackgroundImagePath));
        Raise(nameof(HasBackgroundImage));
        Raise(nameof(BackgroundImageDisplay));
        await SaveBackgroundNowAsync();
    }

    public delegate Task<string?> BrowseHandler(IntegrationAppRowViewModel row);
    public event BrowseHandler? BrowseRequested;

    public void RefreshLocalized()
    {
        Raise(nameof(HeaderText));
        Raise(nameof(IntegrationsHeader));
        Raise(nameof(HintText));
        Raise(nameof(DetectButtonText));
        Raise(nameof(ClearAllButtonText));
        Raise(nameof(SlicersHeader));
        Raise(nameof(EditorsHeader));
        Raise(nameof(ColumnNameText));
        Raise(nameof(ColumnPathText));
        Raise(nameof(ColumnStatusText));
        Raise(nameof(AppearanceHeader));
        Raise(nameof(BackgroundImageLabel));
        Raise(nameof(ChooseBackgroundText));
        Raise(nameof(ClearBackgroundText));
        Raise(nameof(BlurRadiusLabel));
        Raise(nameof(DimLightLabel));
        Raise(nameof(DimDarkLabel));
        Raise(nameof(BackgroundImageDisplay));
        foreach (var r in SlicerRows) r.RefreshLocalized();
        foreach (var r in EditorRows) r.RefreshLocalized();
    }
}