using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using Avalonia.Media.Imaging;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public class CardAssetThumbnail : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null) => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public Asset Asset { get; }
    public ICommand OpenCommand { get; }
    private Bitmap? _thumbnail;
    public Bitmap? Thumbnail { get => _thumbnail; private set { _thumbnail = value; Raise(); } }

    public CardAssetThumbnail(Asset asset, Action<Asset> onOpen)
    {
        Asset = asset;
        OpenCommand = new RelayCommand(() => onOpen(Asset));
        _ = LoadThumbnailAsync();
    }

    private async Task LoadThumbnailAsync()
    {
        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;
        try
        {
            var bmp = await Task.Run(() =>
            {
                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);
                return Bitmap.DecodeToWidth(stream, 128);
            });
            if (bmp != null)
            {
                await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() => Thumbnail = bmp);
            }
        }
        catch (Exception ex)
        {
            MiniCodex.Core.Logging.Log.Exception("[CardAssetThumbnail] LoadThumbnailAsync failed", ex);
        }
    }
}
