using System;
using Avalonia.Controls;
using Avalonia.Input;
using MiniCodex.App.ViewModels;

namespace MiniCodex.App.Views;

public partial class ModelCardTile : UserControl
{
    private DateTime _lastHoverUpdate = DateTime.MinValue;
    private Avalonia.Threading.DispatcherTimer? _hoverExitTimer;

    public ModelCardTile()
    {
        InitializeComponent();
        DoubleTapped += OnDoubleTapped;
    }

    private void OnDoubleTapped(object? sender, TappedEventArgs e)
    {
        if (DataContext is ModelCardViewModel vm)
        {
            if (vm.OpenCommand.CanExecute(null))
                vm.OpenCommand.Execute(null);
            e.Handled = true;
        }
    }

    protected override void OnPointerEntered(PointerEventArgs e)
    {
        base.OnPointerEntered(e);
        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
        {
            vm.IsHovered = true;
            vm.EnsureHoverAssetsLoaded();
        }
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        StartHoverExitTimer();
        _lastHoverUpdate = DateTime.MinValue;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (DataContext is not ModelCardViewModel vm) return;
        if (!vm.IsHovered || !vm.HasRotation) return;

        var now = DateTime.UtcNow;
        if ((now - _lastHoverUpdate).TotalMilliseconds < 50) return;

        var pos = e.GetPosition(this);
        var width = Bounds.Width;
        if (width <= 0) return;

        var relative = Math.Clamp(pos.X / width, 0.0, 0.9999);
        var index = (int)(relative * 4);
        vm.RotateTo(index);
        _lastHoverUpdate = now;
    }

    private void OnPopupPointerEntered(object? sender, PointerEventArgs e)
    {
        _hoverExitTimer?.Stop();
    }

    private void OnPopupPointerExited(object? sender, PointerEventArgs e)
    {
        StartHoverExitTimer();
    }

    private void StartHoverExitTimer()
    {
        _hoverExitTimer ??= new Avalonia.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(150) };
        _hoverExitTimer.Stop();
        _hoverExitTimer.Tick -= OnHoverExitTick;
        _hoverExitTimer.Tick += OnHoverExitTick;
        _hoverExitTimer.Start();
    }

    private void OnHoverExitTick(object? sender, EventArgs e)
    {
        // 0.8.16a2.3: poll pointer state - Popup pointer events are unreliable in Avalonia 11.2.3.
        if (this.IsPointerOver) return;
        var popup = this.FindControl<Avalonia.Controls.Primitives.Popup>("CardPopup");
        if (popup?.Child is Avalonia.Input.InputElement pe && pe.IsPointerOver) return;

        _hoverExitTimer?.Stop();
        if (DataContext is ModelCardViewModel vm)
            vm.IsHovered = false;
    }
}