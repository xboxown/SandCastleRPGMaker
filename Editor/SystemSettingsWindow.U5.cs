using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// System Settings > Ultima 5 Command Keys (ultima5.txt C7 / D5, the user): an Ultima 5 game's commands aren't built into the
/// engine - each key (S, P, J, K, Z... any key, any name) runs a Common Event made of event commands (Search, Push, Jimmy,
/// Klimb, Ztats... a template a new project gets, yours to change, rename or delete). Walking (the arrows) is the engine's.
/// </summary>
public partial class SystemSettingsWindow
{
    private FrameworkElement BuildU5CommandKeysTab()
    {
        var keys = _settings.Ultima6.U5CommandKeys;
        var root = new StackPanel { Margin = new Thickness(12) };
        root.Children.Add(new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8),
            Text = "Each key runs a Common Event (Tools > Common Events) as the main character - it takes a turn, as a step does. " +
                   "Search, Push, Jimmy, Klimb, Look, Get, Ztats... are made of event commands, so you can change them, rename them, delete them or add your own. " +
                   "A key here comes before the engine's own (Talk, Attack...) . Keys: a letter (S), a digit, F1-F12, or with Ctrl / Shift / Alt (Ctrl+S)."
        });
        var rows = new StackPanel();
        void Draw()
        {
            rows.Children.Clear();
            var commons = new List<CommonEventDefinition> { new CommonEventDefinition { Id = -1, Name = "(none)" } };
            commons.AddRange(_settings.CommonEvents);
            foreach (var ck in keys.ToList())
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4) };
                var key = new TextBox { Text = ck.Key, Width = 80, Margin = new Thickness(0, 0, 6, 0), ToolTip = "The key: S, Ctrl+S, F5..." };
                key.TextChanged += (_, _) => ck.Key = key.Text.Trim();
                var name = new TextBox { Text = ck.Name, Width = 160, Margin = new Thickness(0, 0, 6, 0), ToolTip = "Its name (shown in the text area when it runs, as Ultima 5's \"Search...\")" };
                name.TextChanged += (_, _) => ck.Name = name.Text;
                var common = new ComboBox { Width = 240, ItemsSource = commons, DisplayMemberPath = "Name", Margin = new Thickness(0, 0, 6, 0) };
                common.SelectedItem = commons.FirstOrDefault(c => c.Id == ck.CommonEventId) ?? commons[0];
                common.SelectionChanged += (_, _) => ck.CommonEventId = (common.SelectedItem as CommonEventDefinition)?.Id ?? -1;
                var delete = new Button { Content = "Delete", Padding = new Thickness(6, 1, 6, 1) };
                delete.Click += (_, _) => { keys.Remove(ck); Draw(); };
                row.Children.Add(key);
                row.Children.Add(name);
                row.Children.Add(common);
                row.Children.Add(delete);
                rows.Children.Add(row);
            }
            if (keys.Count == 0) rows.Children.Add(new TextBlock { Text = "(no command keys yet)", Opacity = 0.7 });
        }
        var header = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4) };
        header.Children.Add(new TextBlock { Text = "Key", Width = 86, FontWeight = FontWeights.Bold });
        header.Children.Add(new TextBlock { Text = "Name", Width = 166, FontWeight = FontWeights.Bold });
        header.Children.Add(new TextBlock { Text = "Common Event", FontWeight = FontWeights.Bold });
        root.Children.Add(header);
        root.Children.Add(rows);
        var add = new Button { Content = "Add a command key", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 6, 0, 0) };
        add.Click += (_, _) => { keys.Add(new U5CommandKey()); Draw(); };
        root.Children.Add(add);
        Draw();
        return new ScrollViewer { Content = root, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    }
}
