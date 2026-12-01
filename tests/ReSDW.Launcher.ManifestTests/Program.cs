using System.IO.Compression;
using System.Reflection;
using Android.App;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

var root = Directory.CreateTempSubdirectory("resdw-manifest-tests-");
try
{
    Application.Context = new TestContext(root.FullName);
    TestConsoleCommandsIdCasing(root.CreateSubdirectory("ConsoleCommands"));
    TestNestedManifestFields(root.CreateSubdirectory("ContentPack"));
    TestRestoreModBackup();
    Console.WriteLine("Passed 3 manifest regression tests.");
}
finally
{
    root.Delete(recursive: true);
}

static void TestConsoleCommandsIdCasing(DirectoryInfo folder)
{
    string[] keys = ["UniqueID", "UniqueId", "uniqueID", "uniqueId", "uniqueid", "uNiQuEiD"];
    foreach (string key in keys)
    {
        var mod = ParseManifest(folder, $$"""
            {
              "{{key}}": "SMAPI.ConsoleCommands",
              "name": "Console Commands",
              "aUtHoR": "SMAPI",
              "description": "Adds console commands.",
              "version": "4.5.2"
            }
            """);

        Assert(!mod.Broken, $"{key}: {mod.BrokenReason}");
        Assert(mod.UniqueId == "SMAPI.ConsoleCommands", $"Read UniqueID from {key}.");
        Assert(mod.Name == "Console Commands", "Read lower-case name.");
        Assert(mod.Author == "SMAPI", "Read mixed-case author.");
        Assert(mod.Description == "Adds console commands.", "Read lower-case description.");
        Assert(mod.Version == "4.5.2", "Read lower-case version.");
    }
}

static void TestNestedManifestFields(DirectoryInfo folder)
{
    var mod = ParseManifest(folder, """
        {
          "uniqueid": "Example.Pack",
          "vErSiOn": { "majorversion": 1, "MinorVERSION": 2, "Patchversion": 3 },
          "contentpackfor": { "UniqueId": "Pathoschild.ContentPatcher" },
          "dEpendencies": [
            { "uniqueid": "Example.Required", "ISREQUIRED": true },
            { "uniqueId": "Example.Optional", "isrequired": false },
            { "UNIQUEID": "Example.RequiredByDefault" }
          ],
          "updatekeys": [" Nexus:42 ", ""]
        }
        """);

    Assert(!mod.Broken, mod.BrokenReason ?? "Parse mixed-case content pack.");
    Assert(mod.IsContentPack, "Recognize lower-case ContentPackFor.");
    Assert(mod.Version == "1.2.3", "Read case-insensitive version components.");
    Assert(mod.RequiredDependencies.SequenceEqual(
        ["Pathoschild.ContentPatcher", "Example.Required", "Example.RequiredByDefault"]),
        "Read required dependencies and exclude the optional dependency.");
    Assert(mod.UpdateKeys.SequenceEqual(["Nexus:42"]), "Read and trim lower-case UpdateKeys.");
    Assert(mod.Url == "https://www.nexusmods.com/stardewvalley/mods/42", "Resolve the update URL.");
}

static void TestRestoreModBackup()
{
    PathsConfig.EnsureCoreDirectories();
    const string zipName = "mod-backup.zip";
    using (var zip = ZipFile.Open(Path.Combine(PathsConfig.BackupsDir, zipName), ZipArchiveMode.Create))
    {
        WriteEntry(zip, "ConsoleCommands/manifest.json", """{"UniqueId":"SMAPI.ConsoleCommands"}""");
        WriteEntry(zip, "BrokenMod/manifest.json", """{"Name":"Missing ID"}""");
    }

    Assert(ModService.RestoreModBackup(zipName) == 1, "Restore ConsoleCommands from the backup.");
    var mod = ModService.ScanMods().Mods.Single();
    Assert(!mod.Broken && mod.UniqueId == "SMAPI.ConsoleCommands", "Scan the restored ConsoleCommands.");
    Assert(SpinWait.SpinUntil(() =>
    {
        if (!File.Exists(PathsConfig.LauncherLogPath)) return false;
        using var stream = new FileStream(PathsConfig.LauncherLogPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd().Contains(
            "Skipped broken mod directory 'BrokenMod': manifest.json 缺少 UniqueID 字段", StringComparison.Ordinal);
    }, TimeSpan.FromSeconds(5)), "Log the skipped folder and the parse failure.");
}

static ModItemDto ParseManifest(DirectoryInfo folder, string json)
{
    string path = Path.Combine(folder.FullName, "manifest.json");
    File.WriteAllText(path, json);
    var parse = typeof(ModService).GetMethod("ParseManifest", BindingFlags.NonPublic | BindingFlags.Static)!
        .CreateDelegate<Func<string, string, bool, ModItemDto>>();
    return parse(folder.FullName, path, true);
}

static void WriteEntry(ZipArchive zip, string path, string json)
{
    using var writer = new StreamWriter(zip.CreateEntry(path).Open());
    writer.Write(json);
}

static void Assert(bool condition, string message)
{
    if (!condition)
        throw new InvalidOperationException(message);
}
