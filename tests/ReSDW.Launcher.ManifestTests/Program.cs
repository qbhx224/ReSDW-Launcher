using System.IO.Compression;
using System.Reflection;
using Android.App;
using Mono.Cecil;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

var root = Directory.CreateTempSubdirectory("resdw-manifest-tests-");
try
{
    Application.Context = new TestContext(root.FullName);
    TestConsoleCommandsIdCasing(root.CreateSubdirectory("ConsoleCommands"));
    TestNestedManifestFields(root.CreateSubdirectory("ContentPack"));
    TestRestoreModBackup();
    TestModConfigParsing();
    TestInstallWithStrayFile(root);
    TestCoreUpdateKeepsLauncherSkiaSharp(root);
    TestRecoverWithStrayFile(root);
    TestQuarantineKeepsDirectory();
    TestGameLockProbe();
    TestPendingLaunchChanges();
    TestScreenKeyProfileLifecycle();
    Console.WriteLine("Passed 11 manifest, config, core update, launch, and screen key regression tests.");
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
          "contentpackfor": { "UniqueId": " Pathoschild.ContentPatcher " },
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
    Assert(mod.ContentPackFor == "Pathoschild.ContentPatcher", "Expose the trimmed content pack framework ID.");
    Assert(mod.Version == "1.2.3", "Read case-insensitive version components.");
    Assert(mod.RequiredDependencies.SequenceEqual(
        [" Pathoschild.ContentPatcher ", "Example.Required", "Example.RequiredByDefault"]),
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
    AssertLauncherLogContains("Skipped broken mod directory 'BrokenMod': manifest.json 缺少 UniqueID 字段");
}

static void TestModConfigParsing()
{
    var folder = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "Config"));
    string path = Path.Combine(folder.FullName, "config.json");
    Assert(ModService.ModDirectoryExists(folder.FullName) && !ModService.ModDirectoryExists(Path.Combine(folder.FullName, "missing")),
        "Distinguish a present mod directory from a stale log path.");
    const string content = """
        // Keep this comment
        {"enabled": true, "timestamp": "2026-12-01T01:23:45Z", "nested": {"key": 1,},}
        """;
    ModService.WriteModConfig(folder.FullName, content);
    var config = ModService.ReadModConfigStructured(folder.FullName);
    Assert(config.Content == content && File.ReadAllText(path) == content, "Keep the raw config, including comments and commas.");
    Assert(config.Fields.Single(f => f.Key == "timestamp").Type == "string", "Keep ISO date strings as strings.");
    Assert(config.Normalized != null && !config.Normalized.Contains("Keep this comment", StringComparison.Ordinal),
        "Normalize a second draft for the form.");

    try
    {
        ModService.WriteModConfig(folder.FullName, """{"enabled": }""");
        throw new InvalidOperationException("Expected invalid JSON to be rejected.");
    }
    catch (FormatException ex)
    {
        Assert(ex.Message.Contains("配置 JSON 格式有误", StringComparison.Ordinal), "Report the parser error.");
    }
    Assert(File.ReadAllText(path) == content, "A failed validation keeps the original config.");
}

static void TestInstallWithStrayFile(DirectoryInfo root)
{
    const string contents = "install placeholder";
    File.WriteAllText(PathsConfig.AssembliesDir, contents);
    Assert(!File.Exists(PathsConfig.SmapiUpdateTxPath), "Start with no update transaction.");

    string bundle = root.CreateSubdirectory("core-bundle").FullName;
    WriteCoreFixture(bundle, "4.5.2.2");
    string zip = Path.Combine(root.FullName, "core.zip");
    ZipFile.CreateFromDirectory(bundle, zip);
    Assert(SmapiCoreManager.InstallSmapiCoreArchive(zip) == "4.5.2.2", "Install the validated core at the occupied path.");
    Assert(File.Exists(PathsConfig.SmapiDllPath) && !File.Exists(PathsConfig.SmapiUpdateTxPath), "Complete the installation.");
    AssertQuarantined(contents);
}

static void TestRecoverWithStrayFile(DirectoryInfo root)
{
    Directory.Move(PathsConfig.AssembliesDir, Path.Combine(root.FullName, "installed-fixture"));
    const string contents = "recovery placeholder";
    File.WriteAllText(PathsConfig.AssembliesDir, contents);
    string suffix = Guid.NewGuid().ToString("N");
    string candidate = Path.Combine(PathsConfig.ExternalFilesDir, ".smapi-candidate-" + suffix);
    WriteCoreFixture(candidate, "4.5.2.3");
    File.WriteAllText(PathsConfig.SmapiUpdateTxPath, JsonConvert.SerializeObject(new
    {
        state = "committing",
        currentPath = PathsConfig.AssembliesDir,
        candidatePath = candidate,
        backupPath = Path.Combine(PathsConfig.ExternalFilesDir, ".smapi-backup-" + suffix),
        targetVersion = "4.5.2.3"
    }));

    SmapiCoreManager.RecoverPendingUpdateIfNeeded();
    Assert(SmapiCoreManager.GetInstalledSmapiVersion() == "4.5.2.3", "Recover the complete candidate past the placeholder.");
    Assert(!Directory.Exists(candidate) && !File.Exists(PathsConfig.SmapiUpdateTxPath), "Clean up the recovered transaction.");
    AssertQuarantined(contents);
    AssertLauncherLogContains("Recovered pending SMAPI core update");
}

static void TestCoreUpdateKeepsLauncherSkiaSharp(DirectoryInfo root)
{
    string launcherSkia = Path.Combine(PathsConfig.AssembliesDir, "SkiaSharp.dll");
    File.WriteAllText(launcherSkia, "launcher SkiaSharp");

    string bundle = root.CreateSubdirectory("core-update-bundle").FullName;
    WriteCoreFixture(bundle, "4.5.2.3");
    File.WriteAllText(Path.Combine(bundle, "SkiaSharp.dll"), "archive SkiaSharp");
    string zip = Path.Combine(root.FullName, "core-update.zip");
    ZipFile.CreateFromDirectory(bundle, zip);

    Assert(SmapiCoreManager.InstallSmapiCoreArchive(zip) == "4.5.2.3", "Install the new SMAPI core.");
    Assert(File.ReadAllText(launcherSkia) == "launcher SkiaSharp", "Preserve the launcher copy of SkiaSharp.");
}

static void TestQuarantineKeepsDirectory()
{
    string marker = Path.Combine(PathsConfig.AssembliesDir, "keep.txt");
    File.WriteAllText(marker, "keep");
    using var assembliesLock = SmapiCoreManager.LockAssemblies();
    SmapiCoreManager.QuarantineStrayFileAtDirectory(PathsConfig.AssembliesDir);
    Assert(File.Exists(marker) && File.Exists(PathsConfig.SmapiDllPath), "Leave an ordinary assemblies directory in place.");
    Assert(Directory.GetFiles(PathsConfig.StagingDir, "stray-assemblies-*").Length == 2, "Do not create another quarantine entry.");
}

static void TestGameLockProbe()
{
    using (SmapiCoreManager.LockAssemblies())
        Assert(!SmapiCoreManager.IsGameRunning(), "An update in the launcher process does not count as a running game.");

    using (File.Open(PathsConfig.GameLockPath, FileMode.Open, FileAccess.ReadWrite, FileShare.None))
    {
        Assert(SmapiCoreManager.IsGameRunning(), "Detect an externally held game lock.");
        foreach (var (message, expected) in new (string?, string)[]
        {
            (null, "请先退出游戏后再更新 SMAPI"),
            ("clone busy", "clone busy")
        })
        {
            try
            {
                using var unexpected = SmapiCoreManager.LockAssemblies(message);
                throw new InvalidOperationException("Expected the game lock to prevent an assemblies update.");
            }
            catch (InvalidOperationException ex)
            {
                Assert(ex.Message == expected, "Report the appropriate game lock message.");
            }
        }
    }

    Assert(!SmapiCoreManager.IsGameRunning(), "A released game lock does not count as a running game.");
}

static void TestPendingLaunchChanges()
{
    var (visible, hidden) = ("Visible_1", "Hidden_2");
    string activeDir = AddSave(PathsConfig.SavesDir, visible);
    string hiddenDir = AddSave(PathsConfig.HiddenSavesDir, hidden);
    var store = new ModProfilesStoreDto
    {
        LastLaunchProfileId = ModProfileService.DefaultId,
        KnownSaves = [visible, hidden],
        Profiles = [new ModProfileDto { Id = "custom-profile", Name = "Custom Profile" }],
        SaveBindings = new Dictionary<string, string> { [hidden] = "custom-profile" }
    };
    string original = JsonConvert.SerializeObject(store);
    File.WriteAllText(PathsConfig.ModProfilesPath, original);

    ModProfileService.ValidateLaunchTarget(ModProfileService.DefaultId, hidden);
    Assert(!ModProfileService.HasPendingLaunchChanges(null, null), "Resume with the current profile and save layout.");
    Assert(!ModProfileService.HasPendingLaunchChanges(ModProfileService.DefaultId, visible), "Resume an already isolated save.");
    Assert(ModProfileService.HasPendingLaunchChanges(ModProfileService.DefaultId, hidden), "Changing the visible save requires a restart.");
    Assert(ModProfileService.HasPendingLaunchChanges(ModProfileService.VanillaId, visible), "Changing the active profile requires a restart.");
    Assert(File.ReadAllText(PathsConfig.ModProfilesPath) == original &&
        Directory.Exists(activeDir) && Directory.Exists(hiddenDir), "Keep the stored profile and save locations during the check.");

    store.LastLaunchProfileId = "custom-profile";
    File.WriteAllText(PathsConfig.ModProfilesPath, JsonConvert.SerializeObject(store));
    Assert(ModProfileService.HasPendingLaunchChanges(ModProfileService.DefaultId, visible), "Detect a profile change made while the game was running.");
    File.WriteAllText(PathsConfig.ModProfilesPath, original);

    string disabledMod = Directory.CreateDirectory(Path.Combine(PathsConfig.DisabledModsDir, "DisabledMod")).FullName;
    File.WriteAllText(Path.Combine(disabledMod, "manifest.json"), """{"UniqueID":"Example.DisabledMod"}""");
    Assert(ModProfileService.HasPendingLaunchChanges(ModProfileService.DefaultId, visible), "Detect a pending mod toggle for the current profile.");
    Assert(Directory.Exists(disabledMod), "Keep the disabled mod in its directory during the check.");

    static string AddSave(string root, string name)
    {
        string folder = Directory.CreateDirectory(Path.Combine(root, name)).FullName;
        File.WriteAllText(Path.Combine(folder, "SaveGameInfo"), "");
        return folder;
    }
}

static void WriteCoreFixture(string directory, string version)
{
    Directory.CreateDirectory(directory);
    foreach (string name in new[] { "StardewModdingAPI", "SMAPI.Toolkit", "SMAPI.Toolkit.CoreInterfaces" })
    {
        using var assembly = AssemblyDefinition.CreateAssembly(
            new AssemblyNameDefinition(name, Version.Parse(version)), name, ModuleKind.Dll);
        assembly.Write(Path.Combine(directory, name + ".dll"));
    }
}

static void TestScreenKeyProfileLifecycle()
{
    const string modId = "Example.ScreenKeyLifecycle";
    string pluginDir = ScreenKeyService.ScreenKeyDir;
    Assert(ScreenKeyService.EnsureEmptyPresetForModProfile("not-installed", "未安装", null) is null
        && ScreenKeyService.RemoveButtonsForMods([modId], allPresets: true) == 0
        && !Directory.Exists(pluginDir), "Missing patches must not create config or block mod operations.");

    Directory.CreateDirectory(pluginDir);
    File.WriteAllBytes(Path.Combine(pluginDir, "ScreenKeyOverlay.dll"), []);
    File.WriteAllText(ScreenKeyService.ScreenKeyConfigPath, """{"StartCollapsed":false}""");
    ScreenKeyService.SavePreset(new JObject { ["Id"] = "default-smart" });

    var config = (JObject)JObject.FromObject(ScreenKeyService.GetState())["config"]!;
    Assert(config.Value<bool>("AutoCollapseAfterPress") && !config.Value<bool>("StartCollapsed"),
        "Backfill auto-collapse and keep the previous startup choice.");
    config["AutoCollapseAfterPress"] = false;
    ScreenKeyService.SaveConfig(config);
    Assert(!ReadConfig().Value<bool>("AutoCollapseAfterPress"), "Persist an explicit false for auto-collapse.");

    ScreenKeyService.SavePreset(new JObject { ["Id"] = "profile-collision" });
    string? collision = ScreenKeyService.EnsureEmptyPresetForModProfile("collision", "冲突", null);
    Assert(collision == "profile-collision-2"
        && ScreenKeyService.EnsureEmptyPresetForModProfile("collision", "冲突", collision) == collision
        && ActivePresetId() == "default-smart", "Resolve an ID collision without changing the active preset.");

    string folder = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "ScreenKeyLifecycle")).FullName;
    File.WriteAllText(Path.Combine(folder, "manifest.json"), $$"""{"uniqueID":"{{modId}}"}""");
    var profile = ModProfileService.CreateProfileFromCurrent("按键联动");
    string presetId = profile.ScreenKeyPresetId ?? throw new Exception("Expected a linked preset.");
    Assert(ActivePresetId() == presetId && ((JArray)ReadPreset(presetId)["Buttons"]!).Count == 0,
        "A newly active profile gets an empty preset.");

    var renamed = ModProfileService.UpdateProfile(profile.Id, "按键联动改名", profile.EnabledModIds, applyNow: true);
    Assert(renamed.ScreenKeyPresetId == presetId && (string?)ReadPreset(presetId)["Name"] == "按键联动改名"
        && (string?)ReadPreset(presetId)["Description"] == "与模组方案「按键联动改名」自动关联",
        "Rename the linked preset without changing its ID.");

    var match = new JObject { ["ModId"] = modId.ToLowerInvariant(), ["Label"] = "FK" };
    var unrelated = new JObject { ["ModId"] = "Example.Other", ["Label"] = "other" };
    ScreenKeyService.SavePreset(new JObject { ["Id"] = presetId, ["Buttons"] = new JArray(match.DeepClone(), unrelated.DeepClone()) });
    ScreenKeyService.SavePreset(new JObject { ["Id"] = "other-preset", ["Buttons"] = new JArray(match.DeepClone()) });
    var withCustomButtons = ReadConfig();
    withCustomButtons["CustomButtons"] = new JArray(match.DeepClone());
    ScreenKeyService.SaveConfig(withCustomButtons);

    var moves = new List<(string OriginalPath, string MovedPath)>();
    string? attemptedPresetId = null;
    try
    {
        var pending = ModProfileService.ApplyLaunchChanges("custom-profile", null, moves);
        attemptedPresetId = pending.Store.Profiles.Single(p => p.Id == "custom-profile").ScreenKeyPresetId;
        Assert(attemptedPresetId is not null && ActivePresetId() == attemptedPresetId,
            "A legacy profile receives its preset before the game starts.");
        Assert(((JArray)ReadPreset(presetId)["Buttons"]!).Count == 2,
            "Automatic profile switching preserves saved shortcuts.");
    }
    finally
    {
        for (int i = moves.Count - 1; i >= 0; --i)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(moves[i].OriginalPath)!);
            Directory.Move(moves[i].MovedPath, moves[i].OriginalPath);
        }
        ModProfileService.EndLaunchChanges();
    }
    Assert(ActivePresetId() == presetId && !File.Exists(Path.Combine(ScreenKeyService.ScreenKeyPresetsDir, attemptedPresetId + ".json")),
        "A failed launch restores the prior preset and removes the uncommitted one.");

    Assert(ModService.ToggleMod(folder, enable: false), "Disable the mod fixture.");
    Assert(((JArray)ReadPreset(presetId)["Buttons"]!).Count == 1
        && ((JArray)ReadPreset("other-preset")["Buttons"]!).Count == 1
        && ((JArray)ReadConfig()["CustomButtons"]!).Count == 0,
        "Disabling a mod removes matching buttons from the active preset and custom buttons only.");
    string disabled = Path.Combine(PathsConfig.DisabledModsDir, Path.GetFileName(folder));
    Assert(ModService.DeleteModsSafely([disabled]) == 1
        && ((JArray)ReadPreset("other-preset")["Buttons"]!).Count == 0,
        "Uninstalling a mod removes its shortcuts from inactive presets as well.");

    ModProfileService.DeleteProfile(profile.Id);
    Assert(!File.Exists(Path.Combine(ScreenKeyService.ScreenKeyPresetsDir, presetId + ".json"))
        && ActivePresetId() == "default-smart", "Deleting the active profile restores the protected default preset.");

    static JObject ReadConfig() => JObject.Parse(File.ReadAllText(ScreenKeyService.ScreenKeyConfigPath));
    static JObject ReadPreset(string id) =>
        JObject.Parse(File.ReadAllText(Path.Combine(ScreenKeyService.ScreenKeyPresetsDir, id + ".json")));
    static string? ActivePresetId() => ReadConfig().Value<string>("ActivePresetId");
}

static void AssertQuarantined(string contents)
{
    Assert(Directory.EnumerateFiles(PathsConfig.StagingDir, "stray-assemblies-*")
        .Any(path => File.ReadAllText(path) == contents), "Keep the original placeholder bytes in staging.");
}

static void AssertLauncherLogContains(string message)
{
    Assert(SpinWait.SpinUntil(() =>
    {
        if (!File.Exists(PathsConfig.LauncherLogPath)) return false;
        using var stream = new FileStream(PathsConfig.LauncherLogPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd().Contains(message, StringComparison.Ordinal);
    }, TimeSpan.FromSeconds(5)), $"Missing log message: {message}");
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
