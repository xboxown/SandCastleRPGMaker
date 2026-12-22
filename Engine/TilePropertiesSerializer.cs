using System.IO;
using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

public static class TilePropertiesSerializer
{
    private static readonly JsonSerializerOptions Options = new() { WriteIndented = true };

    public static void Save(TilePropertiesDatabase db, string path)
    {
        File.WriteAllText(path, JsonSerializer.Serialize(db, Options));
    }

    public static TilePropertiesDatabase Load(string path)
    {
        var db = JsonSerializer.Deserialize<TilePropertiesDatabase>(File.ReadAllText(path), Options)
               ?? throw new InvalidDataException($"Could not parse tile properties file: {path}");
        foreach (var props in db.ByTileKey.Values) { props.MovePresetOffName(); props.WaterPresetIsWater(); } // picking a preset no longer renames the tile
        return db;
    }
}
