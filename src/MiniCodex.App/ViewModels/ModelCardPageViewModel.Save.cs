// ModelCardPageViewModel.Save.cs - Save debounce + autosave (partial class)
using System.Globalization;
using MiniCodex.Core.Logging;
using MiniCodex.Core.Services;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Save state ----------
    private CancellationTokenSource? _saveDebounceCts;

    private SaveState _saveState = SaveState.None;
    public SaveState SaveState
    {
        get => _saveState;
        private set { _saveState = value; Raise(); Raise(nameof(SaveStatusText)); }
    }

    private string? _saveErrorMessage;
    public string? SaveErrorMessage
    {
        get => _saveErrorMessage;
        private set { _saveErrorMessage = value; Raise(); Raise(nameof(SaveStatusText)); }
    }

    public string SaveStatusText => SaveState switch
    {
        SaveState.Saved => Loc("Card.Status.Saved", "Saved"),
        SaveState.Error => Loc("Card.Status.ErrorPrefix", "Error: ") + (SaveErrorMessage ?? ""),
        _ => string.Empty,
    };

    // ---------- Save debounce ----------

    private void ScheduleSave()
    {
        _saveDebounceCts?.Cancel();
        _saveDebounceCts = new CancellationTokenSource();
        _ = DebouncedSaveAsync(_saveDebounceCts.Token);
    }

    private async Task DebouncedSaveAsync(CancellationToken ct)
    {
        try
        {
            await Task.Delay(500, ct);
            await SaveAsync();
        }
        catch (OperationCanceledException) { }
        catch (Exception ex) { Log.Exception("[ModelCardPageViewModel] autosave failed", ex); }
    }

    // ---------- Save ----------

    private async Task SaveAsync()
    {
        try
        {
            Model.Title = string.IsNullOrWhiteSpace(Title) ? "Untitled" : Title;
            Model.Author = NullIfEmpty(Author);
            Model.SourceUrl = NullIfEmpty(SourceUrl);
            Model.Status = NullIfEmpty(Status);
            Model.Difficulty = _difficultyValue > 0 ? (int?)_difficultyValue : null;
            Model.Notes = NullIfEmpty(Notes);

            if (float.TryParse(_realHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var rh) && rh > 0)
                Model.RealHeightMm = rh;
            else
                Model.RealHeightMm = null;

            if (float.TryParse(_modelHeightMmText, NumberStyles.Float, CultureInfo.InvariantCulture, out var mh) && mh > 0)
                Model.ModelHeightMm = mh;
            else
                Model.ModelHeightMm = null;

            if (_selectedScale != null) Model.ScaleRatio = _selectedScale.Label;
            else if (ScaleCatalog.ParseManual(_manualScaleText) is float dm)
                Model.ScaleRatio = "1:" + dm.ToString("0.##", CultureInfo.InvariantCulture);
            else
                Model.ScaleRatio = null;

            await _models.UpsertAsync(Model);
            SaveErrorMessage = null;
            SaveState = SaveState.Saved;
        }
        catch (Exception ex) { SaveErrorMessage = ex.Message; SaveState = SaveState.Error; }
    }
}