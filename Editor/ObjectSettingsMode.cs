using System.Windows;
using System.Windows.Controls;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Object Editor's "Settings..." popup (the user, 2026-12-26): the Container / Book editor opened on the one object already
/// chosen - no list box on the left, no toolbar (New / Delete / the database files): just its settings, titled for it.
/// </summary>
internal static class ObjectSettingsMode
{
    public static void Apply(Window window, ListBox list, string name)
    {
        if (list.Parent is FrameworkElement listPane)
        {
            listPane.Visibility = Visibility.Collapsed;
            if (listPane.Parent is Grid grid && grid.ColumnDefinitions.Count > 0) grid.ColumnDefinitions[0].Width = new GridLength(0);
        }
        foreach (var bar in Find<ToolBar>(window)) bar.Visibility = Visibility.Collapsed;
        if (list.Items.Count > 0) list.SelectedIndex = 0;
        window.Title = $"{name} - Settings";
    }

    private static IEnumerable<T> Find<T>(DependencyObject d) where T : DependencyObject
    {
        foreach (var c in LogicalTreeHelper.GetChildren(d).OfType<DependencyObject>())
        {
            if (c is T t) yield return t;
            foreach (var x in Find<T>(c)) yield return x;
        }
    }
}
