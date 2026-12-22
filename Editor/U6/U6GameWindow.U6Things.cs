// Ultima 6 engine (U6GameWindow): bags, books and bodies as Ultima 6 has them - Ultima 6 projects only.
using System.Text.RegularExpressions;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The last of the Ultima 7 windows gone from Ultima 6 games (Nuvie):
///  - A bag carried: Use opens it in the panel - the carried cells show what's in it, the bag itself first (Use it again: back
///    to what's carried). Move puts things into the open bag.
///  - A book (or a scroll, a sign with a book): read in the text area, a screenful at a time - any key goes on, Escape stops.
///  - A body: searched like a chest - "Searching here, you find ..." and its belongings lie on its square.
/// </summary>
public partial class U6GameWindow
{
    /// <summary>The bag open in the panel (one the shown member carries).</summary>
    private InventoryItemInstance? _hudOpenBag { get => _openBagNow; set { if (!ReferenceEquals(value, _openBagNow)) _bagTop = 0; _openBagNow = value; } }
    private InventoryItemInstance? _openBagNow;

    private static bool IsBag(InventoryItemInstance item) => item.Category == ReferencedItemCategory.Container;

    /// <summary>Whether the member carries this (at any depth).</summary>
    private static bool Carries(CharacterDefinition member, InventoryItemInstance item)
    {
        bool In(List<InventoryItemInstance> list) => list.Any(i => ReferenceEquals(i, item) || In(i.Contents));
        return In(member.Inventory);
    }

    /// <summary>The panel's carried cells: the open bag (itself first, to go back), else what's carried and the pack's contents.</summary>
    private IEnumerable<InventoryItemInstance> HudCarriedItems(CharacterDefinition member)
    {
        if (_hudOpenBag is { } bag && Carries(member, bag))
        {
            if (Hud.First(HudPieceKind.CharacterSprite) is null) yield return bag; // with a Character Sprite, the bag shows there instead
            foreach (var inside in bag.Contents) yield return inside;
            yield break;
        }
        _hudOpenBag = null;
        var worn = member.EquippedSlots.Values.ToHashSet();
        foreach (var item in member.Inventory.Where(i => !worn.Contains(i.InstanceId))) yield return item;
        if (member.EquippedSlots.TryGetValue(EquipmentSlot.Backpack, out int pack) && member.Inventory.FirstOrDefault(i => i.InstanceId == pack) is { } backpack)
            foreach (var inside in backpack.Contents) yield return inside;
    }

    /// <summary>The carried cells as they are shown (count of them): each thing in the cell it was put in (Move onto a free cell -
    /// HudCellRuntime), the others in the first free cells, in order; an open bag shown in its own first cell keeps it.</summary>
    private InventoryItemInstance?[] HudCellLayout(CharacterDefinition member, int count)
    {
        var cells = new InventoryItemInstance?[Math.Max(0, count)];
        var items = HudCarriedItems(member).ToList();
        int start = 0;
        if (count > 0 && _hudOpenBag is { } bag && items.Count > 0 && ReferenceEquals(items[0], bag)) { cells[0] = bag; items.RemoveAt(0); start = 1; }
        var rest = new List<InventoryItemInstance>();
        foreach (var it in items)
            if (it.HudCellRuntime >= start && it.HudCellRuntime < count && cells[it.HudCellRuntime] is null) cells[it.HudCellRuntime] = it;
            else rest.Add(it);
        int k = start;
        foreach (var it in rest)
        {
            while (k < count && cells[k] is not null) k++;
            if (k >= count) break;
            cells[k] = it;
        }
        return cells;
    }

    /// <summary>The very thing taken out of wherever the member carries it (a slot, the loose things, a bag at any depth); false: not theirs.</summary>
    private bool DetachCarried(CharacterDefinition member, InventoryItemInstance item)
    {
        if (member.Inventory.Contains(item)) { if (IsWornCursed(member, item)) return false; RemoveFromCharacter(member, item); return true; }
        bool Walk(List<InventoryItemInstance> list)
        {
            foreach (var it in list)
            {
                if (it.Contents.Remove(item))
                {
                    if (it.Category == ReferencedItemCategory.Container && ContainerDef(it.ItemId) is { } bagData) // By Item Taken Out (the spring cleaning, b899)
                        TryFireEventPages(bagData, bagData.EventPages, BookTriggerConditionBased.ByItemTakenOut, bagData.Id, $"\"{bagData.Name}\": something taken out.");
                    return true;
                }
                if (Walk(it.Contents)) return true;
            }
            return false;
        }
        return Walk(member.Inventory);
    }

    /// <summary>How many carried cells the panel shows now (an open bag: its own grid).</summary>
    private int HudCellCount() => Hud.First(HudPieceKind.CarriedItems) is { } piece ? CarriedTotal(piece) : 0;

    /// <summary>The first row of the open bag shown in the HUD's Carried Items: a bag with more cells than fit there scrolls (the user,
    /// 2026-12-21) - the cursor past the top or bottom row, the mouse wheel.</summary>
    private int _bagTop;

    /// <summary>How many cells there are: the HUD's own - an open bag's (Container Editor: Across x Down), if it has more.</summary>
    private int CarriedTotal(HudPiece piece)
    {
        var (columns, rows, _, _) = CarriedGrid(piece);
        int shown = columns * rows;
        if (_hudOpenBag is not { } bag || HudMember is not { } member || !Carries(member, bag) || ContainerDef(bag.ItemId) is not { } data) return shown;
        bool own = Hud.First(HudPieceKind.CharacterSprite) is null; // the bag itself in the first cell
        int most = own ? data.U6Capacity + 1 ?? 0 : data.U6CapacityWithSprite ?? 0;
        return Math.Max(shown, Math.Max(most, bag.Contents.Count + (own ? 1 : 0)));
    }

    /// <summary>The first row shown, and the last it can be.</summary>
    private (int Top, int Last) CarriedScroll(HudPiece piece)
    {
        var (columns, rows, _, _) = CarriedGrid(piece);
        int last = Math.Max(0, (CarriedTotal(piece) + columns - 1) / columns - rows);
        return (_bagTop = Math.Clamp(_bagTop, 0, last), last);
    }

    /// <summary>The open bag a row up or down; false: nothing more that way.</summary>
    private bool ScrollBag(int rows)
    {
        if (Hud.First(HudPieceKind.CarriedItems) is not { } piece) return false;
        var (top, last) = CarriedScroll(piece);
        int to = Math.Clamp(top + rows, 0, last);
        if (to == top) return false;
        _bagTop = to;
        RefreshHudPanel();
        DrawHudCursors();
        return true;
    }

    /// <summary>
    /// Move onto a carried cell (the user, 2026-12-09: things go where they are put): an open bag's cell - into the bag (from
    /// anywhere), at that cell; a loose cell (no bag open) - out of its bag or off the body into the loose things (Actor::add -
    /// a stack of the same kind joins it), at that cell; onto another thing there - the two change places.
    /// </summary>
    /// <summary>Use on a weapon, armour or ammo carried readies it: in its own slot, else a free hand; readied already, it is put away (the user,
    /// issues.odt 2026-12-21: Use on the sling did nothing, only Move readied it).</summary>
    private bool ReadyByUse(InventoryItemInstance item, WorldObject obj, DragOrigin source)
    {
        if (obj.Type is not (ObjectType.Weapon or ObjectType.Armor or ObjectType.Ammo)) return false;
        var who = source switch { SlotOrigin s => s.Character, BackpackOrigin b => b.Character, _ => HudMember ?? _player };
        if (who is null) return false;
        string name = HudItemName(item);
        if (source is SlotOrigin)
        {
            if (DropOnCharacter(source, who)) U6Say(W("Unreadies", name, who.Name));
            RefreshHudPanel();
            return true;
        }
        object? own = obj.Type == ObjectType.Ammo ? AmmoSlotFor(obj, who) : OwnSlotFor(obj, who);
        foreach (var slot in new[] { own, EquipmentSlot.RightHand, EquipmentSlot.LeftHand })
        {
            if (slot is null || TryGetEquippedInstanceId(who, slot, out _) || !Hud.Pieces.Any(p => p.Kind == HudPieceKind.BodySlot && Equals(p.Slot, slot))) continue;
            _hudHeard = new List<string>(); // (the engine's own "Picked up ..." stays out of the text area)
            bool ready = TryEquipInSlot(source, who, slot);
            _hudHeard = null;
            if (!ready) continue;
            U6Say(W("Readies", name, who.Name));
            RefreshHudPanel();
            return true;
        }
        U6Say(W("NoFreeHand"));
        return true;
    }

    private bool PlaceInCell(DragOrigin origin, CharacterDefinition member, InventoryItemInstance item, int index, InventoryItemInstance? occupant)
    {
        var bag = _hudOpenBag;
        var shown = HudCellLayout(member, HudCellCount()); // everything shown keeps the cell it is in (nothing else moves)
        for (int i = 0; i < shown.Length; i++) if (shown[i] is { } s && !(bag is not null && ReferenceEquals(s, bag) && i == 0)) s.HudCellRuntime = i;
        // Onto the same kind of stackable thing (Nuvie: a stack dropped on its own kind joins it): one stack, if it stays within the
        // most one stack holds (Object Editor) - the user, issues.odt 2026-12-09: rocks moved onto rocks bundle, in a bag or out.
        if (occupant is not null && !ReferenceEquals(occupant, item) && occupant.Category == item.Category && occupant.ItemId == item.ItemId
            && item.Category == ReferencedItemCategory.Object && CanCombine(ObjectDef(item.ItemId))
            && Math.Max(1, occupant.Quantity) + Math.Max(1, item.Quantity) <= MostInStack(item.ItemId) && DetachCarried(member, item))
        {
            occupant.Quantity = Math.Max(1, occupant.Quantity) + Math.Max(1, item.Quantity);
            RefreshAfterMove();
            return true;
        }
        int oldCell = item.HudCellRuntime;
        var placed = item;
        bool here = bag is not null ? bag.Contents.Contains(item) : member.Inventory.Contains(item) && !IsEquippedAnywhere(member, item);
        if (!here)
        {
            oldCell = -1;
            if (bag is not null) { if (!PutInBag(member, item, bag)) return false; }
            else
            {
                var before = member.Inventory.ToHashSet();
                var (category, itemId) = (item.Category, item.ItemId);
                if (!DropOnCharacter(origin, member)) return false;
                // the loose thing it became (a new one of its kind; none - it joined a stack of its kind: no cell of its own)
                placed = member.Inventory.FirstOrDefault(i => !before.Contains(i) && i.Category == category && i.ItemId == itemId && !IsEquippedAnywhere(member, i))!;
                if (placed is null) { RefreshAfterMove(); return true; }
            }
        }
        if (occupant is not null && !ReferenceEquals(occupant, placed)) occupant.HudCellRuntime = oldCell; // the one there takes its old place
        placed.HudCellRuntime = index;
        RefreshAfterMove();
        return true;
    }

    /// <summary>How many things the member carries loose (not worn): each takes a cell of the HUD's Carried Items.</summary>
    private static int LooseCount(CharacterDefinition member)
    {
        var worn = member.EquippedSlots.Values.Concat(member.CustomEquippedSlots.Values).ToHashSet();
        return member.Inventory.Count(i => !worn.Contains(i.InstanceId));
    }

    /// <summary>The HUD's Carried Items cells (Columns x Rows) - how many things a member carries loose; 16 with no such piece.</summary>
    private int CarriedCells() => Hud.First(HudPieceKind.CarriedItems) is { } grid ? Math.Max(1, grid.Columns * grid.Rows) : 16;

    /// <summary>The Carried Items grid as it's shown now: an open bag's own (Container Editor: Across, Down, Cell size, empty cell) at the
    /// HUD's Carried Items X and Y - else the HUD's own.</summary>
    private (int Columns, int Rows, int Cell, SpriteLink Empty) CarriedGrid(HudPiece piece)
    {
        // An open bag shows in the HUD's own grid, as the Apple IIgs (inventory.s; the user, issues.odt 2026-12-21: a 6 x 6 backpack covered the
        // text area) - its own empty cell picture kept.
        if (_hudOpenBag is { } bag && HudMember is { } member && Carries(member, bag) && ContainerDef(bag.ItemId) is { U6EmptyCell.IsSet: true } data)
            return (piece.Columns, piece.Rows, Math.Max(4, piece.CellSize), data.U6EmptyCell);
        return (piece.Columns, piece.Rows, Math.Max(4, piece.CellSize), piece.Sprite);
    }

    /// <summary>Its cells are full (Container Editor: Across x Down, less the first cell - the container itself). excluding: already inside.</summary>
    private bool U6BagFull(ContainerData data, IHasContainerContents bag, InventoryItemInstance? excluding = null) =>
        (Hud.First(HudPieceKind.CharacterSprite) is null ? data.U6Capacity : data.U6CapacityWithSprite) is int cells && bag.Contents.Count(i => !ReferenceEquals(i, excluding)) >= cells;

    /// <summary>Use on a carried bag: open it in the panel, or (the open one) close it.</summary>
    private bool U6UseBag(InventoryItemInstance item, string name)
    {
        if (!IsBag(item)) return false;
        if (!ReferenceEquals(item, _hudOpenBag) && ContainerDef(item.ItemId) is { } shut && IsLockedNow(item, shut)) { PlaySound(shut.LockedRattleSoundResourceId); FinishHudVerb(name, W("Locked")); return true; } // locked or magically locked: it stays shut
        if (ReferenceEquals(item, _hudOpenBag)) _hudOpenBag = null;
        else
        {
            if (ContainerDef(item.ItemId) is { } data) EnsureContainerSeeded(item, data);
            _hudOpenBag = item;
        }
        FinishHudVerb(name);
        RefreshHudPanel();
        return true;
    }

    /// <summary>Move into the open bag: taken from where it is and put in.</summary>
    private bool PutInOpenBag(CharacterDefinition owner, InventoryItemInstance item) => _hudOpenBag is { } bag && PutInBag(owner, item, bag);

    /// <summary>Move onto a bag carried (in the panel): the thing goes into it - as the Apple IIgs (verbs.s GridTarget) and Ultima 6,
    /// where a thing dropped on a bag goes inside (issues.odt 2026-12-08: from one container to another).</summary>
    private bool PutInBag(CharacterDefinition owner, InventoryItemInstance item, InventoryItemInstance bag)
    {
        if (ReferenceEquals(item, bag) || item.Contents.Contains(bag)) return false;
        if (ContainerDef(bag.ItemId) is { } data && U6BagFull(data, bag, item)) { StatusText.Text = $"\"{data.Name}\" is full."; return false; }
        if (TakeFromCarrier(owner, item.Category, item.ItemId, Math.Max(1, item.Quantity)) is not { } taken) return false;
        bag.Contents.AddRange(taken);
        RefreshAfterMove();
        return true;
    }

    // ---------- Books ----------

    /// <summary>A page frame's words as plain text (they're kept as the editor's formatted text).</summary>
    private static string PlainText(string data)
    {
        if (data.Length == 0) return string.Empty;
        try
        {
            var box = new System.Windows.Controls.RichTextBox();
            RichTextXamlHelper.Load(box, data);
            return new System.Windows.Documents.TextRange(box.Document.ContentStart, box.Document.ContentEnd).Text.Replace("\r\n", "\n").Trim();
        }
        catch { return Regex.Replace(data, "<[^>]+>", string.Empty).Trim(); }
    }

    /// <summary>A book read the Ultima 6 way: its words in the text area, a screenful at a time.</summary>
    private void U6ReadBook(BookData book)
    {
        var lines = new List<string>();
        var area = Hud.First(HudPieceKind.TextArea);
        string notepad = _execContext.GetContentOverride(book.Id, -1, -1) ?? book.U6Text; // Change Book Content in an Ultima 6 project: its new words (U6BookTextCommandWindow)
        if (notepad.Trim().Length > 0) // the Book Editor's notepad (Ultima 6)
            foreach (var paragraph in notepad.Replace("\r", "").TrimEnd().Split('\n'))
                lines.AddRange(area is null ? new List<string> { paragraph } : ColourLines(HudWrap(ColourMarks(paragraph), area.Width, area.FontName))); // [COLOR=...] kept across the lines
        else
        for (int page = 0; page < book.Pages.Count; page++)
            foreach (var frame in book.Frames)
            {
                string xaml = _execContext.GetContentOverride(book.Id, page, frame.Id) ?? (book.Pages[page].FrameTexts.TryGetValue(frame.Id, out var t) ? t : string.Empty);
                foreach (var paragraph in PlainText(xaml).Split('\n'))
                    lines.AddRange(area is null ? new List<string> { paragraph } : HudWrap(paragraph, area.Width, area.FontName));
            }
        _hudHeard = new List<string>(); // the engine's "Opened ... - playing ..." stays out
        try { PlayOpenSound(book.OpenSoundResourceId, book.Name); } finally { _hudHeard = null; }
        if (lines.Count == 0) { U6Say(W("NothingWritten")); return; }
        int perScreen = area is null ? 8 : Math.Max(2, area.Height / Math.Max(1, HudLineHeight(area.FontName)) - 1);
        // A screenful, then the text area's cursor waits at its bottom right as a long Show Text's does - any key goes on,
        // Escape stops (the user, issues.odt 2026-12-14: no "<more>"; the Apple IIgs pages it the same way).
        void Show(int from)
        {
            foreach (var line in lines.Skip(from).Take(perScreen)) U6Say(line);
            if (from + perScreen >= lines.Count) return;
            _pageWait = true;
            AskLetter(string.Empty, AnyKey, key => { _pageWait = false; if (key == ' ') Show(from + perScreen); else RefreshHudText(); });
        }
        Show(0);
    }

    // ---------- Bodies ----------

    /// <summary>A body used: what it had spills out where it lies.</summary>
    private void U6SearchBody(MapCharacter body)
    {
        var who = body.Character;
        var things = who.Inventory.ToList();
        if (things.Count == 0) { U6Say(W("SearchNothing")); return; }
        var names = new List<string>();
        _hudHeard = new List<string>();
        try
        {
            foreach (var item in things)
            {
                RemoveFromCharacter(who, item);
                names.Add(item.Quantity > 1 ? $"{item.Quantity} {HudItemName(item)}" : HudItemName(item));
                PutDownAt(item, _player!, (body.Placement.X, body.Placement.Y));
            }
        }
        finally { _hudHeard = null; }
        U6Say(W("Searching", string.Join(", ", names)));
    }
}
