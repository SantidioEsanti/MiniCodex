using System;
using System.ComponentModel;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Threading;
using MiniCodex.App.ViewModels;

namespace MiniCodex.App.Views;

public partial class LibraryView
{
    private LibraryViewModel? _lightboxVm;

    private void OnLightboxPropertyChanged(object? sender, AvaloniaPropertyChangedEventArgs e)
    {
        if (e.Property != Visual.IsVisibleProperty) return;
        if (e.NewValue is not bool visible || !visible)
        {
            DetachLightboxVm();
            return;
        }

        AttachLightboxVm();

        // Popup closes asynchronously; immediate Post may fire while popup still owns focus.
        // 50ms delay guarantees popup close complete, then we activate window and focus lightbox.
        DispatcherTimer.RunOnce(() =>
        {
            (TopLevel.GetTopLevel(this) as Window)?.Activate();
            this.FindControl<Border>("LightboxBorder")?.Focus();
            ApplyZoom();
        }, TimeSpan.FromMilliseconds(50));
    }

    private void AttachLightboxVm()
    {
        if (_lightboxVm != null) return;
        if (DataContext is LibraryViewModel vm)
        {
            _lightboxVm = vm;
            vm.PropertyChanged += OnLightboxVmPropertyChanged;
        }
    }

    private void DetachLightboxVm()
    {
        if (_lightboxVm == null) return;
        _lightboxVm.PropertyChanged -= OnLightboxVmPropertyChanged;
        _lightboxVm = null;
    }

    private void OnLightboxVmPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(LibraryViewModel.LightboxImage) ||
            e.PropertyName == nameof(LibraryViewModel.ZoomLevel))
        {
            ApplyZoom();
        }
    }

    private void OnLightboxPointerMoved(object? sender, Avalonia.Input.PointerEventArgs e)
    {
        if (DataContext is LibraryViewModel vm)
            vm.ShowLightboxControls();
    }

    private void OnLightboxPointerWheel(object? sender, Avalonia.Input.PointerWheelEventArgs e)
    {
        if (DataContext is not LibraryViewModel vm) return;
        if (e.Delta.Y > 0) vm.ZoomIn();
        else if (e.Delta.Y < 0) vm.ZoomOut();
        e.Handled = true;
        vm.ShowLightboxControls();
    }

    private void OnLightboxDoubleTapped(object? sender, Avalonia.Input.TappedEventArgs e)
    {
        if (DataContext is not LibraryViewModel vm) return;
        vm.ResetZoom();
        e.Handled = true;
        vm.ShowLightboxControls();
    }

    private void ApplyZoom()
    {
        var img = this.FindControl<Image>("LightboxImageControl");
        var slot = this.FindControl<Border>("LightboxSlot");
        if (img == null || slot == null) return;
        if (DataContext is not LibraryViewModel vm) return;
        var bmp = vm.LightboxImage;
        if (bmp == null) return;
        double slotW = slot.Bounds.Width;
        double slotH = slot.Bounds.Height;
        if (slotW <= 0 || slotH <= 0) return;
        double natW = bmp.PixelSize.Width;
        double natH = bmp.PixelSize.Height;
        if (natW <= 0 || natH <= 0) return;
        double fitScale = Math.Min(slotW / natW, slotH / natH);
        double finalScale = fitScale * vm.ZoomLevel;
        img.Width = natW * finalScale;
        img.Height = natH * finalScale;
    }
}
