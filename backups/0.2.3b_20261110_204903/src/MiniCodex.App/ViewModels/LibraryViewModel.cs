using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using MiniCodex.Core.Models;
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

    private string _statusText = string.Empty;
    public string StatusText
    {
        get => _statusText;
        private set { _statusText = value; Raise(); }
    }

    public bool IsEmpty => !IsBusy && Cards.Count == 0;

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

    public async Task LoadAsync(CancellationToken ct = default)
    {
        if (_models == null || _files == null || _previews == null)
        {
            StatusText = "Сервисы не инициализированы.";
            return;
        }
        IsBusy = true;
        try
        {
            StatusText = "Загрузка библиотеки…";
            var all = await _models.GetAllAsync(ct);
            Cards.Clear();
            foreach (var m in all)
            {
                var card = new ModelCardViewModel(m);
                Cards.Add(card);
                _ = Task.Run(() => card.LoadDetailsAsync(_files, _previews, ct), ct);
            }
            StatusText = Cards.Count == 0 ? string.Empty : $"Моделей: {Cards.Count}";
            Raise(nameof(IsEmpty));
        }
        finally { IsBusy = false; }
    }

    public async Task ScanAsync(IEnumerable<string> folders, CancellationToken ct = default)
    {
        if (_scanner == null || _models == null || _files == null || _previews == null)
            return;
        IsBusy = true;
        StatusText = "Сканирование…";
        try
        {
            var progress = new Progress<ScanProgress>(p =>
            {
                StatusText = $"Сканирование: {p.ProcessedFiles}/{p.TotalFiles} (+{p.Added}, ~{p.Updated}, ={p.Skipped})";
            });
            await _scanner.ScanAsync(folders, progress, ct);
        }
        finally
        {
            await LoadAsync(ct);
        }
    }
}