using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Threading;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Presenters;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Platform.Storage;
using Avalonia.VisualTree;
using MiniCodex.App.ViewModels;
using MiniCodex.Core.Logging;

namespace MiniCodex.App.Views;

public partial class LibraryView : UserControl
{
    // --- rubber-band state ---
    private bool _rubberActive;
    private Point _rubberStart;
    private Point _rubberCurrent;
    private bool _rubberWasDragged;
    private bool _rubberAdditive;
    private HashSet<ModelCardViewModel> _rubberOriginalSelection = new();

    // --- double-click detection ---
    private DateTime _lastClickTime = DateTime.MinValue;
    private ModelCardViewModel? _lastClickedCard;

    // --- PERF baseline (0.8.1b) frame time ---
    private readonly Stopwatch _perfLayoutSw = new();
    private readonly List<long> _perfLayoutIntervals = new();
    private bool _perfLayoutFirst = true;

    // --- PERF profile (0.8.1.1) slow frames ---
    private readonly List<long> _perfSlowFrames = new();
    private int _perfSlowFrameLogCount = 0;
    private int _perfLastGc2 = 0;

    // --- PERF profile (0.8.1.2) idle gap classification ---
    private readonly List<long> _perfIdleGaps = new();
    private const long PerfSlowFrameThresholdMs = 500;
    private const long PerfIdleGapThresholdMs = 5000;

    public LibraryView()
    {
        InitializeComponent();
        LayoutUpdated += OnPerfLayoutUpdated;
        _perfLayoutSw.Start();
        _perfLastGc2 = GC.CollectionCount(2);
    }

    protected override void OnAttachedToVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        if (DataContext is LibraryViewModel vm)
            vm.FocusSearchRequested += OnFocusSearchRequested;
    }

    protected override async void OnDetachedFromVisualTree(Avalonia.VisualTreeAttachmentEventArgs e)
    {
        LayoutUpdated -= OnPerfLayoutUpdated;
        LogPerfLayoutSummary();
        if (DataContext is LibraryViewModel vm)
        {
            vm.FocusSearchRequested -= OnFocusSearchRequested;
            try
            {
                await vm.DisposeAsync();
            }
            catch (Exception ex)
            {
                Log.Exception("[LibraryView] dispose failed", ex);
            }
        }
        base.OnDetachedFromVisualTree(e);
    }

    private void OnFocusSearchRequested(object? sender, EventArgs e)
    {
        SearchBox?.Focus();
    }

    private void OnPerfLayoutUpdated(object? sender, EventArgs e)
    {
        if (_perfLayoutFirst)
        {
            _perfLayoutFirst = false;
            _perfLayoutSw.Restart();
            return;
        }
        var elapsed = _perfLayoutSw.ElapsedMilliseconds;
        _perfLayoutIntervals.Add(elapsed);
        _perfLayoutSw.Restart();
        if (elapsed >= PerfIdleGapThresholdMs)
        {
            _perfIdleGaps.Add(elapsed);
        }
        else if (elapsed >= PerfSlowFrameThresholdMs)
        {
            _perfSlowFrames.Add(elapsed);
            if (_perfSlowFrameLogCount < 50)
            {
                _perfSlowFrameLogCount++;
                LogPerfSlowFrame(elapsed);
            }
        }
    }

    private void LogPerfSlowFrame(long elapsedMs)
    {
        var vm = DataContext as LibraryViewModel;
        var cards = vm != null ? vm.Cards.Count : 0;
        var previewsDone = vm != null ? vm.PreviewsDone : 0;
        var previewsTotal = vm != null ? vm.PreviewsTotal : 0;
        var mem = Log.MemoryMb();
        var gc0 = GC.CollectionCount(0);
        var gc1 = GC.CollectionCount(1);
        var gc2 = GC.CollectionCount(2);
        var gc2Delta = gc2 - _perfLastGc2;
        _perfLastGc2 = gc2;
        var pending = ThreadPool.PendingWorkItemCount;
        var threads = ThreadPool.ThreadCount;
        Log.Info("[PERF] SlowFrame ms=" + elapsedMs + " cards=" + cards + " previews=" + previewsDone + "/" + previewsTotal + " mem=" + mem + "MB gc0=" + gc0 + " gc1=" + gc1 + " gc2=" + gc2 + " gc2_delta=" + gc2Delta + " threadpool_pending=" + pending + " threads=" + threads);
    }

    private void LogPerfLayoutSummary()
    {
        if (_perfLayoutIntervals.Count == 0)
        {
            Log.Info("[PERF] LayoutSummary count=0");
            return;
        }
        var sorted = _perfLayoutIntervals.ToArray();
        Array.Sort(sorted);
        var p50 = sorted[(int)(sorted.Length * 0.50)];
        var p95Idx = (int)(sorted.Length * 0.95);
        if (p95Idx >= sorted.Length) p95Idx = sorted.Length - 1;
        var p95 = sorted[p95Idx];
        var maxVal = sorted[sorted.Length - 1];
        var sum = 0L;
        foreach (var v in sorted) sum += v;
        var avg = sum / sorted.Length;
        Log.Info("[PERF] LayoutSummary count=" + sorted.Length + " p50=" + p50 + "ms p95=" + p95 + "ms max=" + maxVal + "ms avg=" + avg + "ms");
        LogPerfSlowFrameSummary();
    }

    private void LogPerfSlowFrameSummary()
    {
        if (_perfIdleGaps.Count > 0)
        {
            var idleMax = 0L;
            var idleTotal = 0L;
            foreach (var v in _perfIdleGaps) { if (v > idleMax) idleMax = v; idleTotal += v; }
            Log.Info("[PERF] IdleGaps count=" + _perfIdleGaps.Count + " max=" + idleMax + "ms total=" + idleTotal + "ms");
        }
        else
        {
            Log.Info("[PERF] IdleGaps count=0");
        }
        if (_perfSlowFrames.Count == 0)
        {
            Log.Info("[PERF] SlowFrameSummary count=0");
            return;
        }
        var sortedSlow = _perfSlowFrames.ToArray();
        Array.Sort(sortedSlow);
        var slowP50 = sortedSlow[(int)(sortedSlow.Length * 0.50)];
        var slowP95Idx = (int)(sortedSlow.Length * 0.95);
        if (slowP95Idx >= sortedSlow.Length) slowP95Idx = sortedSlow.Length - 1;
        var slowP95 = sortedSlow[slowP95Idx];
        var slowMax = sortedSlow[sortedSlow.Length - 1];
        Log.Info("[PERF] SlowFrameSummary count=" + sortedSlow.Length + " p50=" + slowP50 + "ms p95=" + slowP95 + "ms max=" + slowMax + "ms logged=" + _perfSlowFrameLogCount);
    }

    protected override async void OnLoaded(RoutedEventArgs e)
    {
        base.OnLoaded(e);
        try
        {
            if (DataContext is LibraryViewModel vm)
            {
                var perfSw = Stopwatch.StartNew();
                Log.Info("[LibraryView] OnLoaded -> vm.LoadAsync");
                await vm.LoadAsync();
                Log.Info("[PERF] OnLoaded vm.LoadAsync=" + perfSw.ElapsedMilliseconds + "ms");
            }
        }
        catch (Exception ex) { Log.Exception("[LibraryView] OnLoaded failed", ex); }
    }

    private async void OnScanClick(object? sender, RoutedEventArgs e)
    {
        try
        {
            Log.Info("[LibraryView] OnScanClick begin");
            if (DataContext is not LibraryViewModel vm) return;
            var topLevel = TopLevel.GetTopLevel(this);
            if (topLevel?.StorageProvider is null) return;

            var folders = await topLevel.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = App.Loc?.Get("Library.ScanFolderTitle") ?? "Select source folder",
                AllowMultiple = true,
            });
            Log.Info("[LibraryView] OnScanClick folders=" + folders.Count);
            if (folders.Count == 0) return;

            var paths = folders
                .Select(f => f.TryGetLocalPath())
                .Where(p => !string.IsNullOrEmpty(p))
                .Cast<string>()
                .ToList();
            if (paths.Count == 0) return;

            await vm.ScanAsync(paths);
        }
        catch (Exception ex) { Log.Exception("[LibraryView] OnScanClick failed", ex); }
    }

    private void OnTagSelectionChanged(object? sender, Avalonia.Controls.SelectionChangedEventArgs e)
    {
        if (sender is Avalonia.Controls.TreeView tv && tv.SelectedItem is MiniCodex.App.ViewModels.TagNodeViewModel node)
        {
            if (DataContext is MiniCodex.App.ViewModels.LibraryViewModel vm && vm.SelectedTag != node)
            {
                vm.SelectedTag = node;
            }
        }
    }

    // ============================================================
    // Multi-select (0.5.6b.2)
    // ============================================================

    private void OnCardsPointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (e.Handled) return;
        if (DataContext is not LibraryViewModel vm) return;
        if (CardsHost == null) return;

        var point = e.GetCurrentPoint(CardsHost);
        var tile = FindAncestor<ModelCardTile>(e.Source as Visual);

        // Right-click: sync selection to the clicked card if not selected.
        if (point.Properties.IsRightButtonPressed)
        {
            if (tile != null && tile.DataContext is ModelCardViewModel rc && !rc.IsSelected)
            {
                vm.ClearSelection();
                rc.IsSelected = true;
                vm.RefreshSelectionCollections();
            }
            return; // let context menu open
        }

        if (!point.Properties.IsLeftButtonPressed) return;

        // Card click (single / Ctrl / Shift / double for open)
        if (tile != null && tile.DataContext is ModelCardViewModel card)
        {
            var isCtrl = (e.KeyModifiers & KeyModifiers.Control) != 0;
            var isShift = (e.KeyModifiers & KeyModifiers.Shift) != 0;

            var now = DateTime.UtcNow;
            if (!isCtrl && !isShift
                && ReferenceEquals(card, _lastClickedCard)
                && (now - _lastClickTime).TotalMilliseconds < 400)
            {
                _lastClickedCard = null;
                _lastClickTime = DateTime.MinValue;
                if (card.OpenCommand.CanExecute(null)) card.OpenCommand.Execute(null);
                e.Handled = true;
                return;
            }
            _lastClickedCard = card;
            _lastClickTime = now;

            vm.OnCardClicked(card, isCtrl, isShift);
            e.Handled = true;
            return;
        }

        // Empty space: start rubber band
        _rubberActive = true;
        _rubberStart = point.Position;
        _rubberCurrent = _rubberStart;
        _rubberWasDragged = false;
        _rubberAdditive = (e.KeyModifiers & KeyModifiers.Control) != 0;
        _rubberOriginalSelection = new HashSet<ModelCardViewModel>(vm.SelectedCards);

        if (!_rubberAdditive)
        {
            foreach (var c in vm.Cards) c.IsSelected = false;
            vm.RefreshSelectionCollections();
        }

        e.Pointer.Capture(CardsHost);
        e.Handled = true;
    }

    private void OnCardsPointerMoved(object? sender, PointerEventArgs e)
    {
        if (!_rubberActive) return;
        if (DataContext is not LibraryViewModel vm) return;
        if (CardsHost == null || SelectionRect == null) return;

        _rubberCurrent = e.GetPosition(CardsHost);
        var dx = Math.Abs(_rubberCurrent.X - _rubberStart.X);
        var dy = Math.Abs(_rubberCurrent.Y - _rubberStart.Y);
        if (dx > 3 || dy > 3) _rubberWasDragged = true;
        if (!_rubberWasDragged) return;

        var rect = new Rect(
            Math.Min(_rubberStart.X, _rubberCurrent.X),
            Math.Min(_rubberStart.Y, _rubberCurrent.Y),
            dx, dy);

        Canvas.SetLeft(SelectionRect, rect.X);
        Canvas.SetTop(SelectionRect, rect.Y);
        SelectionRect.Width = rect.Width;
        SelectionRect.Height = rect.Height;
        SelectionRect.IsVisible = true;

        UpdateRubberSelection(vm, rect);
    }

    private void UpdateRubberSelection(LibraryViewModel vm, Rect rubberRect)
    {
        if (CardsHost == null) return;

        var intersecting = new HashSet<ModelCardViewModel>();
        foreach (var tile in CardsHost.GetVisualDescendants().OfType<ModelCardTile>())
        {
            if (tile.DataContext is not ModelCardViewModel card) continue;
            var topLeft = tile.TranslatePoint(new Point(0, 0), CardsHost);
            if (topLeft == null) continue;
            var tileRect = new Rect(topLeft.Value, tile.Bounds.Size);
            if (tileRect.Intersects(rubberRect))
                intersecting.Add(card);
        }

        foreach (var card in vm.Cards)
        {
            card.IsSelected = _rubberAdditive
                ? _rubberOriginalSelection.Contains(card) || intersecting.Contains(card)
                : intersecting.Contains(card);
        }
        vm.RefreshSelectionCollections();
    }

    private void OnCardsPointerReleased(object? sender, PointerReleasedEventArgs e)
    {
        if (!_rubberActive) return;
        _rubberActive = false;
        e.Pointer.Capture(null);

        if (SelectionRect != null)
        {
            SelectionRect.IsVisible = false;
            SelectionRect.Width = 0;
            SelectionRect.Height = 0;
        }

        if (DataContext is LibraryViewModel vm)
        {
            if (!_rubberWasDragged && !_rubberAdditive)
            {
                vm.ClearSelection();
            }
            else
            {
                vm.RefreshSelectionCollections();
            }
        }
        e.Handled = true;
    }

    private static T? FindAncestor<T>(Visual? visual) where T : Visual
    {
        var current = visual;
        while (current != null)
        {
            if (current is T t) return t;
            current = current.GetVisualParent();
        }
        return null;
    }

    private static T? FindVisualChild<T>(Visual? parent) where T : Visual
    {
        if (parent == null) return null;
        foreach (var child in parent.GetVisualChildren())
        {
            if (child is T t) return t;
            var res = FindVisualChild<T>(child);
            if (res != null) return res;
        }
        return null;
    }
}