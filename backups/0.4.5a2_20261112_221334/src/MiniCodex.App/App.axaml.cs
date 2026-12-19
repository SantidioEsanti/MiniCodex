using System;
using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;
using Avalonia.Threading;
using MiniCodex.App.Services;
using MiniCodex.App.Views;
using MiniCodex.Core.Logging;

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
            Dispatcher.UIThread.UnhandledException += (s, e) =>
            {
                Log.Exception("[Dispatcher.UIThread.UnhandledException]", e.Exception);
                e.Handled = false;
            };

            Paths = new AppPaths();
            Paths.EnsureCreated();

            Loc = new LocalizationService(Paths, "en");
            Loc.LoadInitial();
            Log.Info("[App] language=" + Loc.Current);

            Theme = new ThemeService(this);

            desktop.MainWindow = new MainWindow();
        }
        base.OnFrameworkInitializationCompleted();
    }
}