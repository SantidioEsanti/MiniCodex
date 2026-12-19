using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using MiniCodex.Core.Repositories;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public class LibraryViewModel : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    private readonly IModelRepository? _models;
    private readonly IModelFileRepository? _files;
    private readonly ScannerService? _scanner;
    private readonly PreviewGenerator? _previews;

    public ObservableCollection<ModelCardViewModel> Cards { get; } = new();

    private bool _isBusy;
    public bool IsBusy
    {
        get => _isBusy;
        private set { _isBusy = value; Raise(); Raise(nameof(IsEmpty)); }
    }

    public bool IsEmpty => !IsBusy && Cards.Count == 0;

    public string ScanButtonText => App.Loc?.Get("Library.ScanButton") ?? "Scan folder";
    public string EmptyStateText => App.Loc?.Get("Library.Empty") ?? "No models yet.";

    private enum StatusState { None, Loading, ModelCount, Scanning }
    private StatusState _statusState = StatusState.None;
    private int _statusCount;
    private string _statusDetail = string.Empty;

    public string StatusText => _statusState switch
    {
        StatusState.Loading => App.Loc?.Get("Library.Loading") ?? "Loading…",
        StatusState.ModelCount => string.Format(App.Loc?.Get("Library.ModelsCount") ?? "Models: {0}", _statusCount),
        StatusState.Scanning => _statusDetail,
        _ => string.Empty,
    };

    private void SetStatus(StatusState state, int count = 0, string detail = "")
    {
        _statusState = state;
        _statusCount = count;
        _statusDetail = detail;
        Raise(nameof(StatusText));
    }

    public LibraryViewModel(
        IModelRepository? models,
        IModelFileRepository? files,
        ScannerService? scanner,
        PreviewGenerator? previews)
    {
        _models = models;
        _files = files;
        _scanner = scanner;
        _previews = previews;
    }

    public void RefreshLocalized()
    {
        Raise(nameof(ScanButtonText));
        Raise(nameof(EmptyStateText));
        // Если сейчас показывается количество моделей — пересчитаем строку с новым языком.
        if (_statusState == StatusState.ModelCount)
            SetStatus(StatusState.ModelCount, _statusCount);
        else
            Raise(nameof(StatusText));
    }

    public async Task LoadAsync(CancellationToken ct = default)
    {
        if (_models == null || _files == null || _previews == null)
        {
            _statusDetail = App.Loc?.Get("Library.ServicesNotInitialized") ?? "Services not initialized.";
            _statusState = StatusState.Scanning;
            Raise(nameof(StatusText));
            return;
        }
        IsBusy = true;
        try
        {
            SetStatus(StatusState.Loading);
            var all = await _models.GetAllAsync(ct);
            Cards.Clear();
            foreach (var m in all)
            {
                var card = new ModelCardViewModel(m);
                Cards.Add(card);
                _ = Task.Run(() => card.LoadDetailsAsync(_files, _previews, ct), ct);
            }
            SetStatus(Cards.Count == 0 ? StatusState.None : StatusState.ModelCount, Cards.Count);
            Raise(nameof(IsEmpty));
        }
        finally { IsBusy = false; }
    }

    public async Task ScanAsync(IEnumerable<string> folders, CancellationToken ct = default)
    {
        if (_scanner == null || _models == null || _files == null || _previews == null)
            return;
        IsBusy = true;
        SetStatus(StatusState.Scanning, 0, App.Loc?.Get("Library.Scanning") ?? "Scanning…");
        try
        {
            var progress = new Progress<ScanProgress>(p =>
            {
                var fmt = App.Loc?.Get("Library.ScanningProgress") ?? "Scanning: {0}/{1} (+{2}, ~{3}, ={4})";
                var detail = string.Format(fmt, p.ProcessedFiles, p.TotalFiles, p.Added, p.Updated, p.Skipped);
                SetStatus(StatusState.Scanning, 0, detail);
            });
            await _scanner.ScanAsync(folders, progress, ct);
        }
        finally
        {
            await LoadAsync(ct);
        }
    }
}