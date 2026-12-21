using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>While a game is packed (Apple IIgs, Commodore 64): things lying on others on the other's square; put back where the project has them afterwards.</summary>
internal sealed class WholeSquares : IDisposable
{
    private readonly List<(object Thing, int X, int Y)> _was = new();
    public WholeSquares(IEnumerable<MapData> maps, ObjectDatabase objects)
    {
        foreach (var map in maps)
            foreach (var (thing, at) in U6Squares.OnTheirSupport(map, id => objects.Objects.FirstOrDefault(d => d.Id == id)))
                if (thing is ObjectInstance o) { _was.Add((o, o.X, o.Y)); (o.X, o.Y) = at; }
                else if (thing is PlacedItemInstance i) { _was.Add((i, i.X, i.Y)); (i.X, i.Y) = at; }
    }
    public void Dispose()
    {
        foreach (var (thing, x, y) in _was)
            if (thing is ObjectInstance o) (o.X, o.Y) = (x, y);
            else if (thing is PlacedItemInstance i) (i.X, i.Y) = (x, y);
    }
}
