using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace MiniCodex.App.ViewModels;

public class TagNodeViewModel : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;
    private void Raise([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    public string Id { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
    public string? ParentId { get; set; }
    
    private int _usageCount;
    public int UsageCount
    {
        get => _usageCount;
        set { _usageCount = value; Raise(); }
    }

    public ObservableCollection<TagNodeViewModel> Children { get; } = new();

    private bool _isExpanded = true;
    public bool IsExpanded
    {
        get => _isExpanded;
        set { _isExpanded = value; Raise(); }
    }

    public override bool Equals(object? obj) => obj is TagNodeViewModel other && Id == other.Id;
    public override int GetHashCode() => Id.GetHashCode();
}