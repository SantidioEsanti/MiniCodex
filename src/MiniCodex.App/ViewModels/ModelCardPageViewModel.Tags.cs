// ModelCardPageViewModel.Tags.cs - Tags domain (partial class)
using System.Collections.ObjectModel;
using System.Threading;
using System.Threading.Tasks;

namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // Tag UI text
    public string TagPlaceholderText => Loc("Card.Tags.Placeholder", "Enter tag...");
    public string AddTagButtonText => Loc("Card.Tags.Add", "Add");
    public string EmptyTagsText => Loc("Card.Tags.Empty", "No tags yet");

    // Tag state
    public ObservableCollection<TagRowViewModel> TagRows { get; } = new();
    public ObservableCollection<string> TagCandidates { get; } = new();
    private string _newTagName = string.Empty;
    public string NewTagName { get => _newTagName; set { _newTagName = value; Raise(); } }

    // ---------- Tags ----------

    private async Task ReloadTagsAsync(CancellationToken ct)
    {
        if (AppServices.TagService == null) return;
        try
        {
            TagRows.Clear();
            var tags = await AppServices.TagService.GetTagsForModelAsync(Model.Id, ct);
            foreach (var t in tags) TagRows.Add(new TagRowViewModel(t, OnRemoveTagAsync));
        }
        catch { }
    }

    private async Task RefreshTagCandidatesAsync(CancellationToken ct = default)
    {
        if (AppServices.TagService == null) return;
        try
        {
            var all = await AppServices.TagService.GetAllWithUsageAsync(ct);
            TagCandidates.Clear();
            foreach (var t in all) TagCandidates.Add(t.Name);
        }
        catch { }
    }

    private async Task AddTagAsync()
    {
        if (AppServices.TagService == null) return;
        if (string.IsNullOrWhiteSpace(NewTagName)) return;
        try
        {
            await AppServices.TagService.AddToModelAsync(Model.Id, NewTagName.Trim());
            NewTagName = string.Empty;
            await ReloadTagsAsync(CancellationToken.None);
            await RefreshTagCandidatesAsync();
        }
        catch { }
    }

    private async Task OnRemoveTagAsync(TagRowViewModel row)
    {
        if (AppServices.TagService == null) return;
        try { await AppServices.TagService.RemoveFromModelAsync(Model.Id, row.Tag.Id); TagRows.Remove(row); }
        catch { }
    }
}