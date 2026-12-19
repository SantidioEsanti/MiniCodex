// ModelCardPageViewModel.Localization.cs - Localized label getters (partial class)
namespace MiniCodex.App.ViewModels;

public partial class ModelCardPageViewModel
{
    // ---------- Status labels ----------
    public string StatusPlannedLabel => Loc("Library.Status.Planned", "Planned");
    public string StatusPrintedLabel => Loc("Library.Status.Printed", "Printed");
    public string StatusPaintedLabel => Loc("Library.Status.Painted", "Painted");

    // ---------- Card action / tab / field labels ----------
    public string BackButtonText => Loc("Card.Actions.Back", "\u2190 Back");    public string SaveButtonText => Loc("Card.Actions.Save", "Save");
    public string ResetOrientationText => Loc("Card.Actions.ResetOrientation", "Reset");
    public string SaveOrientationText => Loc("Card.Actions.SaveOrientation", "Save orientation");
    public string RegeneratePreviewsText => Loc("Card.Actions.RegeneratePreviews", "Regenerate previews");
    public string TabInfoHeader => Loc("Card.Tabs.Info", "Info");
    public string TabFilesHeader => Loc("Card.Tabs.Files", "Files");
    public string TabAssociationsHeader => Loc("Card.Tabs.Associations", "Associations");
    public string TabTagsHeader => Loc("Card.Tabs.Tags", "Tags");
    public string TabScaleHeader => Loc("Card.Tabs.Scale", "Scale");
    public string TabNotesHeader => Loc("Card.Tabs.Notes", "Notes");
    public string LabelTitle => Loc("Card.Fields.Title", "Title");
    public string LabelAuthor => Loc("Card.Fields.Author", "Author");
    public string LabelSourceUrl => Loc("Card.Fields.SourceUrl", "Source URL");
    public string LabelStatus => Loc("Card.Fields.Status", "Status");
    public string LabelDifficulty => Loc("Card.Fields.Difficulty", "Difficulty");
    public string LabelMinLambert => Loc("Card.View.MinLambert", "Shadow softness");
    public string LabelWireframe => Loc("Card.View.Wireframe", "Wireframe");
}