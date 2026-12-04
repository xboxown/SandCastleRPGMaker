using System.Windows;

namespace SandcastleRpgMaker.Editor;

/// <summary>Tools > Restore Template (RestoreTemplateWindow, Engine/ProjectTemplates.cs).</summary>
public partial class MainWindow
{
    private void RestoreTemplateMenuItem_Click(object sender, RoutedEventArgs e)
    {
        new RestoreTemplateWindow(_projectStyle, _systemSettings, _objectDatabase, () => RefreshObjectPalette()) { Owner = this }.ShowDialog();
    }
}
