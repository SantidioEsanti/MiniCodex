using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;
using MiniCodex.App.Services;
using MiniCodex.Data;
using MiniCodex.App.Views;

namespace MiniCodex.App;

public partial class App : Application
{
    public static AppPaths Paths { get; private set; } = null!;
    public static LocalizationService Loc { get; private set; } = null!;
    public static ThemeService Theme { get; private set; } = null!;

    public override void Initialize() => AvaloniaXamlLoader.Load(this);

    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            Paths = new AppPaths();
            Paths.EnsureCreated();

            Loc = new LocalizationService(Paths, "en");
            Loc.LoadInitial();

            Theme = new ThemeService(this);

            DatabaseInitializer.InitializeAsync(Paths.LibraryDb).GetAwaiter().GetResult();
            AppServices.Init(Paths);


            desktop.MainWindow = new MainWindow();
        }
        base.OnFrameworkInitializationCompleted();
    }
}