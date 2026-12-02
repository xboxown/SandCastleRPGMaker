// A copy of a ProDOS game disk (.2mg) with some of its files replaced: mkdisk in.2mg out.2mg VOLUME NAME=file ...
// (the headless KEGS test: the F5 disk with a newly built SANDCASTLE - tools/kegs_headless/README.txt)
using SandcastleRpgMaker.Engine;
var files = ProDosVolume.ReadFiles(File.ReadAllBytes(args[0]));
var vol = new ProDosVolume(args[2]);
var swap = args.Skip(3).Select(a => a.Split('=', 2)).ToDictionary(p => p[0].ToUpperInvariant(), p => p[1]);
foreach (var f in files) vol.Add(f.Name, f.FileType, f.AuxType, swap.TryGetValue(f.Name, out var path) ? File.ReadAllBytes(path) : f.Data);
File.WriteAllBytes(args[1], ProDosVolume.Wrap2mg(vol.Build()));
Console.WriteLine($"{args[1]}: {files.Count} files");
