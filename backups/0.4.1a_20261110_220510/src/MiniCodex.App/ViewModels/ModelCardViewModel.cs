using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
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

    public ICommand OpenCommand { get; }

    private Bitmap? _preview;
    public Bitmap? PreviewImage
    {
        get => _preview;
        private set { _preview = value; Raise(); }
    }

    public ModelCardViewModel(Model model, Action<Model> onOpen)
    {
        Model = model;
        OpenCommand = new RelayCommand(() => onOpen(Model));
    }

    public async Task LoadDetailsAsync(
        IModelFileRepository files,
        PreviewGenerator previews,
        CancellationToken ct = default)
    {
        try
        {
            if (Model.PrimaryModelFileId == null) return;
            var allFiles = await files.GetByModelAsync(Model.Id, ct);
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
                catch { }
            });
        }
        catch { }
    }
}