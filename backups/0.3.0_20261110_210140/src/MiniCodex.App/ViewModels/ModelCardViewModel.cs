using System.ComponentModel;
using System.Runtime.CompilerServices;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using MiniCodex.Core.Models;
using MiniCodex.Core.Repositories;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public class ModelCardViewModel : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public Model Model { get; }
    public string Title => Model.Title;
    public string StatusText => Model.Status ?? "-";
    public string PolygonsText => "-"; // заполним после загрузки файлов
    public string FileSizeText => "-";

    private Bitmap? _preview;
    public Bitmap? PreviewImage
    {
        get => _preview;
        private set { _preview = value; Raise(); }
    }

    public ModelCardViewModel(Model model) => Model = model;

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
                    Raise(nameof(FileSizeText));
                    Raise(nameof(PolygonsText));
                });
            }

            if (Model.PrimaryModelFileId == null) return;
            var primary = allFiles.FirstOrDefault(f => f.Id == Model.PrimaryModelFileId);
            if (primary == null) return;

            var results = await previews.EnsurePreviewsAsync(
                Model.Id, primary.Path, Model.UpdatedAt, ct);
            var firstPath = results.FirstOrDefault(p => p != null);
            if (firstPath == null) return;

            await Dispatcher.UIThread.InvokeAsync(() =>
            {
                try
                {
                    using var stream = File.OpenRead(firstPath);
                    PreviewImage = new Bitmap(stream);
                }
                catch { /* ignore — превью просто не покажется */ }
            });
        }
        catch { /* fire-and-forget, не роняем UI */ }
    }
}