using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The window of every script command (Engine/ScriptCommands.cs): one box per
/// field, built from the command's own list - a formula box, a variable
/// picker, a choice, a character, an item, a thing or a spot on the map, a
/// paperdoll, a sprite, a sound, a Common Event, a condition.
/// </summary>
public class ScriptCommandWindow : FactionCommandWindowBase
{
    /// <summary>Array and grid names used so far, offered in their boxes.</summary>
    private static readonly SortedSet<string> KnownArrays = new(StringComparer.OrdinalIgnoreCase), KnownGrids = new(StringComparer.OrdinalIgnoreCase);

    private readonly ScriptCommandSpec _spec;
    private readonly List<Func<EventCommand, bool>> _savers = new();

    /// <summary>The lines above the one being made or changed (the Event Editor sets it): Place on the scene... builds the scene from them.</summary>
    public static IReadOnlyList<EventCommand>? CommandsBefore { get; set; }

    private readonly Dictionary<string, FormulaBox> _boxes = new();

    public ScriptCommandWindow(ScriptCommandSpec spec, EventCommand? existing) : base(spec.Name)
    {
        _spec = spec;
        Width = 500;
        AddLabel(spec.Help, bold: false);
        bool anyFormula = false;
        foreach (var field in spec.Fields)
        {
            AddField(field, existing);
            anyFormula |= field.Kind is ScriptFieldKind.Formula or ScriptFieldKind.Condition;
        }
        // Ultima 6 scenes: where the words go, picked on a preview of the scene (issues.odt 2026-11-30).
        if (spec.Type is EventCommandType.U6SceneText or EventCommandType.U6SceneWaitKey or EventCommandType.U6SceneChoice or EventCommandType.U6SceneTypeText
            && _boxes.TryGetValue("X", out var xBox) && _boxes.TryGetValue("Y", out var yBox))
        {
            var place = new Button { Content = "Place on the scene...", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 6, 0, 0) };
            place.Click += (_, _) =>
            {
                string words = string.Join("\n", new[] { "Text", "Prompt", "Question", "Choices" }.Where(_boxes.ContainsKey).Select(k => _boxes[k].Text).Where(t => t.Trim().Length > 0));
                int.TryParse(xBox.Text.Trim(), out int x); int.TryParse(yBox.Text.Trim(), out int y);
                var picker = new ScenePlaceWindow(CommandsBefore ?? Array.Empty<EventCommand>(), words, x, y) { Owner = this };
                if (picker.ShowDialog() != true) return;
                xBox.Text = picker.X.ToString();
                yBox.Text = picker.Y.ToString();
            };
            Rows.Children.Add(place);
        }
        anyFormula |= spec.Fields.Any(f => f.Kind == ScriptFieldKind.Words);
        if (anyFormula)
            AddLabel("Formulas: 12, \"a text\", a variable (Gold, or {Gold Coins} with spaces), Items[i], Board[x, y], + - * / %, = != < > <= >=, and / or / not, " +
                     "random(1, 6), min, max, round, length(Items), contains(Items, 5), upper(Name)... Arrays and grids count from 0.", bold: false);
    }

    private void AddField(ScriptField field, EventCommand? existing)
    {
        string Existing(string key, string fallback) => existing is not null && existing.Parameters.TryGetValue(key, out var v) ? v : fallback;
        switch (field.Kind)
        {
            case ScriptFieldKind.Formula:
            {
                // Coloured as typed: variables blue, arrays green; Cast Spell's / Learn Spell's spell red when nothing has that name.
                AddLabel(field.Label);
                var box = new FormulaBox { KnownText = SpellNameCheck(field) };
                box.Text = Existing(field.Key, field.Default);
                Rows.Children.Add(box);
                _boxes[field.Key] = box;
                _savers.Add(c =>
                {
                    if (ScriptExpression.Check(box.Text) is { } error)
                    {
                        MessageBox.Show(this, $"{field.Label}: {error}.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = box.Text.Trim();
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Text:
            {
                AddLabel(field.Label);
                var box = new FormulaBox { BracesOnly = true }; // {formulas} in the words coloured as any formula (issues.odt 2026-11-30)
                box.Text = Existing(field.Key, field.Default);
                Rows.Children.Add(box);
                _boxes[field.Key] = box;
                bool formula = false;
                bool c64Colour = ProjectSession.IsCommodore64 && field.Label.Contains("#RRGGBB");
                if (c64Colour) // Commodore 64 mode: a colour is one of the C64's 16 - picked from its palette
                {
                    var swatches = new WrapPanel { Margin = new Thickness(0, 2, 0, 0) };
                    for (int ci = 0; ci < Commodore64Limits.Palette.Length; ci++)
                    {
                        uint p = Commodore64Limits.Palette[ci];
                        string hex = $"#{p & 0xFFFFFF:X6}";
                        var swatch = new Button { Width = 20, Height = 18, Margin = new Thickness(1), ToolTip = Commodore64Limits.ColourNames[ci] + " " + hex, // (System.Windows.Media)
                            Background = new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb((byte)(p >> 16), (byte)(p >> 8), (byte)p)) };
                        swatch.Click += (_, _) => box.Text = hex;
                        swatches.Children.Add(swatch);
                    }
                    Rows.Children.Add(swatches);
                }
                _savers.Add(c =>
                {
                    if (c64Colour && box.Text.Trim().TrimStart('#') is { Length: 6 } h && int.TryParse(h, System.Globalization.NumberStyles.HexNumber, null, out int v))
                    {
                        uint near = Commodore64Limits.Palette[Commodore64Limits.NearestIndex((byte)(v >> 16), (byte)(v >> 8), (byte)v)];
                        box.Text = $"#{near & 0xFFFFFF:X6}"; // (the nearest of the C64's 16)
                    }
                    if (formula && ScriptExpression.Check(box.Text) is { } error)
                    {
                        MessageBox.Show(this, $"{field.Label}: {error}.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = box.Text.Trim();
                    return true;
                });
                break;
            }
            case ScriptFieldKind.LongText:
            {
                AddLabel(field.Label);
                var box = new FormulaBox { BracesOnly = true, MultiLine = true, Height = 80 }; // {formulas} coloured (issues.odt 2026-11-30)
                box.Text = Existing(field.Key, field.Default);
                _boxes[field.Key] = box;
                Rows.Children.Add(box);
                _savers.Add(c => { c.Parameters[field.Key] = box.Text; return true; });
                break;
            }
            case ScriptFieldKind.Variable:
            {
                AddLabel(field.Label);
                var names = ProjectSession.VariablesProvider?.Invoke()?.Variables.Select(v => v.Name).Distinct().OrderBy(n => n).ToList() ?? new List<string>();
                var combo = new ComboBox { IsEditable = true, ItemsSource = names, Text = Existing(field.Key, field.Default) };
                Rows.Children.Add(combo);
                bool optional = field.Label.Contains("optional", StringComparison.OrdinalIgnoreCase) || field.Key is "Variable2" or "Index" or "Index2" or "IdVariable";
                _savers.Add(c =>
                {
                    string name = combo.Text.Trim();
                    if (name.Length == 0 && !optional)
                    {
                        MessageBox.Show(this, $"{field.Label}: pick or type a variable's name.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = name;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Array:
            case ScriptFieldKind.Grid:
            {
                AddLabel(field.Label);
                var known = field.Kind == ScriptFieldKind.Array ? KnownArrays : KnownGrids;
                var combo = new ComboBox { IsEditable = true, ItemsSource = known.ToList(), Text = Existing(field.Key, field.Default) };
                Rows.Children.Add(combo);
                _savers.Add(c =>
                {
                    string name = combo.Text.Trim();
                    if (name.Length == 0)
                    {
                        MessageBox.Show(this, $"{field.Label}: give its name.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    known.Add(name);
                    c.Parameters[field.Key] = name;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Choice:
            {
                AddLabel(field.Label);
                var combo = new ComboBox { ItemsSource = field.Options };
                combo.SelectedItem = field.Options!.FirstOrDefault(o => o == Existing(field.Key, field.Default)) ?? field.Options![0];
                Rows.Children.Add(combo);
                _savers.Add(c => { c.Parameters[field.Key] = combo.SelectedItem as string ?? field.Options![0]; return true; });
                break;
            }
            case ScriptFieldKind.Check:
            {
                var check = new CheckBox { Content = field.Label, IsChecked = Existing(field.Key, field.Default) == "True", Margin = new Thickness(0, 6, 0, 0) };
                Rows.Children.Add(check);
                _savers.Add(c => { c.Parameters[field.Key] = check.IsChecked == true ? "True" : "False"; return true; });
                break;
            }
            case ScriptFieldKind.Who:
            {
                AddLabel(field.Label);
                var choices = WhoChoice.Build(includePlayer: true);
                var combo = new ComboBox { ItemsSource = choices };
                combo.SelectedItem = choices.FirstOrDefault(w => w.Key == Existing(field.Key, "")) ?? choices.FirstOrDefault(w => w.Key == WhoChoice.Player && field.Key != "Who") ?? choices[0];
                Rows.Children.Add(combo);
                _savers.Add(c => { c.Parameters[field.Key] = CommandFields.WhoKey(combo); return true; });
                break;
            }
            case ScriptFieldKind.Item:
            {
                AddLabel(field.Label);
                var row = CommandFields.Row(Rows);
                bool optional = field.Label.Contains("optional", StringComparison.OrdinalIgnoreCase);
                var item = new ItemKindField(this, row, existing, optional ? "(none)" : null, ItemSuffix(field.Key));
                _savers.Add(c => { if (!item.Validate()) return false; item.Save(c); return true; });
                break;
            }
            case ScriptFieldKind.Thing:
            {
                AddLabel(field.Label);
                var thing = new MapThingField(this, Rows, existing, "thing", MapThingField.IsAnyThing);
                bool optional = field.Label.Contains("for a container", StringComparison.OrdinalIgnoreCase);
                _savers.Add(c =>
                {
                    if (optional && c.Get("Where") != "A container on the map") return true;
                    if (!thing.Validate()) return false;
                    thing.Save(c);
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Spot:
            {
                AddLabel(field.Label);
                string prefix = field.Key.EndsWith("X") ? field.Key[..^1] : field.Key;
                CheckBox? atSelf = null; // Create Object: at this object's square (Object Kit)
                if (_spec.Type == EventCommandType.CreateObject)
                {
                    atSelf = new CheckBox { Content = "At this object's square (the one whose own event this is)", IsChecked = existing?.Get("AtSelf") == "True", Margin = new Thickness(0, 0, 0, 3),
                        ToolTip = "On an object's own event page: where that very copy stands (or stood - a By Destroy Item page: where it broke). Nothing to change when it is moved; every copy its own place." };
                    Rows.Children.Add(atSelf);
                }
                var spot = new MapCellField(this, Rows, existing, prefix, withFloor: true);
                bool optional = _spec.Type is EventCommandType.MoveCamera or EventCommandType.PlaceCharacter or EventCommandType.ChangeMap or EventCommandType.FindThing or EventCommandType.MoveObject; // Move Object: or by formulas
                _savers.Add(c =>
                {
                    if (atSelf is not null) c.Parameters["AtSelf"] = atSelf.IsChecked == true ? "True" : "False";
                    if (atSelf?.IsChecked == true) { c.Parameters[prefix + "X"] = ""; c.Parameters[prefix + "Y"] = ""; return true; }
                    if (optional && spot.Cell is null) return true;
                    if (!spot.Validate()) return false;
                    spot.Save(c, prefix);
                    return true;
                });
                break;
            }
            case ScriptFieldKind.World:
            {
                AddLabel(field.Label);
                var choices = new List<KeyValuePair<int, string>> { new(-1, "(This world - the one the party is in)") };
                choices.AddRange((ProjectSession.WorldsProvider?.Invoke() ?? new List<MapData>()).Select(w => new KeyValuePair<int, string>(w.Id, w.MapName)));
                var combo = new ComboBox { ItemsSource = choices, DisplayMemberPath = "Value" };
                combo.SelectedItem = choices.FirstOrDefault(w => w.Key.ToString() == Existing("World", "-1"));
                if (combo.SelectedItem is null) combo.SelectedIndex = 0;
                Rows.Children.Add(combo);
                Rows.Children.Add(new TextBlock { Text = "To pick a spot in another world, open that world in the Maps tab first.", Opacity = 0.7, FontSize = 11, TextWrapping = TextWrapping.Wrap });
                _savers.Add(c =>
                {
                    var picked = combo.SelectedItem is KeyValuePair<int, string> w ? w : choices[0];
                    c.Parameters["World"] = picked.Key.ToString();
                    c.Parameters["WorldName"] = picked.Key < 0 ? "" : picked.Value;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Vehicle:
            {
                AddLabel(field.Label);
                var choices = ProjectSession.Houses.Where(h => h.Vehicle is not null).Select(h => new KeyValuePair<int, string>(h.Id, h.Name)).ToList();
                var combo = new ComboBox { ItemsSource = choices, DisplayMemberPath = "Value" };
                combo.SelectedItem = choices.FirstOrDefault(v => v.Key.ToString() == Existing("Vehicle", ""));
                if (combo.SelectedItem is null && choices.Count > 0) combo.SelectedIndex = 0;
                Rows.Children.Add(combo);
                if (choices.Count == 0) Rows.Children.Add(new TextBlock { Text = "No vehicles yet - make one in the Map Editor's Vehicles tab.", Opacity = 0.7, FontSize = 11, TextWrapping = TextWrapping.Wrap });
                _savers.Add(c =>
                {
                    if (combo.SelectedItem is not KeyValuePair<int, string> picked) { MessageBox.Show(this, "Pick a vehicle.", Title); return false; }
                    c.Parameters["Vehicle"] = picked.Key.ToString();
                    c.Parameters["VehicleName"] = picked.Value;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Paperdoll:
            {
                AddLabel(field.Label);
                var choices = new List<KeyValuePair<int, string>> { new(-1, "(This paperdoll - the one running the event)") };
                choices.AddRange((ProjectSession.ObjectsProvider?.Invoke()?.DollDesigns ?? new List<DollDesign>()).Select(d => new KeyValuePair<int, string>(d.Id, d.Name)));
                var combo = new ComboBox { ItemsSource = choices, DisplayMemberPath = "Value" };
                combo.SelectedItem = choices.FirstOrDefault(d => d.Key.ToString() == Existing("DesignId", "-1"));
                if (combo.SelectedItem is null) combo.SelectedIndex = 0;
                Rows.Children.Add(combo);
                _savers.Add(c =>
                {
                    var picked = combo.SelectedItem is KeyValuePair<int, string> d ? d : choices[0];
                    c.Parameters["DesignId"] = picked.Key.ToString();
                    c.Parameters["DesignName"] = picked.Key < 0 ? "" : picked.Value;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Sprite:
            {
                AddLabel(field.Label);
                var row = CommandFields.Row(Rows);
                var group = new ComboBox { Width = 180 };
                var sprite = new ComboBox { Width = 200, Margin = new Thickness(6, 0, 0, 0) };
                var groups = ProjectSession.Sprites.Groups.Select(g => g.Name).ToList();
                group.ItemsSource = groups;
                group.SelectionChanged += (_, _) =>
                {
                    var sprites = ProjectSession.Sprites.Groups.FirstOrDefault(g => g.Name == group.SelectedItem as string)?.Sprites.Select(s => s.Name).ToList() ?? new List<string>();
                    sprite.ItemsSource = sprites;
                    sprite.SelectedItem = sprites.FirstOrDefault(s => s == Existing("SpriteName", "")) ?? sprites.FirstOrDefault();
                };
                group.SelectedItem = groups.FirstOrDefault(g => g == Existing("SpriteGroup", "")) ?? groups.FirstOrDefault();
                row.Children.Add(group);
                row.Children.Add(sprite);
                bool optional = _spec.Fields.Any(f => f.Key == "Own");
                _savers.Add(c =>
                {
                    if (sprite.SelectedItem is not string name)
                    {
                        if (optional) return true;
                        MessageBox.Show(this, "Pick a sprite (make one in the Sprite Editor first).", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters["SpriteGroup"] = group.SelectedItem as string ?? "";
                    c.Parameters["SpriteName"] = name;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Sound:
            {
                AddLabel(field.Label);
                var sounds = (ProjectSession.ResourcesProvider?.Invoke()?.Entries ?? new List<ResourceEntry>()).Where(r => r.Kind is ResourceKind.Sound or ResourceKind.Music).ToList();
                var combo = new ComboBox { ItemsSource = sounds, DisplayMemberPath = "Name" };
                combo.SelectedItem = sounds.FirstOrDefault(r => r.Id.ToString() == Existing(field.Key, "")) ?? sounds.FirstOrDefault();
                Rows.Children.Add(combo);
                _savers.Add(c =>
                {
                    if (combo.SelectedItem is not ResourceEntry entry)
                    {
                        MessageBox.Show(this, "Pick a sound or a piece of music (add one in the Sound Editor first).", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = entry.Id.ToString();
                    return true;
                });
                break;
            }
            case ScriptFieldKind.CommonEvent:
            {
                AddLabel(field.Label);
                var events = ProjectSession.SettingsProvider?.Invoke()?.CommonEvents ?? new List<CommonEventDefinition>();
                var combo = new ComboBox { ItemsSource = events, DisplayMemberPath = nameof(CommonEventDefinition.Name) };
                combo.SelectedItem = events.FirstOrDefault(e => e.Id.ToString() == Existing(field.Key, "")) ?? events.FirstOrDefault();
                Rows.Children.Add(combo);
                if (events.Count == 0) AddLabel("There are no Common Events yet - make them in Tools > Common Events.", bold: false);
                _savers.Add(c =>
                {
                    if (combo.SelectedItem is not CommonEventDefinition e)
                    {
                        MessageBox.Show(this, "Pick a Common Event (Tools > Common Events).", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = e.Id.ToString();
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Condition:
                AddConditionField(field, existing);
                break;
            case ScriptFieldKind.Words:
            {
                AddLabel(field.Label);
                // New: Words. Made before the switch existed: a formula, as it was.
                bool formula = existing is not null ? existing.Get(field.Key + "Mode") != "Words" : false;
                var row = CommandFields.Row(Rows);
                var asWords = new RadioButton { Content = "Words (as typed)", GroupName = "words" + field.Key, IsChecked = !formula, Margin = new Thickness(0, 0, 12, 0) };
                var asFormula = new RadioButton { Content = "Formula (\"Gold: \" + Gold)", GroupName = "words" + field.Key, IsChecked = formula };
                row.Children.Add(asWords);
                row.Children.Add(asFormula);
                var box = new FormulaBox { Margin = new Thickness(0, 4, 0, 0), Colouring = formula };
                box.Text = Existing(field.Key, field.Default);
                asWords.Checked += (_, _) => box.Colouring = false;
                asFormula.Checked += (_, _) => box.Colouring = true;
                Rows.Children.Add(box);
                _savers.Add(c =>
                {
                    bool isFormula = asFormula.IsChecked == true;
                    if (isFormula && ScriptExpression.Check(box.Text) is { } error)
                    {
                        MessageBox.Show(this, $"{field.Label}: {error}.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                        return false;
                    }
                    c.Parameters[field.Key] = isFormula ? box.Text.Trim() : box.Text;
                    c.Parameters[field.Key + "Mode"] = isFormula ? "Formula" : "Words";
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Pose:
            {
                AddLabel(field.Label);
                var poses = ProjectSession.Poses.Poses.Select(p => p.Name).ToList();
                var combo = new ComboBox { ItemsSource = poses };
                combo.SelectedItem = poses.FirstOrDefault(p => p == Existing(field.Key, "")) ?? poses.FirstOrDefault();
                Rows.Children.Add(combo);
                _savers.Add(c => { c.Parameters[field.Key] = combo.SelectedItem as string ?? ""; return true; });
                break;
            }
            case ScriptFieldKind.Language:
            {
                AddLabel(field.Label);
                var languages = ProjectSession.SettingsProvider?.Invoke()?.Languages ?? new List<LanguageDefinition>();
                var combo = new ComboBox { ItemsSource = languages, DisplayMemberPath = nameof(LanguageDefinition.Name) };
                combo.SelectedItem = languages.FirstOrDefault(l => l.Id.ToString() == Existing(field.Key, "")) ?? languages.FirstOrDefault();
                Rows.Children.Add(combo);
                if (languages.Count == 0) AddLabel("There are no languages yet - make them in System Settings > Languages.", bold: false);
                _savers.Add(c =>
                {
                    if (combo.SelectedItem is not LanguageDefinition language) return false;
                    c.Parameters[field.Key] = language.Id.ToString();
                    c.Parameters[field.Key + "Name"] = language.Name;
                    return true;
                });
                break;
            }
            case ScriptFieldKind.Faction:
            {
                AddLabel(field.Label);
                var combo = AddFactionCombo(Existing(field.Key, ""), allowNone: true);
                _savers.Add(c => { c.Parameters[field.Key] = (combo.SelectedItem as Faction)?.Id.ToString() ?? "-1"; return true; });
                break;
            }
        }
    }

    /// <summary>
    /// Cast Spell / Learn Spell: a spell named in quotes is checked as you type - known (black) when a spellbook in the
    /// project has the spell (Cast Spell: or a Common Event has the name - it runs as the spell), else red.
    /// </summary>
    private Func<string, bool>? SpellNameCheck(ScriptField field)
    {
        if (field.Key != "Value" || _spec.Type is not (EventCommandType.CastSpell or EventCommandType.LearnSpell)) return null;
        bool cast = _spec.Type == EventCommandType.CastSpell;
        return name =>
        {
            if (name.Length == 0) return false;
            var objects = ProjectSession.ObjectsProvider?.Invoke();
            if (objects?.Objects.Any(o => o.Type == ObjectType.Spellbook && o.Spellbook.Spells.Any(s => s.Name.Trim().Equals(name, StringComparison.OrdinalIgnoreCase))) == true) return true;
            return cast && ProjectSession.SettingsProvider?.Invoke()?.CommonEvents.Any(e => e.Name.Trim().Equals(name, StringComparison.OrdinalIgnoreCase)) == true;
        };
    }

    /// <summary>A condition: a formula, or any game condition (Advance IF's window).</summary>
    private void AddConditionField(ScriptField field, EventCommand? existing)
    {
        AddLabel(field.Label);
        bool game = existing?.Get("Mode") == "Game";
        var formulaChoice = new RadioButton { Content = "This formula is true:", IsChecked = !game, GroupName = "cond" + field.Key };
        var formula = new FormulaBox { Margin = new Thickness(18, 2, 0, 4) };
        formula.Text = existing?.Get("Formula") ?? "";
        var gameChoice = new RadioButton { Content = "This game condition is true:", IsChecked = game, GroupName = "cond" + field.Key, Margin = new Thickness(0, 4, 0, 0) };
        string condition = existing?.Get("Condition") ?? "", summary = existing?.Get("Summary") ?? "";
        var pick = new Button { Content = summary.Length > 0 ? summary : "(pick a condition...)", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(18, 2, 0, 0) };
        pick.Click += (_, _) =>
        {
            var seed = new EventCommand { Type = EventCommandType.AdvancedIf };
            if (condition.Length > 0) { seed.Parameters["Condition"] = condition; seed.Parameters["Summary"] = summary; }
            var window = new AdvanceIfCommandWindow(condition.Length > 0 ? seed : null) { Owner = this };
            if (window.ShowDialog() == true && window.Results.FirstOrDefault() is { } result)
            {
                condition = result.Get("Condition");
                summary = result.Get("Summary");
                pick.Content = summary;
                gameChoice.IsChecked = true;
            }
        };
        Rows.Children.Add(formulaChoice);
        Rows.Children.Add(formula);
        Rows.Children.Add(gameChoice);
        Rows.Children.Add(pick);
        _savers.Add(c =>
        {
            if (gameChoice.IsChecked == true)
            {
                if (condition.Length == 0)
                {
                    MessageBox.Show(this, "Pick the game condition.", Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                    return false;
                }
                c.Parameters["Mode"] = "Game";
                c.Parameters["Condition"] = condition;
                c.Parameters["Summary"] = summary;
                return true;
            }
            string text = formula.Text.Trim();
            string? problem = text.Length == 0 ? "Type the formula (Count < 10, say)." : ScriptExpression.Check(text) is { } error ? $"The formula: {error}." : null;
            if (problem is not null)
            {
                MessageBox.Show(this, problem, Title, MessageBoxButton.OK, MessageBoxImage.Warning);
                return false;
            }
            c.Parameters["Mode"] = "Formula";
            c.Parameters["Formula"] = text;
            return true;
        });
    }

    protected override bool TryBuild()
    {
        var command = new EventCommand { Type = _spec.Type };
        foreach (var save in _savers)
            if (!save(command)) return false;
        Result = command;
        return true;
    }

    // ---------- How a script command reads in the list ----------

    public static string Describe(EventCommand command)
    {
        if (ScriptCommands.Of(command.Type) is not { } spec) return "";
        string text = spec.Summary;
        foreach (var field in spec.Fields)
            text = text.Replace("{" + field.Key + "}", Show(field, command));
        if (spec.Type == EventCommandType.GetGameData && command.Get("What") is "Hour" or "Minute" or "Day" or "Party size" or "Map name" or "Leader's name")
            text = $"{command.Get("Variable")} = {command.Get("What")}";
        if (spec.Type is EventCommandType.ShowHidePart or EventCommandType.SetPartLook && command.Get("DesignId") is "-1" or "")
            text = text.Replace("this paperdoll ", "");
        return text.Replace("()", "").Replace("  ", " ").Trim();
    }

    /// <summary>An item box's key suffix: "Category" -> "", "Category2" -> "2" (its keys Category2 / ItemId2).</summary>
    private static string ItemSuffix(string key) => key.StartsWith("Category") ? key["Category".Length..] : "";

    private static string Show(ScriptField field, EventCommand command) => field.Kind switch
    {
        ScriptFieldKind.Who => WhoChoice.Describe(command.Get(field.Key)),
        ScriptFieldKind.Vehicle => command.Get("VehicleName"),
        ScriptFieldKind.Item => command.Get("ItemId" + ItemSuffix(field.Key)) is "" or "-1" ? "(none)" : CommandFields.ItemName(command, ItemSuffix(field.Key)),
        ScriptFieldKind.Thing => MapThingField.Describe(command),
        ScriptFieldKind.Spot => SpotText(command, field.Key.EndsWith("X") ? field.Key[..^1] : field.Key),
        ScriptFieldKind.Paperdoll => command.Get("DesignName") is { Length: > 0 } doll ? doll : "this paperdoll",
        ScriptFieldKind.Sprite => $"{command.Get("SpriteGroup")}/{command.Get("SpriteName")}",
        ScriptFieldKind.Sound => int.TryParse(command.Get(field.Key), out int id) && ProjectSession.ResourcesProvider?.Invoke()?.Entries.FirstOrDefault(r => r.Id == id) is { } r ? r.Name : "?",
        ScriptFieldKind.CommonEvent => int.TryParse(command.Get(field.Key), out int ce) && ProjectSession.SettingsProvider?.Invoke()?.CommonEvents.FirstOrDefault(e => e.Id == ce) is { } e ? e.Name : "?",
        ScriptFieldKind.Condition => command.Get("Mode") == "Game" ? command.Get("Summary") : command.Get("Formula"),
        ScriptFieldKind.Check => command.Get(field.Key) == "True" ? field.Label.ToLowerInvariant() : "",
        ScriptFieldKind.LongText => command.Get(field.Key).Replace("\r", "").Replace("\n", " | "),
        _ => command.Get(field.Key)
    };

    private static string SpotText(EventCommand command, string prefix) =>
        command.Get("AtSelf") == "True" ? "at this object" :
        command.Get(prefix + "X") is { Length: > 0 } x ? $"({x}, {command.Get(prefix + "Y")}) floor {command.Get(prefix + "Floor")}" : "";
}
