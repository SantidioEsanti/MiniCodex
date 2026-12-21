// ModelCardPageViewModel.ThreeDViewer.cs - 3D viewer, orientation, previews regeneration (partial class)
using System.Globalization;
using MiniCodex.Core.Models;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- 3D viewer / orientation state ----------

    private float _minLambert = 0.45f;
    public float MinLambertValue
    {
        get => _minLambert;
        set
        {
            if (Math.Abs(_minLambert - value) < 0.001f) return;
            _minLambert = value;
            Raise();
            Raise(nameof(MinLambertValueText));
            _ = SaveSettingAsync("Render.MinLambert", value.ToString("F2", CultureInfo.InvariantCulture));
        }
    }
    public string MinLambertValueText => _minLambert.ToString("F2", CultureInfo.InvariantCulture);

    private bool _wireframeMode;
    public bool WireframeMode
    {
        get => _wireframeMode;
        set { if (_wireframeMode != value) { _wireframeMode = value; Raise(); } }
    }

    private float _viewerYaw = 180f;
    public float ViewerYaw
    {
        get => _viewerYaw;
        set { if (Math.Abs(_viewerYaw - value) > 0.001f) { _viewerYaw = value; Raise(); } }
    }

    private float _viewerPitch = 15f;
    public float ViewerPitch
    {
        get => _viewerPitch;
        set { if (Math.Abs(_viewerPitch - value) > 0.001f) { _viewerPitch = value; Raise(); } }
    }

    private string _orientationStatusText = string.Empty;
    public string OrientationStatusText
    {
        get => _orientationStatusText;
        private set { _orientationStatusText = value; Raise(); }
    }

    private bool _isRegenerating;
    public bool IsRegenerating
    {
        get => _isRegenerating;
        private set { _isRegenerating = value; Raise(); Raise(nameof(CanRegeneratePreviews)); }
    }

    public bool CanRegeneratePreviews => !_isRegenerating && !string.IsNullOrEmpty(MeshFilePath);

    private ThreeDViewState _threeDViewState = ThreeDViewState.FileNotChosen;
    public ThreeDViewState ThreeDViewState
    {
        get => _threeDViewState;
        set { _threeDViewState = value; Raise(); Raise(nameof(ThreeDStatusText)); Raise(nameof(ThreeDStatusVisible)); }
    }

    private string? _threeDErrorMessage;
    public string? ThreeDErrorMessage
    {
        get => _threeDErrorMessage;
        set { _threeDErrorMessage = value; Raise(); Raise(nameof(ThreeDStatusText)); }
    }

    public string ThreeDStatusText => ThreeDViewState switch
    {
        ThreeDViewState.Loading => Loc("Card.ThreeD.Loading", "Loading 3D..."),
        ThreeDViewState.FileNotChosen => Loc("Card.ThreeD.FileNotChosen", "No model file selected"),
        ThreeDViewState.ParseFailed => Loc("Card.ThreeD.ParseFailed", "Failed to parse model"),
        ThreeDViewState.Error => Loc("Card.ThreeD.ErrorPrefix", "Error: ") + (ThreeDErrorMessage ?? ""),
        _ => string.Empty,
    };
    public bool ThreeDStatusVisible => ThreeDViewState != ThreeDViewState.Loaded;

    // ---------- 3D viewer / orientation methods ----------

    private async Task SaveOrientationAsync()
    {
        try
        {
            var o = new ModelOrientation { Yaw = ViewerYaw, Pitch = ViewerPitch };
            Model.OrientationJson = o.Serialize();
            await _models.UpsertAsync(Model);
            OrientationStatusText = Loc("Card.Orientation.Saved", "Orientation saved");
        }
        catch (Exception ex)
        {
            OrientationStatusText = Loc("Card.Status.ErrorPrefix", "Error: ") + ex.Message;
        }
    }

    private void ResetOrientation()
    {
        ViewerYaw = 180f;
        ViewerPitch = 15f;
        OrientationStatusText = string.Empty;
    }

    private async Task RegeneratePreviewsAsync()
    {
        if (AppServices.PreviewGenerator == null) return;
        if (string.IsNullOrEmpty(MeshFilePath)) return;
        if (IsRegenerating) return;
        try
        {
            IsRegenerating = true;
            OrientationStatusText = Loc("Card.Status.Regenerating", "Regenerating...");

            var o = new ModelOrientation { Yaw = ViewerYaw, Pitch = ViewerPitch };
            Model.OrientationJson = o.Serialize();
            await _models.UpsertAsync(Model);

            var yawOff = ViewerYaw - 180f;
            var pitchOff = ViewerPitch - 15f;

            await AppServices.PreviewGenerator.EnsurePreviewsAsync(
                Model.Id, MeshFilePath, Model.UpdatedAt, yawOff, pitchOff, true);

            OrientationStatusText = Loc("Card.Status.Regenerated", "Previews updated");
            PreviewsRegenerated?.Invoke(this, Model.Id);
        }
        catch (Exception ex)
        {
            OrientationStatusText = Loc("Card.Status.ErrorPrefix", "Error: ") + ex.Message;
        }
        finally { IsRegenerating = false; }
    }
}