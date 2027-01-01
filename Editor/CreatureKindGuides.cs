using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Character Kit's library of creature kinds (b1163 - the user, 2026-12-31: "a guide library, a drop down, you pick the kind you want
/// and it pops up a guide... in case people find this terrifying"). Twelve of the most common kinds, each a guide of several pages (words and
/// a sketch of its layout) and "Start from this kind", which sets the creature's Kit settings and its suggested event pages - the author only
/// brings their own characters and pictures. The Kit itself is not limited to these: they are starting points.
/// </summary>
public sealed record CreatureKind(string Name, string Examples, string Sketch, string[] Pages, Action<CharacterKitSettings> Apply);

public static class CreatureKinds
{
    // Sketch legend: H head, B body / trail, T tail, P part, W wing, L leg / foot, h hidden part, R root, * heart, . empty
    public static readonly CreatureKind[] All =
    {
        new("Trail creature", "snake, worm, eel, centipede, sea serpent",
            ".....\n.TBB.\n...B.\n...B.\n..HB.",
            new[]
            {
                "WHAT IT IS\n\nA creature whose body follows the path its head took, like the Snake game. It never turns back into its own neck, so to reach you behind it, it curls round in a U-turn. Its body is solid: you can hit any piece of it and the blow goes to its head.\n\nThe Silver Serpent is the example (the button on the left makes one).",
                "BEFORE YOU START - ITS PICTURES\n\nDraw 18 small pictures in the Sprite Editor and put them in one folder:\n\n- 4 heads: facing up, right, down, left\n- 4 bites: the head striking, the same four ways\n- 2 straight pieces: up-down, left-right\n- 4 corners: each joins two sides (up+right, up+left, down+right, down+left)\n- 4 tails: joining the body from above, the right, below, the left\n\nNames don't matter much: the Kit looks at where each picture's ink touches the edges to tell corners, straights and tails apart. Heads and bites it finds by the words head / bite and up / right / down / left in their names.",
                "STEP BY STEP\n\n1. Character Editor: make the HEAD character - its name, stats, faction (so it hunts), its Idle pictures. Make a BODY character too (the straight pieces as its pictures, no stats: it adds nothing).\n2. Here: pick the head in \"Leader\" and press \"New creature led by this character\".\n3. Pick \"Trail creature\" in Creature kind and press \"Start from this kind\".\n4. Under Trail body: how many segments, and \"The segments are this character\": the body character.\n5. \"Fill its pictures from this folder\": your folder. It says how many of the 18 it found.\n6. Map Editor > Characters: place the HEAD. The green footprint shows the body curled as it will lie.\n7. F5.",
                "MAKING IT YOURS\n\n- Longer or shorter: Segments. Too little room where you place it: it starts shorter and grows as it moves.\n- It grows when it eats: an event page On killed (of its prey) or Each turn with Step Toward \"the nearest character named Rat\", then Grow 1.\n- A water serpent: give the head Sea movement in the Character Editor.\n- Voice: event pages On sees target (Show Text), On hit, On health below 50%."
            },
            k => { k.Room = KitRoom.Trail; k.TrailLength = Math.Max(k.TrailLength, 6); k.NoReverse = true; k.HeadSeeks = true; k.DamageToLeader = 100; k.PartsCanBeHit = true; k.PartsBlock = true; k.LeaderDeathEndsAll = true; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Engine; Page(k, KitTrigger.OnSeesTarget, 8, "Show Text: it rears up"); }),

        new("Big walker", "dragon, giant spider, golem, elephant",
            ".....\n.WHW.\n..B..\n.L.L.\n.....",
            new[]
            {
                "WHAT IT IS\n\nOne big creature made of several pieces glued round its head - wings, legs, a body, a tail - that moves as ONE block. It only steps where every piece fits, and turns round only where the turned shape fits. If it can't get through, it keeps looking for another way; with none, it's stuck (and you can pound it).\n\nUltima 6's dragon is drawn this way: its head, wings, body and tail are 16x16 pieces.",
                "BEFORE YOU START\n\nMake a character for each piece in the Character Editor: \"Dragon\" (the head: its real stats, faction, attack), \"Dragon Wing\", \"Dragon Body\", \"Dragon Tail\". Each piece's own picture (facing down - the Kit turns the whole shape).\n\nTheir stats ADD together with Combined: head 60 HP + wings 2x30 + body 80 + tail 40 = one 240 HP dragon.",
                "STEP BY STEP\n\n1. Leader: Dragon. \"New creature led by this character\".\n2. Creature kind: Big walker. \"Start from this kind\".\n3. Parts: add Dragon Wing twice, Dragon Body, Dragon Tail.\n4. On the canvas, drag each piece to its place round the head (the head faces down on the canvas): wings left and right, body behind, tail behind the body.\n5. Each part: Moves: Stays beside (the kind sets it). Tick \"Strikes on its own turn\" on the tail if it should lash out.\n6. Place the Dragon on the map: the green footprint shows the whole shape - red if it doesn't fit there.\n7. F5.",
                "MAKING IT YOURS\n\n- Flying off when stuck: see Tutorial 4 in the CommandList (On stuck > Change Movement to Air > Step Toward a square > back to Land).\n- Fire breath: an event page On sees target (within 4) with your own commands - Show Text, Play Sound, a spell or missile command toward the main character.\n- A weak spot: make one part a heart (see \"Weak-spot boss\")."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Combined; k.HeadSeeks = true; k.LeaderDeathEndsAll = true; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.DamageToLeader = 100; p.CanBeHit = true; p.Blocks = true; } Page(k, KitTrigger.OnStuck, 0, "what it does when it can't get through"); }),

        new("Rooted plant", "tangle vine, carnivorous flower, tree monster",
            ".P.P.\n..R..\n.P.P.\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA leader that never moves (the root), with pods or tendrils round it that lash at anyone who comes near. Each pod has its own hit points: cut one and it dies - but new ones grow back. Kill the root and every pod dies with it.\n\nThis is Tutorial 2 in the CommandList (the Tangle Vine).",
                "BEFORE YOU START\n\nTwo characters: the ROOT (its hit points, faction, a picture) and a POD (its own hit points, strength, a whip-like weapon or plain blows, its picture).",
                "STEP BY STEP\n\n1. Leader: the root. \"New creature\". Creature kind: Rooted plant. \"Start from this kind\".\n2. Parts: add the pod as many times as it starts with (say 4); drag them round the root on the canvas.\n3. The kind sets each pod: Does not move, its own hit points, strikes on its own turn, 0% to the leader.\n4. Grower: every 5 turns, at most 6, within 2 squares (tick \"Only on spot cells\" to grow only where you put map events named \"grow\").\n5. Place the root; F5.",
                "MAKING IT YOURS\n\n- Pull you in: an event page Each turn with Advanced If > Creature: squares from the main character <= 2, then Pull / Push Target - Pull 1.\n- Fire kills it fast: tick \"Only hurt by: Fire\" on the root, so only fire harms it.\n- Words: On part destroyed - Show Text \"A vine pod withers.\""
            },
            k => { k.Room = KitRoom.Rooted; k.TrailLength = 0; k.StatRule = KitStatRule.Separate; k.LeaderDeathEndsAll = true; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.DoesNotMove; p.OwnHitPoints = true; p.AttacksOnOwnTurn = true; p.DamageToLeader = 0; p.StatRule = KitStatRule.Separate; } k.Grower.Enabled = true; k.Grower.EveryTurns = 5; k.Grower.Most = 6; k.Grower.Radius = 2; Page(k, KitTrigger.OnPartDestroyed, 0, "a pod withers"); }),

        new("Lurker", "leviathan, kraken, sand worm, trapdoor spider",
            ".h.h.\n..H..\n.h*h.\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA head that waits, with its parts hidden (under water, under sand) until someone comes close - then they burst out and strike. This is Tutorial 3 in the CommandList (the Leviathan).",
                "BEFORE YOU START\n\nCharacters: the HEAD (its stats, faction, water movement for a sea monster), a TENTACLE (its stats, a slam weapon), and, if you want a weak spot, a HEART.",
                "STEP BY STEP\n\n1. Leader: the head. Creature kind: Lurker. \"Start from this kind\".\n2. Parts: add the tentacle four times round the head; the heart behind it.\n3. The kind sets the tentacles: Stays beside, hidden until someone is within 3 squares, strikes on its own turn, every blow to the leader.\n4. The heart: tick \"Destroying it kills the leader\"; \"Only hurt by: Magic\" if only spells may reach it.\n5. Place the head (in water for a sea monster); F5 and sail close.",
                "MAKING IT YOURS\n\n- Words as they come out: On part emerges - Show Text \"A tentacle bursts from the waves!\".\n- Hiding again: Hide Part from an event page when it's hurt (On health below 30%), Show Part later.\n- Dragging you under: Pull / Push Target when a tentacle strikes (On strikes)."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Mixed; k.HeadSeeks = true; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.HiddenUntilWithin = 3; p.AttacksOnOwnTurn = true; p.DamageToLeader = 100; } Page(k, KitTrigger.OnPartEmerges, 0, "a part bursts out"); }),

        new("Flier", "roc, wyvern, giant bat, griffin",
            ".....\n.WHW.\n.....\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA creature that flies over trees, walls and water, its wings glued beside it. It can land (Change Movement to Land) and take off again (Change Movement to Air) from its events.",
                "STEP BY STEP\n\n1. Character Editor: the head character's Movement: Air (it flies from the start). Make a Wing character.\n2. Leader: the head. Creature kind: Flier. \"Start from this kind\".\n3. Parts: add the wing twice; drag them left and right of the head.\n4. Place it; F5.",
                "MAKING IT YOURS\n\n- Landing to fight: an event page Each turn - Advanced If > Creature: squares from the main character <= 1 - Change Movement: Land; and another with > 3 - Change Movement: Air.\n- Swooping: Step Toward the main character, then Step Away 3, from Each turn (every 2 turns)."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.DamageToLeader = 100; } }),

        new("Swimmer", "giant squid, whale, sea serpent",
            ".....\n.PHP.\n..B..\n..B..\n.....",
            new[]
            {
                "WHAT IT IS\n\nA creature of the water: it goes only where its head may swim. Either a trail body (a sea serpent - see Trail creature) or a block with fins or tentacles beside it (a squid, a whale).",
                "STEP BY STEP\n\n1. Character Editor: the head's Movement: Sea.\n2. Leader: the head. Creature kind: Swimmer. \"Start from this kind\" (a block with parts beside); for a sea serpent pick Trail creature instead.\n3. Add its fins or tentacles as parts; drag them round the head.\n4. Place it in water; F5 by boat.",
                "MAKING IT YOURS\n\n- Diving: Hide Part on everything and Tint Creature - See-through; surfacing: Show Part and Tint - Reset.\n- Overturning boats: your own commands on On strikes."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.DamageToLeader = 100; } }),

        new("Hive / nest", "ant queen with workers, wasp nest, spider with young",
            "P...P\n..R..\nP...P\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA leader that stays in its nest (the queen, the nest itself) and workers that roam round it within a reach, attacking intruders and coming back. New workers hatch in time. Kill the queen and the workers die.",
                "STEP BY STEP\n\n1. Characters: the QUEEN (or the nest) and a WORKER (its own stats and attack).\n2. Leader: the queen. Creature kind: Hive / nest. \"Start from this kind\".\n3. Parts: add the worker a few times.\n4. The kind sets them: Free within 5 squares, their own hit points, strike on their own turn; the grower hatches one every 8 turns, up to 8.\n5. Place the queen; F5.",
                "MAKING IT YOURS\n\n- The nest fights back when hurt: On hit - Grow 2 (A part: the worker).\n- Workers keep their distance: it's their reach (cells) on each part."
            },
            k => { k.Room = KitRoom.Rooted; k.TrailLength = 0; k.StatRule = KitStatRule.Separate; k.LeaderDeathEndsAll = true; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.Free; p.Reach = 5; p.OwnHitPoints = true; p.AttacksOnOwnTurn = true; p.DamageToLeader = 0; p.StatRule = KitStatRule.Separate; } k.Grower.Enabled = true; k.Grower.EveryTurns = 8; k.Grower.Most = 8; k.Grower.Radius = 3; }),

        new("Swarm", "rat pack, bee cloud, bird flock",
            ".P.P.\nP.H.P\n.P.P.\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA leader (the pack leader, the queen bee) and many small ones around it that move freely, each with its own few hit points. Kill the leader and the swarm scatters (they die with it).",
                "STEP BY STEP\n\n1. Characters: the LEADER and a SWARMER (low hit points, a small bite).\n2. Leader: the leader. Creature kind: Swarm. \"Start from this kind\".\n3. Parts: add the swarmer 5-8 times.\n4. The kind sets them: Free within 3 squares, own hit points, strike on their own turn, don't block the way.\n5. Place the leader; F5.",
                "MAKING IT YOURS\n\n- The swarm flees when its leader is hurt: On health below 50% - Step Away 6.\n- More keep coming: the grower (every 4 turns, up to 10)."
            },
            k => { k.Room = KitRoom.Trail; k.TrailLength = 0; k.StatRule = KitStatRule.Separate; k.LeaderDeathEndsAll = true; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.Free; p.Reach = 3; p.OwnHitPoints = true; p.AttacksOnOwnTurn = true; p.DamageToLeader = 0; p.Blocks = false; p.StatRule = KitStatRule.Separate; } }),

        new("Weak-spot boss", "golem with a glowing core, demon with a heart, machine with a power cell",
            ".....\n.PHP.\n..*..\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA boss whose body shrugs off ordinary blows - but one part is its weak spot. Destroy that part and the boss dies. Often only one kind of attack reaches it (magic, fire).",
                "STEP BY STEP\n\n1. Characters: the BOSS (high hit points), its ARMOUR pieces, and the WEAK SPOT (a heart, a core).\n2. Leader: the boss. Creature kind: Weak-spot boss. \"Start from this kind\".\n3. Parts: the armour pieces and the weak spot; drag them into place.\n4. The kind sets: the armour takes blows without passing them on (0% to the leader); the weak spot has its own hit points and \"Destroying it kills the leader\".\n5. On the weak spot pick \"Only hurt by\" (Magic, Fire...) if only that should work.\n6. Place it; F5.",
                "MAKING IT YOURS\n\n- Tell the player: On hit (on an armour part) - Show Text \"Your blow glances off its armour!\".\n- The core shows only sometimes: Hide Part / Show Part on Each turn (every 4 turns)."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Separate; k.Ai = KitAi.Engine; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.DamageToLeader = 0; } if (k.PartKinds.Count > 0) { var spot = k.PartKinds[^1]; spot.OwnHitPoints = true; spot.LeaderDiesWithIt = true; } Page(k, KitTrigger.OnHit, 0, "tell the player the blow glanced off"); }),

        new("Growing creature", "a snake that grows when it eats, a blob that swells, a worm that splits",
            ".....\n.TB..\n..B..\n..H..\n.....",
            new[]
            {
                "WHAT IT IS\n\nA creature that starts small and grows - when it eats, when it kills, as time passes - or shrinks when hurt. It's a Trail creature (or any kind) driven by Grow, Shorten and Set Length from its events.",
                "STEP BY STEP\n\n1. Build it as a Trail creature first (its 18 pictures), with few segments (2).\n2. Creature kind: Growing creature. \"Start from this kind\": it adds the pages below.\n3. Edit the \"Each turn\" page: Step Toward - The nearest character named (its food, e.g. Rat).\n4. Edit the \"On strikes\" page: Grow 1 (Body segments) - it ate a bite.\n5. Edit the \"On hit\" page: Shorten 1 - it loses a piece.\n6. Place it; F5.",
                "MAKING IT YOURS\n\n- A limit: Advanced If > Creature: how long its body is < 12 before Grow.\n- Splitting instead: On health below 50% - Place Character (a small one of itself) next to it."
            },
            k => { k.Room = KitRoom.Trail; k.TrailLength = Math.Max(2, Math.Min(k.TrailLength, 3)); k.NoReverse = true; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Mixed; Page(k, KitTrigger.EachTurn, 2, "Step Toward its food"); Page(k, KitTrigger.OnStrikes, 0, "Grow 1"); Page(k, KitTrigger.OnHit, 0, "Shorten 1"); }),

        new("Stuck-then-flies", "a dragon that takes off when it can't get through",
            ".....\n.WHW.\n..L..\n.....\n.....",
            new[]
            {
                "WHAT IT IS\n\nA big walker that, when it can't reach you (no way round), takes off, flies over to a square and lands again. Tutorial 4 in the CommandList, all with your own events.",
                "STEP BY STEP\n\n1. Build it as a Big walker.\n2. Creature kind: Stuck-then-flies. \"Start from this kind\": it adds an On stuck page and an Each turn page.\n3. Edit On stuck: Tint Creature - Flash; Change Movement - the head - Air; Step Toward - The square X, Y (your landing square).\n4. Edit Each turn: Advanced If > Creature: squares from the main character <= 2 - Change Movement - the head - Land.\n5. Place it; F5, and stand beyond a narrow gap.",
                "MAKING IT YOURS\n\n- Several landing squares: Advanced If > Random chance (33%) around three Step Toward commands.\n- A roar: Play Sound in On stuck."
            },
            k => { k.Room = KitRoom.SolidBlock; k.TrailLength = 0; k.StatRule = KitStatRule.Combined; k.Ai = KitAi.Mixed; foreach (var p in k.PartKinds) { p.Movement = KitPartMovement.StaysBeside; p.DamageToLeader = 100; } Page(k, KitTrigger.OnStuck, 0, "take off: Change Movement Air, Step Toward a square"); Page(k, KitTrigger.EachTurn, 1, "land when near: Change Movement Land"); }),

        new("Scripted boss", "anything: your own AI from scratch",
            ".....\n.P.P.\n..H..\n.P.P.\n.....",
            new[]
            {
                "WHAT IT IS\n\nThe game's AI does nothing: your event pages run the whole creature, every turn - like coding an object in a game maker. Use this when no other kind fits.",
                "HOW IT THINKS\n\nAI: Events only. Each turn, its \"Each turn\" page runs. In it you decide everything with the Character Kit commands and Advanced If:\n\n- where to go: Step Toward / Step Away / Turn To Face\n- when to strike: Attack With Part (a part by name, or the head)\n- what to become: Grow, Shorten, Hide Part, Show Part, Tint Creature, Change Movement, Set AI\n- what it knows: Advanced If > Creature: squares from the main character, health %, how many parts, how long, sees the main character, Random chance; and every variable you keep\n\nOther pages react: On hit, On health below, On ailment gained, On healed, On part destroyed, On killed...",
                "A FIRST SCRIPT TO COPY\n\nEach turn:\n  Advanced If  Creature: sees the main character (8)\n    Advanced If  Creature: squares from the main character <= 1\n      Attack With Part  (the head)\n    Else\n      Step Toward  the main character, 1 step\n    End\n  Else\n    Step Toward  the nearest character named \"Rat\" (it hunts when you're away)\n  End\n\nOn health below 30%:\n  Tint Creature  Tint #FF3030\n  Set AI  Engine   (it goes berserk)"
            },
            k => { k.Ai = KitAi.Events; Page(k, KitTrigger.EachTurn, 1, "your script: what it does every turn"); Page(k, KitTrigger.OnHealthBelow, 30, "what it does when badly hurt"); }),
    };

    /// <summary>A suggested event page (empty commands - the guide says what to put in), unless one with that trigger is already there.</summary>
    private static void Page(CharacterKitSettings k, KitTrigger t, int value, string note)
    {
        if (k.Events.Any(e => e.Trigger == t)) return;
        k.Events.Add(new KitEventPage { Trigger = t, Value = value == 0 ? (t == KitTrigger.OnHealthBelow ? 50 : t == KitTrigger.OnSeesTarget ? 8 : 1) : value, Note = note });
    }

    /// <summary>The guide of a kind in its own window: its pages one after another (Back / Next), the sketch of its layout beside them.</summary>
    public static void ShowGuide(Window owner, CreatureKind kind, Action? start)
    {
        int page = 0;
        var text = new TextBlock { TextWrapping = TextWrapping.Wrap, FontSize = 14, Margin = new Thickness(10) };
        var pageNo = new TextBlock { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(10, 0, 10, 0) };
        var back = new Button { Content = "< Back", Width = 80 };
        var next = new Button { Content = "Next >", Width = 80 };
        var go = new Button { Content = "Start from this kind", Margin = new Thickness(20, 0, 0, 0), IsEnabled = start is not null, ToolTip = start is null ? "Make or pick a creature first (left of the Character Kits window)" : "Set the selected creature's Kit settings and suggested event pages for this kind" };
        void Show() { text.Text = kind.Pages[page]; pageNo.Text = $"Page {page + 1} of {kind.Pages.Length}"; back.IsEnabled = page > 0; next.IsEnabled = page < kind.Pages.Length - 1; }
        back.Click += (_, _) => { page--; Show(); };
        next.Click += (_, _) => { page++; Show(); };
        var w = new Window { Title = $"Creature kind: {kind.Name}  ({kind.Examples})", Owner = owner, Width = 900, Height = 640, WindowStartupLocation = WindowStartupLocation.CenterOwner };
        go.Click += (_, _) => { start?.Invoke(); w.Close(); };
        var bottom = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(10) };
        bottom.Children.Add(back); bottom.Children.Add(pageNo); bottom.Children.Add(next); bottom.Children.Add(go);
        var root = new DockPanel();
        DockPanel.SetDock(bottom, Dock.Bottom); root.Children.Add(bottom);
        var side = new StackPanel { Width = 230, Margin = new Thickness(10) };
        side.Children.Add(new TextBlock { Text = "Its layout", FontWeight = FontWeights.Bold });
        side.Children.Add(Sketch(kind.Sketch));
        side.Children.Add(new TextBlock { TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray, Margin = new Thickness(0, 8, 0, 0), Text = "H head (the leader)   B body   T tail\nW wing   L leg / foot   P part\nh hidden part   R root   * weak spot (heart)\n\nOn the Character Kits canvas the head faces down (south); the game turns the shape with it." });
        DockPanel.SetDock(side, Dock.Right); root.Children.Add(side);
        root.Children.Add(new ScrollViewer { Content = text, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        w.Content = root;
        Show();
        w.ShowDialog();
    }

    /// <summary>A little drawing of the kind's layout (the sketch's letters as coloured squares).</summary>
    private static FrameworkElement Sketch(string map)
    {
        const int cell = 40;
        var rows = map.Split('\n');
        var canvas = new Canvas { Width = 5 * cell, Height = rows.Length * cell, Background = new SolidColorBrush(Color.FromRgb(36, 52, 36)), Margin = new Thickness(0, 6, 0, 0) };
        for (int y = 0; y < rows.Length; y++)
            for (int x = 0; x < rows[y].Length; x++)
            {
                char ch = rows[y][x];
                if (ch == '.') continue;
                var color = ch switch { 'H' => Colors.Gold, 'B' or 'T' => Colors.Silver, 'W' => Colors.SkyBlue, 'L' => Colors.SandyBrown, 'h' => Color.FromArgb(110, 120, 160, 255), 'R' => Colors.SaddleBrown, '*' => Colors.Crimson, _ => Colors.MediumSeaGreen };
                var r = new Rectangle { Width = cell - 4, Height = cell - 4, Fill = new SolidColorBrush(color), RadiusX = 6, RadiusY = 6, Stroke = Brushes.Black, StrokeThickness = ch == 'h' ? 0 : 1, StrokeDashArray = ch == 'h' ? new DoubleCollection { 2, 2 } : null };
                Canvas.SetLeft(r, x * cell + 2); Canvas.SetTop(r, y * cell + 2); canvas.Children.Add(r);
                var t = new TextBlock { Text = ch.ToString(), FontWeight = FontWeights.Bold, FontSize = 16 };
                Canvas.SetLeft(t, x * cell + 14); Canvas.SetTop(t, y * cell + 9); canvas.Children.Add(t);
            }
        return canvas;
    }
}
