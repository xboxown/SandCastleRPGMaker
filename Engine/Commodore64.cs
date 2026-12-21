namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 Commodore 64 mode (ultima5.txt C1-C6, the user: a mode of its own, the editor kept inside what a C64 can do - its
/// 16-colour palette, smaller maps, sprite sizes; built on a D81 only, married to the 1581 drive). These are the limits the editor
/// keeps a project inside: the Sprite Editor paints only with the C64's 16 colours (anything else is refused or turned into the
/// nearest), maps are made no bigger than these, and Tools > Commodore 64 Check lists whatever doesn't fit.
/// </summary>
public static class Commodore64Limits
{
    /// <summary>The VIC-II's 16 colours (Pepto's measured PAL palette, VICE's): black, white, red, cyan, purple, green, blue,
    /// yellow, orange, brown, light red, dark grey, grey, light green, light blue, light grey.</summary>
    public static readonly uint[] Palette =
    {
        0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
        0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595
    };
    public static readonly string[] ColourNames =
    {
        "Black", "White", "Red", "Cyan", "Purple", "Green", "Blue", "Yellow",
        "Orange", "Brown", "Light red", "Dark grey", "Grey", "Light green", "Light blue", "Light grey"
    };

    public const int Colors = 16;
    public const int ScreenWidth = 320, ScreenHeight = 200;
    /// <summary>Tiles: 16 x 16, drawn in multicolour - each 8 x 8 quarter at most 3 colours and the background.</summary>
    public const int TileSize = 16;
    public const int ColoursPerCell = 4;
    /// <summary>Different tiles in a game (each 4 character cells).</summary>
    public const int MaxTiles = 256;
    /// <summary>Smaller than the Apple IIgs's 256 x 256 (the user: the C64 editor more limited in map size); maps are read from the
    /// disk a piece at a time.</summary>
    public const int MaxMapWidth = 128, MaxMapHeight = 128;
    public const int MaxMaps = 32;
    /// <summary>A character's or an object's picture: one tile, 16 x 16.</summary>
    public const int MaxSpriteWidth = 16, MaxSpriteHeight = 16;
    public const int MaxCharactersPerMap = 32;
    public const int MaxObjectsPerMap = 256;
    /// <summary>A D81: 80 tracks x 40 sectors x 256 bytes.</summary>
    public const int DiskBytes = 80 * 40 * 256;

    /// <summary>The nearest of the 16 (by eye: green weighs most).</summary>
    public static int NearestIndex(byte r, byte g, byte b)
    {
        int best = 0;
        long bestD = long.MaxValue;
        for (int i = 0; i < Palette.Length; i++)
        {
            int pr = (int)(Palette[i] >> 16) & 255, pg = (int)(Palette[i] >> 8) & 255, pb = (int)Palette[i] & 255;
            long d = 3L * (r - pr) * (r - pr) + 4L * (g - pg) * (g - pg) + 2L * (b - pb) * (b - pb);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    public static bool IsPaletteColour(byte r, byte g, byte b) => Array.IndexOf(Palette, ((uint)r << 16) | ((uint)g << 8) | b) >= 0;

    /// <summary>The event commands the C64 player runs (Player/c64: main.s, extra.s, extra2.s, extra3.s).</summary>
    public static bool Runs(EventCommandType type) => type is EventCommandType.ShowText or EventCommandType.WhenChoice or EventCommandType.EndChoices
        or EventCommandType.ConditionalBranchVariable or EventCommandType.ConditionalBranchSwitch or EventCommandType.Else or EventCommandType.EndBranch
        or EventCommandType.SetVariable or EventCommandType.SetSwitch or EventCommandType.ControlSelfSwitch or EventCommandType.Label or EventCommandType.GoToLabel
        or EventCommandType.Calculate or EventCommandType.AdvancedIf or EventCommandType.While or EventCommandType.EndWhile or EventCommandType.RepeatTimes or EventCommandType.EndRepeat
        or EventCommandType.BreakLoop or EventCommandType.NextLoop or EventCommandType.SelectCase or EventCommandType.Case or EventCommandType.CaseElse or EventCommandType.EndSelect
        or EventCommandType.WaitUntil or EventCommandType.Wait or EventCommandType.ChangeMap or EventCommandType.JoinParty
        or EventCommandType.GiveItem or EventCommandType.RemoveItem or EventCommandType.ChangeHp or EventCommandType.ChangeStat
        or EventCommandType.PlaySound or EventCommandType.PlayMusic or EventCommandType.StopMusic or EventCommandType.FadeMusicIn
        or EventCommandType.SaveGame or EventCommandType.LoadGame or EventCommandType.OpenSaveLoadScreen or EventCommandType.AllowSaving or EventCommandType.GameOver
        or EventCommandType.ReturnToTitle or EventCommandType.QuitGame or EventCommandType.CallCommonEvent or EventCommandType.ReturnFromCommon
        or EventCommandType.U6SayText or EventCommandType.U6AskDirection or EventCommandType.ThingInfo or EventCommandType.U6RunEventHere or EventCommandType.U6DoVerb
        or EventCommandType.GetGameData or EventCommandType.MoveObject or EventCommandType.PicklockDoor or EventCommandType.U6SceneTypeText or EventCommandType.U6ShowMapView or EventCommandType.U6FireMissile
        or EventCommandType.Teleport or EventCommandType.ChangeTile or EventCommandType.CreateObject or EventCommandType.DeleteObject or EventCommandType.DeleteObjectSelf
        or EventCommandType.SetDoorState or EventCommandType.PlaceCharacter or EventCommandType.KillCharacter or EventCommandType.SetTime
        or EventCommandType.LearnSpell or EventCommandType.Shop or EventCommandType.ChangeFoodLevel or EventCommandType.U6RiseLevel or EventCommandType.U6RunLevelEvent or EventCommandType.U6Meditate
        or EventCommandType.U6SceneBegin or EventCommandType.U6SceneText or EventCommandType.U6SceneChoice or EventCommandType.U6SceneWaitKey or EventCommandType.U6SceneRemove or EventCommandType.U6SceneEnd or EventCommandType.U6SetGender or EventCommandType.U6ScenePicture
        or EventCommandType.ChangeName or EventCommandType.ChangeState or EventCommandType.ModifyAilments
        or EventCommandType.StopConversation or EventCommandType.End or EventCommandType.Comment;
}
