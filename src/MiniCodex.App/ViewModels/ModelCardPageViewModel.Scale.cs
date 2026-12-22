// ModelCardPageViewModel.Scale.cs - Scale domain (partial class)
using System.Collections.ObjectModel;
using System.Globalization;
using MiniCodex.Core.Models;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Scale ----------
    // ---------- Scale input mode (Iteration 4.1) ----------
    private bool _fromRealHeight = true;
    public bool FromRealHeight
    {
        get => _fromRealHeight;
        set
        {
            if (_fromRealHeight == value) return;
            _fromRealHeight = value;
            Raise();
            Raise(nameof(FromModelHeight));
            Raise(nameof(IsRealHeightInputEnabled));
            Raise(nameof(IsModelHeightInputEnabled));
        }
    }
    public bool FromModelHeight
    {
        get => !_fromRealHeight;
        set
        {
            if (_fromRealHeight == !value) return;
            FromRealHeight = !value;
        }
    }
    public bool IsRealHeightInputEnabled => _fromRealHeight;
    public bool IsModelHeightInputEnabled => !_fromRealHeight;

    public string ScaleModeLabel => Loc("Card.Scale.ModeLabel", "Scale input mode");
    public string ScaleModeFromRealHeightLabel => Loc("Card.Scale.ModeFromRealHeight", "From real height");
    public string ScaleModeFromModelHeightLabel => Loc("Card.Scale.ModeFromModelHeight", "From model height");

    private string _prototypeType = "any";
    public string PrototypeType
    {
        get => _prototypeType;
        set { if (_prototypeType != value) { _prototypeType = value; Raise(); RefreshScaleChoices(); } }
    }

    public ObservableCollection<string> PrototypeTypeChoices { get; } = new() { "any", "figure", "vehicle", "building", "ship" };
    public ObservableCollection<ScalePreset> ScaleChoices { get; } = new();

    private static readonly ScalePreset _customPreset = new ScalePreset("custom", "Custom", 0f);
    private ScalePreset? _selectedScale;
    public ScalePreset? SelectedScale
    {
        get => _selectedScale ?? _customPreset;
        set
        {
            var effectiveCurrent = _selectedScale ?? _customPreset;
            if (Equals(effectiveCurrent, value)) return;
            _selectedScale = (value != null && value.Denominator > 0) ? value : null;
            if (_selectedScale != null && _manualScaleText.Length > 0)
            {
                _manualScaleText = string.Empty;
                Raise(nameof(ManualScaleText));
                ScaleStatus = string.Empty;
            }
            Raise();
            Raise(nameof(SelectedScaleLabel));
            OnScaleChanged();
        }
    }

    public string SelectedScaleLabel => SelectedScale?.Label ?? "";
    public string ApplyManualScaleTooltip => Loc("Card.Scale.ApplyTooltip", "Apply manual scale (recalculate heights)");

    private string _manualScaleText = string.Empty;
    public string ManualScaleText
    {
        get => _manualScaleText;
        set { if (_manualScaleText != value) { _manualScaleText = value; Raise(); } }
    }

    private string _realHeightMmText = string.Empty;
    public string RealHeightMmText
    {
        get => _realHeightMmText;
        set
        {
            if (_realHeightMmText == value) return;
            _realHeightMmText = value;
            Raise();
            if (_updatingHeights) return;
            if (float.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var mm)
                && mm > 0 && TryGetDenom(out var d))
            {
                var mh = ScaleCatalog.CalculateModelHeightMm(mm, d);
                if (mh != null) SetHeightsInternal(null, mh.Value);
            }
            ScheduleSave();
        }
    }

    private string _modelHeightMmText = string.Empty;
    public string ModelHeightMmText
    {
        get => _modelHeightMmText;
        set
        {
            if (_modelHeightMmText == value) return;
            _modelHeightMmText = value;
            Raise();
            if (_updatingHeights) return;
            if (float.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var mm)
                && mm > 0 && TryGetDenom(out var d))
            {
                var ph = ScaleCatalog.CalculatePrototypeHeightMm(mm, d);
                if (ph != null) SetHeightsInternal(ph.Value, null);
            }
            ScheduleSave();
        }
    }

    private bool _updatingHeights;

    private string _scaleStatus = string.Empty;
    public string ScaleStatus { get => _scaleStatus; private set { _scaleStatus = value; Raise(); } }

    // ---------- Scale methods ----------

    private void RefreshScaleChoices()
    {
        var current = _selectedScale?.Label;
        ScaleChoices.Clear();
        foreach (var s in ScaleCatalog.ForPrototype(_prototypeType)) ScaleChoices.Add(s);
        ScaleChoices.Add(_customPreset);
        _selectedScale = current != null
            ? ScaleChoices.FirstOrDefault(s => s.Label == current)
            : (string.IsNullOrWhiteSpace(_manualScaleText) ? ScaleChoices.FirstOrDefault() : null);
        Raise(nameof(SelectedScale));
        Raise(nameof(SelectedScaleLabel));
    }

    private void OnScaleChanged()
    {
        if (_updatingHeights) return;
        if (_fromRealHeight)
        {
            if (float.TryParse(_realHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var realMm)
                && realMm > 0 && TryGetDenom(out var d))
            {
                var mh = ScaleCatalog.CalculateModelHeightMm(realMm, d);
                if (mh != null) SetHeightsInternal(null, mh.Value);
            }
        }
        else
        {
            if (float.TryParse(_modelHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var modelMm)
                && modelMm > 0 && TryGetDenom(out var d))
            {
                var ph = ScaleCatalog.CalculatePrototypeHeightMm(modelMm, d);
                if (ph != null) SetHeightsInternal(ph.Value, null);
            }
        }
        ScheduleSave();
    }

    private void ApplyManualScale()
    {
        var m = ScaleCatalog.ParseManual(_manualScaleText);
        if (!m.HasValue) { ScaleStatus = Loc("Card.Scale.InvalidManual", "Invalid scale format"); return; }
        _selectedScale = null;
        Raise(nameof(SelectedScale));
        Raise(nameof(SelectedScaleLabel));
        ScaleStatus = string.Format(Loc("Card.Scale.AppliedFormat", "Applied: 1:{0}"), m.Value.ToString("0.##", CultureInfo.InvariantCulture));
        OnScaleChanged();
    }

    private bool TryGetDenom(out float denom)
    {
        if (_selectedScale != null && _selectedScale.Denominator > 0) { denom = _selectedScale.Denominator; return true; }
        var m = ScaleCatalog.ParseManual(_manualScaleText);
        if (m.HasValue) { denom = m.Value; return true; }
        denom = 0; return false;
    }

    private void SetHeightsInternal(float? realMm, float? modelMm)
    {
        _updatingHeights = true;
        try
        {
            if (realMm.HasValue) RealHeightMmText = realMm.Value.ToString("F2", CultureInfo.InvariantCulture);
            if (modelMm.HasValue) ModelHeightMmText = modelMm.Value.ToString("F2", CultureInfo.InvariantCulture);
        }
        finally { _updatingHeights = false; }
    }
}