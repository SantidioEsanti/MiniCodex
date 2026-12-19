using System;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Platform.Storage;
using MiniCodex.App.ViewModels;
using MiniCodex.Core.Logging;

namespace MiniCodex.App.Views;

public partial class LibraryView : UserControl
{
    public LibraryView()
    {
        InitializeComponent();
    }

    protected override void OnAttachedToVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        if (DataContext is LibraryViewModel vm)
            vm.FocusSearchRequested += OnFocusSearchRequested;
    }

    protected override void OnDetachedFromVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        if (DataContext is LibraryViewModel vm)
            vm.FocusSearchRequested -= OnFocusSearchRequested;
        base.OnDetachedFromVisualTree(e);
    }

    private void OnFocusSearchRequested(object? sender, EventArgs e)
    {
        SearchBox?.Focus();
    }

    protected override async void OnLoaded(RoutedEventArgs e)
    {
        base.OnLoaded(e);
        try
        {
            if (DataContext is LibraryViewModel vm)
            {
                Log.Info("[LibraryView] OnLoaded -> vm.LoadAsync");
                await vm.LoadAsync();
                Log.Info("[LibraryView] OnLoaded done");
            }
            else
            {
                Log.Warn("[LibraryView] OnLoaded: DataContext is not LibraryViewModel");
            }
        }
        catch (Exception ex)
        {
            Log.Exception("[LibraryView] OnLoaded failed", ex);
        }
    }

    private async void OnScanClick(object? sender, RoutedEventArgs e)
    {
        try
        {
            Log.Info("[LibraryView] OnScanClick begin");
            if (DataContext is not LibraryViewModel vm)
            {
                Log.Warn("[LibraryView] OnScanClick: DataContext is not LibraryViewModel");
                return;
            }
            var topLevel = TopLevel.GetTopLevel(this);
            if (topLevel?.StorageProvider is null)
            {
                Log.Warn("[LibraryView] OnScanClick: StorageProvider is null");
                return;
            }

            var folders = await topLevel.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = App.Loc?.Get("Library.ScanFolderTitle") ?? "Select source folder",
                AllowMultiple = true,
            });
            Log.Info("[LibraryView] OnScanClick: folder picker returned count=" + folders.Count);
            if (folders.Count == 0)
            {
                Log.Info("[LibraryView] OnScanClick: user cancelled or nothing selected");
                return;
            }

            var paths = folders
                .Select(f => f.TryGetLocalPath())
                .Where(p => !string.IsNullOrEmpty(p))
                .Cast<string>()
                .ToList();
            Log.Info("[LibraryView] OnScanClick: resolved paths=" + paths.Count);
            foreach (var p in paths) Log.Info("[LibraryView] OnScanClick: path=" + p);
            if (paths.Count == 0)
            {
                Log.Warn("[LibraryView] OnScanClick: all TryGetLocalPath returned null");
                return;
            }

            await vm.ScanAsync(paths);
            Log.Info("[LibraryView] OnScanClick done");
        }
        catch (Exception ex)
        {
            Log.Exception("[LibraryView] OnScanClick failed", ex);
        }
    }
}