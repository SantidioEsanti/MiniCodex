using System.Collections.ObjectModel;
using System.Linq;
using Avalonia.Media.Imaging;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public class LightboxItem
{
    public Asset Asset { get; }
    public string FileName { get; }
    public string SizeText { get; }
    public Bitmap? Bitmap { get; private set; }

    public LightboxItem(Asset asset)
    {
        Asset = asset;
        FileName = System.IO.Path.GetFileName(asset.AbsolutePath);
        SizeText = FormatSize(asset.AbsolutePath);
    }

    public async Task EnsureBitmapAsync()
    {
        if (Bitmap != null) return;
        if (!System.IO.File.Exists(Asset.AbsolutePath)) return;
        Bitmap? bmp = null;
        try
        {
            bmp = await Task.Run(() =>
            {
                using var stream = System.IO.File.OpenRead(Asset.AbsolutePath);
                return Bitmap.DecodeToWidth(stream, 1920);
            });
        }
        catch (Exception ex)
        {
            MiniCodex.Core.Logging.Log.Exception("[LightboxItem] EnsureBitmapAsync failed", ex);
            return;
        }
        if (bmp != null)
        {
            await Avalonia.Threading.Dispatcher.UIThread.InvokeAsync(() => Bitmap = bmp);
        }
    }

    public void Dispose()
    {
        Bitmap?.Dispose();
        Bitmap = null;
    }

    private static string FormatSize(string path)
    {
        try
        {
            if (!System.IO.File.Exists(path)) return string.Empty;
            long bytes = new System.IO.FileInfo(path).Length;
            string[] units = { "B", "KB", "MB", "GB" };
            double size = bytes;
            int u = 0;
            while (size >= 1024 && u < units.Length - 1) { size /= 1024; u++; }
            return u == 0 ? string.Format("{0} {1}", (long)size, units[u]) : string.Format("{0:0.#} {1}", size, units[u]);
        }
        catch { return string.Empty; }
    }
}

public class LightboxGroup
{
    public string Key { get; }
    public string DisplayName { get; }
    public ObservableCollection<LightboxItem> Items { get; }
    public int CurrentIndex { get; set; }
    public LightboxItem? CurrentItem => Items.Count > 0 && CurrentIndex >= 0 && CurrentIndex < Items.Count ? Items[CurrentIndex] : null;

    public LightboxGroup(string key, string displayName, IEnumerable<Asset> assets)
    {
        Key = key;
        DisplayName = displayName;
        Items = new ObservableCollection<LightboxItem>(assets.Select(a => new LightboxItem(a)));
    }
}
