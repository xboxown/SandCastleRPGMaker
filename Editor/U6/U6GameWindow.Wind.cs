// Ultima 5's wind and ships (ultima5.txt items 10-11) and missiles fired by events - the Ultima 6 engine's modes.
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    /// <summary>Set Wind: this wind (N ... NW, or C calm) until this game hour (counted from the start); null: the wind's own.</summary>
    private string? _windSet;
    private long _windSetUntilHour;

    private long GameHourNow => (long)_clock.Day * 24 + _clock.Hour;

    /// <summary>The wind now: Set Wind's while it lasts, else its own (turning now and then through the day).</summary>
    private string WindNow() => _windSet is { } w && GameHourNow < _windSetUntilHour ? w : HudWindOwn();

    private bool SetWindCommand(EventCommand c)
    {
        string pick = c.Get("Wind");
        if (pick == "Its own again") { _windSet = null; RefreshHudClock(); return true; }
        _windSet = pick == "Calm" ? "C" : pick;
        _windSetUntilHour = GameHourNow + Math.Max(1, (int)Math.Round(FormulaNumber(c, "Hours")));
        RefreshHudClock();
        return true;
    }

    /// <summary>A vehicle with sails (Object Editor > Vehicle: Sails) goes with the wind: never into it, and not at all while calm.
    /// Null: it may go; else why not.</summary>
    private string? SailsRefuse(int dx, int dy)
    {
        if (_ride is not { } ride || !ride.Obj.Ride.Sails) return null;
        string wind = WindNow();
        if (wind == "C") return W("NoWind");
        int i = Array.IndexOf(WindNames, wind);
        if (i < 0) return null;
        // The wind is named for where it blows from: a north wind blows from the north - sailing north is into it.
        double fx = new[] { 0, 1, 1, 1, 0, -1, -1, -1 }[i], fy = new[] { -1, -1, 0, 1, 1, 1, 0, -1 }[i];
        double dot = (dx * fx + dy * fy) / Math.Max(0.001, Math.Sqrt(dx * dx + dy * dy) * Math.Sqrt(fx * fx + fy * fy));
        return dot > 0.7 ? W("IntoTheWind") : null;
    }

    /// <summary>Fire Missile: a Projectile object fired from someone toward a square (a frigate's cannon, a trap's arrow).</summary>
    private bool FireMissileCommand(EventCommand c)
    {
        if (!Enum.TryParse<ReferencedItemCategory>(c.Get("Category"), out var category) || category != ReferencedItemCategory.Object
            || !int.TryParse(c.Get("ItemId"), out int id) || ObjectDef(id) is not { } missile) return false;
        var who = c.Get("Who") is { Length: > 0 } w ? w : WhoChoice.Player;
        double fromX = _playerPixelX, fromY = _playerPixelY;
        int lift = _playerZ;
        object? shooter = null;
        if (c.Get("From").StartsWith("This object"))
        {
            // From the object whose own event this is - a cannon, a statue: the shot can hit the player (the user, issues.odt 2026-12-19).
            if (_firingOwner is not (ObjectInstance or PlacedItemInstance)) return false;
            var body = BodyOf(_firingOwner as PlacedItemInstance, _firingOwner as ObjectInstance);
            fromX = (body.Left + body.Width / 2.0) * SpriteSizing.BaseUnit;
            fromY = (body.Top + body.Depth / 2.0) * SpriteSizing.BaseUnit;
            lift = WhereIsThing(_firingOwner).Z + 1;
            shooter = _firingOwner;
        }
        else if (who != WhoChoice.Player && CharacterFor(who) is { } mc) { fromX = mc.PixelX; fromY = mc.PixelY; lift = mc.Lift; shooter = mc.Placement; }
        int tx = (int)Math.Round(FormulaNumber(c, "X")), ty = (int)Math.Round(FormulaNumber(c, "Y"));
        // The way the player chose (Ask For Direction gives the square next to the party that way): that way from wherever it flies from.
        bool asked = c.Get("Aim").StartsWith("The way");
        int dx = asked ? Math.Sign(tx - _playerX) : Math.Sign(tx - (int)Math.Floor(fromX / _tileWidth)), dy = asked ? Math.Sign(ty - _playerY) : Math.Sign(ty - (int)Math.Floor(fromY / _tileHeight));
        if (dx == 0 && dy == 0) return false;
        Launch(missile, fromX, fromY, dx, dy, lift, shooter);
        return true;
    }
}
