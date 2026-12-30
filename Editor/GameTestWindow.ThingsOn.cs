// Ultima 7 engine (GameTestWindow - b1119, as the Ultima 6 engine's U6GameWindow.ThingsOn.cs): things on an object (WorldObject.ThingSpots - the user, 2026-12-29; b1104): meat on a hook,
// a sword on a rack. Get takes the top one off; Drop or Use a thing on the object puts it on a spot that takes it. The Apple IIgs,
// the MEGA65 and the C player do the same.
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class GameTestWindow
{
    /// <summary>Whose page's conditions are being checked (b1104).</summary>
    private object? _conditionOwner;
    /// <summary>The thing on top of it (the last spot with something on it): its object, or null.</summary>
    private WorldObject? TopThingOn(ObjectInstance holder) =>
        DefinitionOf(holder) is { ThingSpots.Count: > 0 } def && holder.SpotsNow(def) is var now && now.FindLastIndex(id => id >= 0) is int at and >= 0 ? ObjectDef(now[at]) : null;

    /// <summary>Get on it: its top thing off, to whoever gets it (at their feet if they can't carry it). False: nothing on it.</summary>
    private bool TakeThingOff(ObjectInstance holder, CharacterDefinition who)
    {
        if (DefinitionOf(holder) is not { ThingSpots.Count: > 0 } def) return false;
        var now = holder.SpotsNow(def).ToList();
        int spot = now.FindLastIndex(id => id >= 0);
        if (spot < 0) return false;
        foreach (var gift in MakeGifts(ReferencedItemCategory.Object, now[spot], 1))
            if (!HandOver(gift, who)) PutDownAt(gift, who);
        now[spot] = -1;
        holder.OnSpots = now;
        RefreshObjectLook(holder);
        RefreshAfterMove();
        FireObjectEvent(holder, def, BookTriggerConditionBased.ByItemTakenOff);
        return true;
    }

    /// <summary>A thing put on it: the first free spot that takes it. False: no such spot.</summary>
    private bool PutThingOn(ObjectInstance holder, int objectId)
    {
        if (DefinitionOf(holder) is not { ThingSpots.Count: > 0 } def) return false;
        var now = holder.SpotsNow(def).ToList();
        int spot = -1;
        for (int i = 0; i < def.ThingSpots.Count && i < now.Count; i++)
            if (now[i] < 0 && def.ThingSpots[i].Takes(objectId)) { spot = i; break; }
        if (spot < 0) return false;
        now[spot] = objectId;
        holder.OnSpots = now;
        RefreshObjectLook(holder);
        FireObjectEvent(holder, def, BookTriggerConditionBased.ByItemPutOn);
        return true;
    }

    /// <summary>Some object on this map has a free spot that would take this thing (Use then asks "On what?").</summary>
    private bool SomeSpotTakes(int objectId) =>
        _map.Objects.Any(o => o.ContainerInstanceId < 0 && DefinitionOf(o) is { ThingSpots.Count: > 0 } d && d.ThingSpots.Where((s, i) => o.SpotsNow(d)[i] < 0).Any(s => s.Takes(objectId)));

    /// <summary>Use on a carried thing that fits a spot somewhere: "On what?" - and on the object it goes.</summary>
    private bool UseToPutOn(InventoryItemInstance item, WorldObject obj, DragOrigin source)
    {
        if (!SomeSpotTakes(obj.Id)) return false;
        BeginChoosingTarget($"Use \"{obj.Name}\" on what?", target =>
        {
            if (!ToolStillThere(source)) return;
            if (ObjectTargeted(target) is { } hit && PutThingOn(hit.Instance, obj.Id))
            {
                UseUpOne(source);
                RefreshAfterMove();
                StatusText.Text = $"\"{obj.Name}\" is on \"{hit.Obj.Name}\" now.";
            }
            else StatusText.Text = "Not possible.";
        });
        return true;
    }
}
