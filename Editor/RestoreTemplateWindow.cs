using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Tools > Restore Template (Engine/ProjectTemplates.cs): the templates of this project's mode, piece by piece. What you are missing
/// is ticked - Restore puts it in (and anything it needs). What you have is never touched; its Reset puts that one piece back to the
/// template's own, after asking.
/// </summary>
public sealed class RestoreTemplateWindow : Window
{
    private readonly ProjectTemplates.Project _project;
    private readonly string _style;
    private readonly Action _changed;
    private readonly StackPanel _list = new();
    private readonly List<(CheckBox Box, ProjectTemplates.Piece Piece)> _boxes = new();

    public RestoreTemplateWindow(string style, SystemSettings settings, ObjectDatabase objects, Action changed)
    {
        _style = style;
        _project = new ProjectTemplates.Project(settings, objects);
        _changed = changed;
        Title = "Restore Template";
        Width = 640;
        Height = 640;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ShowInTaskbar = false;
        var root = new DockPanel { Margin = new Thickness(10) };
        var intro = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8),
            Text = "The templates this kind of project starts with. What you are missing is ticked: Restore puts it back (with anything it needs). " +
                   "What you have - even changed - is never touched; your keys, party size and the systems in use stay yours. " +
                   "Reset puts one piece back to the template's own (what you changed in it is lost; an object keeps its sprite)."
        };
        DockPanel.SetDock(intro, Dock.Top);
        root.Children.Add(intro);
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 8, 0, 0) };
        var restore = new Button { Content = "Restore the ticked", Padding = new Thickness(12, 3, 12, 3), Margin = new Thickness(0, 0, 6, 0) };
        restore.Click += (_, _) => RestoreTicked();
        var close = new Button { Content = "Close", IsCancel = true, Padding = new Thickness(12, 3, 12, 3) };
        buttons.Children.Add(restore);
        buttons.Children.Add(close);
        DockPanel.SetDock(buttons, Dock.Bottom);
        root.Children.Add(buttons);
        root.Children.Add(new ScrollViewer { Content = _list, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Content = root;
        Build();
    }

    private void Build()
    {
        _list.Children.Clear();
        _boxes.Clear();
        var templates = ProjectTemplates.For(_style);
        if (templates.Count == 0)
        {
            _list.Children.Add(new TextBlock { TextWrapping = TextWrapping.Wrap, Text = "This kind of project has no templates yet (they come as they are made: Ultima 5 and Ultima 6 have them now)." });
            return;
        }
        foreach (var template in templates)
        {
            var group = new StackPanel();
            group.Children.Add(new TextBlock { Text = template.Description, TextWrapping = TextWrapping.Wrap, Opacity = 0.75, Margin = new Thickness(0, 0, 0, 4) });
            foreach (var piece in template.Pieces)
            {
                bool have = piece.Have(_project);
                var row = new DockPanel { Margin = new Thickness(0, 1, 0, 1) };
                var box = new CheckBox { IsChecked = !have, IsEnabled = !have, VerticalAlignment = VerticalAlignment.Center,
                    Content = $"{piece.Name}   - {piece.What}{(have ? "   (you have it)" : "")}" };
                if (piece.Reset is not null && have)
                {
                    var reset = new Button { Content = "Reset to template", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(6, 0, 0, 0) };
                    reset.Click += (_, _) => ResetOne(piece);
                    DockPanel.SetDock(reset, Dock.Right);
                    row.Children.Add(reset);
                }
                row.Children.Add(box);
                group.Children.Add(row);
                if (!have) _boxes.Add((box, piece));
            }
            _list.Children.Add(new GroupBox { Header = template.Name, Content = group, Margin = new Thickness(0, 0, 0, 8), Padding = new Thickness(6) });
        }
    }

    private void RestoreTicked()
    {
        var picked = _boxes.Where(b => b.Box.IsChecked == true).Select(b => b.Piece).ToList();
        if (picked.Count == 0) { MessageBox.Show(this, "Nothing is ticked - you have everything, or nothing was picked.", Title); return; }
        if (MessageBox.Show(this, "Restore these?\n\n" + string.Join("\n", picked.Select(p => "  " + p.Name)) + "\n\nNothing you have is changed.", Title, MessageBoxButton.OKCancel, MessageBoxImage.Question) != MessageBoxResult.OK) return;
        var copier = new ProjectTemplates.Copier(_project, ProjectTemplates.ScratchFor(_style));
        foreach (var piece in picked) if (!piece.Have(_project)) piece.Restore(copier);
        _changed();
        MessageBox.Show(this, "Restored:\n\n" + string.Join("\n", copier.Added.Distinct().Select(a => "  " + a)) + "\n\nSave the project to keep them.", Title);
        Build();
    }

    private void ResetOne(ProjectTemplates.Piece piece)
    {
        if (MessageBox.Show(this, $"Put \"{piece.Name}\" back to the template's own?\n\nWhat you changed in it is lost (an object keeps its sprite). Nothing else changes.", Title,
                MessageBoxButton.OKCancel, MessageBoxImage.Warning) != MessageBoxResult.OK) return;
        var copier = new ProjectTemplates.Copier(_project, ProjectTemplates.ScratchFor(_style));
        piece.Reset!(copier);
        _changed();
        MessageBox.Show(this, $"\"{piece.Name}\" is the template's own again." + (copier.Added.Count > 0 ? "\n\nAlso put in (it needs them):\n" + string.Join("\n", copier.Added.Distinct().Select(a => "  " + a)) : "") + "\n\nSave the project to keep it.", Title);
        Build();
    }
}
