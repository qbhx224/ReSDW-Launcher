using System.IO.Compression;
using System.Reflection;
using Android.App;
using Mono.Cecil;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;
using ReSDW.Launcher.Services;

var root = Directory.CreateTempSubdirectory("resdw-manifest-tests-");
try
{
    Application.Context = new TestContext(root.FullName);
    HostLocale.SetOverrideForTests(HostLanguage.ZhHans);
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
    TestHeavyModPerfConfigConflict();
    TestModTestedVersions();
    TestModCompatibility();
    TestModUpdateDownloadPages();
    TestModUpdateKeys();
    TestCachedModUpdates();
    TestModAliases();
    TestArchiveExtractorRarDetection(root);
    TestModTranslationLifecycle(root);
    TestLegacyXnbModRejection(root);
    TestHiddenSaveMorningRestore();
    TestSaveImportValidation(root);
    TestPluginScanSkipsDataDirs();
    TestFlatRootModArchiveInstall(root);
    Console.WriteLine("Passed 25 manifest, config, core update, launch, screen key, compatibility, mod update, alias, archive, translation, XNB, save safety, plugin scan, and flat-zip mod install regression tests.");
    HostLocalizationTests.Run();
    CoopTests.Run();
    ProfileBundleTests.Run();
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
    ScreenKeyService.SavePreset(new JObject { ["Id"] = "profile-default" });

    var config = (JObject)JObject.FromObject(ScreenKeyService.GetState())["config"]!;
    Assert(config.Value<bool>("AutoCollapseAfterPress") && !config.Value<bool>("StartCollapsed"),
        "Backfill auto-collapse and keep the previous startup choice.");
    config["AutoCollapseAfterPress"] = false;
    ScreenKeyService.SaveConfig(config);
    Assert(!ReadConfig().Value<bool>("AutoCollapseAfterPress"), "Persist an explicit false for auto-collapse.");

    Assert(ScreenKeyService.EnsureEmptyPresetForModProfile("vanilla", "原版无模组", null) is null,
        "Vanilla (no-mod) profile must never get a screen-key preset.");

    ScreenKeyService.SavePreset(new JObject { ["Id"] = "profile-collision" });
    string? collision = ScreenKeyService.EnsureEmptyPresetForModProfile("collision", "冲突", null);
    Assert(collision == "profile-collision-2"
        && ScreenKeyService.EnsureEmptyPresetForModProfile("collision", "冲突", collision) == collision
        && ActivePresetId() == "profile-default", "Resolve an ID collision without changing the active preset.");

    string folder = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "ScreenKeyLifecycle")).FullName;
    File.WriteAllText(Path.Combine(folder, "manifest.json"), $$"""{"uniqueID":"{{modId}}"}""");
    var profile = ModProfileService.CreateProfileFromCurrent("按键联动");
    string presetId = profile.ScreenKeyPresetId ?? throw new Exception("Expected a linked preset.");
    var starterButtons = (JArray)ReadPreset(presetId)["Buttons"]!;
    Assert(ActivePresetId() == presetId && starterButtons.Count == 2
        && starterButtons.Any(b => (string?)b["Id"] == "builtin-emote")
        && starterButtons.Any(b => (string?)b["Id"] == "builtin-smapi-cmd"),
        "A newly active profile gets starter Emote and SMAPI Command buttons.");

    var customPreset = ReadPreset(presetId);
    customPreset["Buttons"]!.Single(b => (string?)b["Id"] == "builtin-smapi-cmd")["Label"] = "我的指令";
    ScreenKeyService.SavePreset(customPreset);
    HostLocale.SetOverrideForTests(HostLanguage.En);
    try
    {
        var presets = JObject.FromObject(ScreenKeyService.GetState())["presets"]!;
        var buttons = presets.Single(p => (string?)p["Id"] == presetId)["Buttons"]!;
        Assert(buttons.Any(b => (string?)b["Label"] == "Emote") && buttons.Any(b => (string?)b["Label"] == "我的指令"),
            "Localize built-in button labels without changing user labels.");
        Assert(ReadPreset(presetId)["Buttons"]!.Any(b => (string?)b["Label"] == "表情"),
            "Displaying a preset in a different language must not rewrite it.");
    }
    finally
    {
        HostLocale.SetOverrideForTests(HostLanguage.ZhHans);
    }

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
        && ActivePresetId() == "profile-default", "Deleting the active profile restores the protected default preset.");

    static JObject ReadConfig() => JObject.Parse(File.ReadAllText(ScreenKeyService.ScreenKeyConfigPath));
    static JObject ReadPreset(string id) =>
        JObject.Parse(File.ReadAllText(Path.Combine(ScreenKeyService.ScreenKeyPresetsDir, id + ".json")));
    static string? ActivePresetId() => ReadConfig().Value<string>("ActivePresetId");
}

static void TestModTestedVersions()
{
    const string cjbId = "CJBok.CheatsMenu";
    var raw = new ModUpdateCheckResultDto();
    foreach (var (latestVersion, untested) in new[] { ("1.43.0", true), ("1.42.0", false), ("1.41.0", false) })
    {
        raw.Updates[cjbId] = new ModUpdateItemDto { UniqueId = cjbId, InstalledVersion = "1.42.0", LatestVersion = latestVersion };
        var projected = ModUpdateService.WithIgnoreRules(raw, new(StringComparer.OrdinalIgnoreCase)).Updates[cjbId];
        Assert(projected.TestedMaxVersion == "1.42.0" && projected.UntestedUpdate == untested,
            $"Report whether CJB Cheats Menu {latestVersion} exceeds the tested maximum.");
    }

    var cjb = new ModItemDto { UniqueId = cjbId, Version = "1.43.0", Enabled = true };
    ModCompatService.EvaluateScan(new ModScanResponseDto { Mods = [cjb] }, null);
    Assert(cjb.Compat is { Status: "untested_version", UntestedVersion: true, HasIssue: false },
        "Replace a verified status for a newer version with a non-blocking notice.");

    var spaceCore = new ModItemDto { UniqueId = "spacechase0.SpaceCore", Version = "1.29.0", Enabled = true };
    var plugin = new ModFixPluginDto { Id = "SpaceCoreFix", Name = "SpaceCore", Enabled = true };
    var installedPlugins = new Lazy<List<ModFixPluginDto>>(() => [plugin]);
    ModCompatService.EvaluateScan(new ModScanResponseDto { Mods = [spaceCore] }, installedPlugins);
    Assert(spaceCore.Compat is { Status: "needs_smapi", UntestedVersion: true, TestedMaxVersion: "1.28.4" },
        "Preserve the core upgrade requirement for a version above the tested maximum.");

    WriteCoreFixture(PathsConfig.AssembliesDir, "4.5.2.5");
    var scan = ModCompatService.EvaluateScan(new ModScanResponseDto { Mods = [spaceCore] }, installedPlugins);
    Assert(spaceCore.Compat is { Status: "untested_version", Severity: "info", HasIssue: false, UntestedVersion: true,
            TestedMaxVersion: "1.28.4", Plugins: [{ Enabled: true }] } &&
        spaceCore.Compat.Reason.Contains("v1.28.4") && spaceCore.Compat.Reason.Contains("v1.29.0") &&
        scan.CompatNeedsAttentionCount == 0 && ModCompatService.GetCriticalModPaths([spaceCore]).Count == 0,
        "Report a newer SpaceCore with the enabled patch without counting an issue or blocking launch.");

    plugin.Enabled = false;
    scan = ModCompatService.EvaluateScan(new ModScanResponseDto { Mods = [spaceCore] }, installedPlugins);
    Assert(spaceCore.Compat is { Status: "needs_patch", HasIssue: true, UntestedVersion: true, TestedMaxVersion: "1.28.4" } &&
        scan.CompatNeedsAttentionCount == 1, "Preserve the patch requirement above the tested maximum.");
}

static void TestModCompatibility()
{
    const string criticalId = "SPACECHASE0.BiggerBackpack";
    const string compatibleId = "annosz.uiinfosuite2";
    const string patchedId = "Esca.FarmTypeManager";
    string criticalPath = Install(criticalId, PathsConfig.ModsDir);
    string compatiblePath = Install(compatibleId, PathsConfig.DisabledModsDir);
    Install(patchedId, PathsConfig.ModsDir);

    var scan = ModService.ScanMods();
    Assert(scan.CompatVersion == "2026.12.30.1", "Load embedded compatibility catalog without a local cache.");
    Assert(scan.CompatIncompatibleCount == 1 && scan.CompatNeedsAttentionCount == 2, "Count enabled mods needing action.");
    Assert(Find(scan, compatibleId).Compat is { Status: "verified", HasIssue: false }, "Match verified aliases case-insensitively.");
    Assert(Find(scan, patchedId).Compat is { Status: "needs_patch", Plugins: [{ Installed: false }] }, "Report a missing patch.");
    Assert(ModCompatService.CheckCriticalModsForLaunch(null, null).Mods.Single().FolderPath == criticalPath,
        "Check currently enabled mods for a launch without a profile.");

    string plugin = Path.Combine(PathsConfig.ModFixesDir, "FarmTypeManagerFix.dll.disabled");
    File.WriteAllText(plugin, "");
    Assert(Find(ModService.ScanMods(), patchedId).Compat is { Status: "needs_patch", Plugins: [{ Installed: true, Enabled: false }] },
        "Distinguish installed but disabled patches from missing patches.");
    ModFixService.TogglePlugin("FarmTypeManagerFix", enable: true);
    Assert(Find(ModService.ScanMods(), patchedId).Compat is { Status: "ready", HasIssue: false }, "Clear issue when requirements are met.");

    const string tcpId = "ZeroXPatch.TextureCachePurge";
    const string stabilizerId = "ZeroXPatch.StardewStabilizer";
    Install(tcpId, PathsConfig.ModsDir);
    Install(stabilizerId, PathsConfig.ModsDir);
    var withoutPerfFix = ModService.ScanMods();
    Assert(Find(withoutPerfFix, tcpId).Compat is null && Find(withoutPerfFix, stabilizerId).Compat is null,
        "Allow TextureCachePurge and StardewStabilizer normally when HeavyModPerfFix is not enabled.");

    File.WriteAllText(Path.Combine(PathsConfig.ModFixesDir, "HeavyModPerfFix.dll.disabled"), "");
    var disabledPerfFix = ModService.ScanMods();
    Assert(Find(disabledPerfFix, tcpId).Compat is null && Find(disabledPerfFix, stabilizerId).Compat is null,
        "Do not warn when HeavyModPerfFix is installed but disabled.");

    ModFixService.TogglePlugin("HeavyModPerfFix", enable: true);
    var withPerfFix = ModService.ScanMods();
    Assert(Find(withPerfFix, tcpId).Compat is { Status: "caution", Severity: "warn", HasIssue: true }
        && Find(withPerfFix, stabilizerId).Compat is { Status: "caution", Severity: "warn", HasIssue: true },
        "Warn to disable TextureCachePurge and StardewStabilizer when HeavyModPerfFix is enabled.");
    ModFixService.TogglePlugin("HeavyModPerfFix", enable: false);

    var profile = ModProfileService.CreateProfileFromCurrent("兼容性测试");
    ModProfileService.UpdateProfile(profile.Id, profile.Name, [criticalId, compatibleId], applyNow: false);
    string disabledCriticalPath = ModService.ToggleModWithPath(criticalPath, enable: false)!;
    string save = "CompatFarm_12345";
    string saveDir = Directory.CreateDirectory(Path.Combine(PathsConfig.SavesDir, save)).FullName;
    File.WriteAllText(Path.Combine(saveDir, "SaveGameInfo"), "");
    ModProfileService.BindSaveToProfile(save, profile.Id);
    Assert(!ModCompatService.CheckCriticalModsForLaunch(null, null).HasCritical &&
        Find(ModService.ScanMods(), criticalId).Compat is { Status: "incompatible", Severity: "info", HasIssue: false },
        "Keep explanation for disabled critical mods and suppress warnings.");
    Assert(ModCompatService.CheckCriticalModsForLaunch(null, save).Mods.Single().FolderPath == disabledCriticalPath,
        "Resolve the target save's profile and detect a currently disabled critical mod it would enable.");
    Assert(!ModCompatService.CheckCriticalModsForLaunch(ModProfileService.VanillaId, save).HasCritical,
        "An explicit vanilla launch overrides a save's binding.");

    var moves = new List<(string OriginalPath, string MovedPath)>();
    try
    {
        var pending = ModProfileService.ApplyLaunchChanges(null, save, moves, disableCriticalMods: true);
        Assert(pending.Store.ActiveProfileId == profile.Id && pending.EnabledCount == 1 &&
            Directory.Exists(disabledCriticalPath) && Directory.Exists(Path.Combine(PathsConfig.ModsDir, Path.GetFileName(compatiblePath))) &&
            pending.Store.Profiles.Single(p => p.Id == profile.Id).EnabledModIds.Contains(criticalId, StringComparer.OrdinalIgnoreCase),
            "Disable critical mods within the launch plan, enable safe mods, and preserve the saved profile.");

        bool blockedToggle = false;
        try
        {
            ModService.ToggleMod(disabledCriticalPath, enable: true);
        }
        catch (InvalidOperationException ex)
        {
            blockedToggle = ex.Message.Contains("正在启动", StringComparison.Ordinal);
        }
        Assert(blockedToggle, "Manual mod toggle must be blocked while launch changes are pending.");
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

    const string update = """
        {"schemaVersion":1,"version":"test-catalog","rules":[{"modId":"annosz.uiinfosuite2","status":"caution","severity":"warn"}]}
        """;
    string hash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(update)));
    Assert(!ModCompatService.TryUpdateCacheFromRemote(update + " ", hash), "Reject bytes with the wrong SHA-256.");
    Assert(ModCompatService.TryUpdateCacheFromRemote(update, hash) && File.ReadAllText(PathsConfig.ModCompatPath) == update &&
        ModService.ScanMods().CompatVersion == "test-catalog", "Atomically replace the cache and refresh in-memory rules.");

    static ModItemDto Find(ModScanResponseDto scan, string id) => scan.Mods.Single(mod => mod.UniqueId == id);

    static string Install(string id, string root)
    {
        string dir = Directory.CreateDirectory(Path.Combine(root, id)).FullName;
        File.WriteAllText(Path.Combine(dir, "manifest.json"), $$"""{"UniqueID":"{{id}}","Name":"{{id}}","Version":"1.0.0"}""");
        return dir;
    }
}

static void TestModUpdateDownloadPages()
{
    const string nexus = "https://www.nexusmods.com/stardewvalley/mods/44436";
    const string files = nexus + "?tab=files";
    foreach (string url in new[] { nexus, nexus + "/", nexus + "?tab=description", nexus + "/?tab=files" })
        Assert(ModUpdateService.NormalizeDownloadPageUrl(url, null) == (files, "nexus"), $"Normalize {url} to Nexus Files.");
    Assert(ModUpdateService.NormalizeDownloadPageUrl(null, ["Nexus:44436@main"]) == (files, "nexus"),
        "Derive the Files page from a Nexus update key with a subkey.");

    const string github = "https://github.com/example/mod/releases/tag/v2.0.0";
    const string moddrop = "https://www.moddrop.com/stardew-valley/mods/123/example";
    Assert(ModUpdateService.NormalizeDownloadPageUrl(github, ["Nexus:44436"]) == (github, "github"), "Preserve a suggested GitHub release.");
    Assert(ModUpdateService.NormalizeDownloadPageUrl(moddrop, null) == (moddrop, "moddrop"), "Preserve a ModDrop URL.");
    Assert(ModUpdateService.NormalizeDownloadPageUrl(null, ["GitHub:example/mod"]) ==
        ("https://github.com/example/mod", "github"), "Fall back to the GitHub project page.");
}

static void TestModUpdateKeys()
{
    string[] valid = ["Nexus:44436@main", "GitHub:a/b", "moddrop:12", "CurseForge:30", "Chucklefish:7"];
    var keys = ModUpdateService.GetValidUpdateKeys(
        [null!, "", " ", "Nexus:-1", "Nexus:???", "Nexus:0", "Nexus:000", "Nexus:1@", "GitHub:a", "GitHub:/b",
         "GitHub:a/b/c", "GitHub:a b/c", "Other:12", "  Nexus:44436@main ", ..valid, "MODDROP:12"]);
    Assert(keys.SequenceEqual(valid), "Send only trimmed, valid update keys, including supported subkeys.");
    Assert(ModUpdateService.GetValidUpdateKeys(null).Length == 0 &&
        ModUpdateService.GetValidUpdateKeys([]).Length == 0, "Skip content packs with no update keys.");
}

static void TestCachedModUpdates()
{
    const string latest = "2.0.0";
    string[] ids = ["Example.Equal", "Example.Newer", "Example.Removed", "Example.Prerelease"];
    var result = new ModUpdateCheckResultDto { CheckedAtMs = 1000, CheckedCount = ids.Length };
    foreach (string id in ids)
    {
        string version = id == ids[3] ? "2.0.0-rc.2" : "1.0.0";
        WriteManifest(id, version);
        result.Updates[id.ToLowerInvariant()] = new ModUpdateItemDto
        {
            UniqueId = id, InstalledVersion = version, LatestVersion = latest,
            Url = "https://www.nexusmods.com/stardewvalley/mods/44436?tab=files", Source = "nexus"
        };
    }
    const string contentPack = "Example.ContentPack";
    WriteManifest(contentPack, "1.0.0", withUpdateKeys: false);
    result.Updates.Add(contentPack, new ModUpdateItemDto { UniqueId = contentPack, LatestVersion = latest });

    string cacheFile = Path.Combine(PathsConfig.CacheDir, "mod-updates-cache.json");
    AtomicFile.WriteAllText(cacheFile, JsonConvert.SerializeObject(result));
    Assert(ModUpdateService.GetCachedUpdates().UpdateCount == 4, "Load checked updates from disk and discard packs with no update key.");

    string ignoredId = ids[3];
    var skipped = ModUpdateService.IgnoreModUpdate(ignoredId.ToUpperInvariant(), "version", latest);
    Assert(skipped.UpdateCount == 3 && skipped.Ignored[ignoredId].Version == latest, "Skip this release, using case-insensitive IDs.");
    Assert(!ModUpdateService.GetCachedUpdates().Updates.ContainsKey(ignoredId), "Apply the saved skip rule when reading the cache.");
    Assert(!ModUpdateService.WithIgnoreRules(result, skipped.Ignored).Updates.ContainsKey(ignoredId), "Hide the skipped version.");
    var newer = new ModUpdateCheckResultDto();
    newer.Updates[ignoredId] = new ModUpdateItemDto { UniqueId = ignoredId, LatestVersion = "2.0.1" };
    Assert(ModUpdateService.WithIgnoreRules(newer, skipped.Ignored).Updates.ContainsKey(ignoredId), "A newer release appears after a version skip.");
    newer.Updates[ignoredId] = new ModUpdateItemDto { UniqueId = ignoredId, LatestVersion = "2.0.0-rc.9" };
    Assert(!ModUpdateService.WithIgnoreRules(newer, skipped.Ignored).Updates.ContainsKey(ignoredId), "Hide releases older than the skipped version too.");

    var permanent = ModUpdateService.IgnoreModUpdate(ignoredId, "all", null);
    newer.Updates[ignoredId] = new ModUpdateItemDto { UniqueId = ignoredId, LatestVersion = "99.0.0" };
    Assert(permanent.UpdateCount == 3 && ModUpdateService.WithIgnoreRules(newer, permanent.Ignored).UpdateCount == 0,
        "A permanent rule hides all releases.");
    string ignoreFile = Path.Combine(PathsConfig.InternalConfigDir, "mod-updates-ignored.json");
    Assert(JObject.Parse(File.ReadAllText(ignoreFile))[ignoredId.ToLowerInvariant()]?.Value<string>("mode") == "all",
        "Persist ignore rules under InternalConfigDir.");
    var restored = ModUpdateService.UnignoreModUpdate(ignoredId);
    Assert(restored.UpdateCount == 4 && !restored.Ignored.ContainsKey(ignoredId), "Restore the cached update immediately.");

    // Batch ignore currently installed updatable mods; deleting a mod must clear its ignore rule so reinstalling reminds again
    var batchIgnored = ModUpdateService.IgnoreModUpdatesBatch([(ids[2], latest), (ids[3], latest)], "all");
    Assert(batchIgnored.UpdateCount == 2 && batchIgnored.Ignored.ContainsKey(ids[2]) && batchIgnored.Ignored.ContainsKey(ids[3]),
        "Batch ignore should hide only the targeted currently-installed mods.");
    WriteManifest(ids[0], "2.0.0+local");
    WriteManifest(ids[1], "2.0.1");
    Assert(ModService.DeleteModsSafely([Path.Combine(PathsConfig.ModsDir, ids[2])]) == 1, "Remove one installed mod.");
    Assert(!ModUpdateService.GetCachedUpdates().Ignored.ContainsKey(ids[2]),
        "Deleting a mod must clear its ignore rule so reinstalling it will remind updates again.");
    ModUpdateService.UnignoreModUpdate(ids[3]);
    var filtered = ModUpdateService.GetCachedUpdates();
    Assert(filtered is { UpdateCount: 1, CheckedAtMs: 1000, CheckedCount: 4 } &&
        filtered.Updates.ContainsKey(ids[3].ToLowerInvariant()),
        "Prune matching, newer and uninstalled mods, but keep a prerelease with an available stable update.");
    Assert(JObject.Parse(File.ReadAllText(cacheFile)).Value<int>("updateCount") == 1, "Persist the corrected update count.");

    string originalCache = File.ReadAllText(cacheFile);
    foreach (var (cap, untested) in new[] { (" 2.0.0-rc.2 ", true), ("2.0.0", false) })
    {
        string catalog = $$"""
            {"schemaVersion":1,"version":"{{cap.Trim()}}","rules":[
              {"modId":"Example.Prerelease","status":"verified","severity":"info","testedMaxVersion":"{{cap}}"}
            ]}
            """;
        string hash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(catalog)));
        Assert(ModCompatService.TryUpdateCacheFromRemote(catalog, hash), "Load an updated schema v1 catalog.");
        var projected = ModUpdateService.GetCachedUpdates().Updates[ignoredId];
        Assert(projected.TestedMaxVersion == cap.Trim() && projected.UntestedUpdate == untested &&
            File.ReadAllText(cacheFile) == originalCache, "Re-evaluate cached updates with the latest catalog without rewriting the cache.");
    }

    static void WriteManifest(string id, string version, bool withUpdateKeys = true)
    {
        string dir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, id)).FullName;
        File.WriteAllText(Path.Combine(dir, "manifest.json"), JsonConvert.SerializeObject(new
        {
            UniqueID = id, Name = id, Version = version,
            UpdateKeys = withUpdateKeys ? new[] { "Nexus:44436" } : null,
            ContentPackFor = withUpdateKeys ? null : new { UniqueID = "Example.Core" }
        }));
    }
}

static void TestModAliases()
{
    const string id = "Example.AliasTarget";
    string dir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "AliasTarget")).FullName;
    File.WriteAllText(Path.Combine(dir, "manifest.json"), """{"UniqueID":"Example.AliasTarget","Name":"Original English Name","Version":"1.0.0"}""");

    Assert(ModService.SetModAlias(id.ToLowerInvariant(), "  自动化助手  ") == "自动化助手", "Trim and persist mod alias.");
    Assert(File.Exists(PathsConfig.ModAliasesPath), "Store aliases in InternalConfigDir.");
    var scanned = ModService.ScanMods().Mods.Single(m => m.UniqueId == id);
    Assert(scanned.Alias == "自动化助手" && scanned.Name == "Original English Name",
        "Attach alias case-insensitively without mutating manifest name.");

    Assert(ModService.SetModAlias(id, "   ") == string.Empty, "Clear alias when saved blank.");
    scanned = ModService.ScanMods().Mods.Single(m => m.UniqueId == id);
    Assert(string.IsNullOrEmpty(scanned.Alias), "Restore empty alias after clearing.");
}

static void TestArchiveExtractorRarDetection(DirectoryInfo root)
{
    string rar4Path = Path.Combine(root.FullName, "sample-rar4.rar");
    File.WriteAllBytes(rar4Path, [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00, 0x00]);
    Assert(ArchiveExtractor.IsRarFile(rar4Path), "Detect RAR4 magic signature.");

    string rar5Path = Path.Combine(root.FullName, "sample-rar5.rar");
    File.WriteAllBytes(rar5Path, [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00]);
    Assert(ArchiveExtractor.IsRarFile(rar5Path), "Detect RAR5 magic signature.");

    string zipDir = root.CreateSubdirectory("extract-src").FullName;
    Directory.CreateDirectory(Path.Combine(zipDir, "MyMod"));
    File.WriteAllText(Path.Combine(zipDir, "MyMod", "manifest.json"), """{"UniqueID":"Example.ZipExtract","Name":"ZipExtract","Version":"1.0.0"}""");
    File.WriteAllText(Path.Combine(zipDir, "resdw-backup.json"), """{"type":"mod"}""");
    string zipPath = Path.Combine(root.FullName, "sample-mod.zip");
    ZipFile.CreateFromDirectory(zipDir, zipPath);
    Assert(!ArchiveExtractor.IsRarFile(zipPath), "Do not misclassify ZIP as RAR.");

    string outDir = Path.Combine(root.FullName, "extract-out");
    int count = ArchiveExtractor.ExtractSafe(zipPath, outDir, rel => rel.Equals("resdw-backup.json", StringComparison.OrdinalIgnoreCase));
    Assert(count == 1 && File.Exists(Path.Combine(outDir, "MyMod", "manifest.json")) && !File.Exists(Path.Combine(outDir, "resdw-backup.json")),
        "Extract ZIP entries safely while honoring skipEntry filter.");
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

static void TestModTranslationLifecycle(DirectoryInfo root)
{
    var txDir = root.CreateSubdirectory("translation-fixtures");
    string origZip = Path.Combine(txDir.FullName, "CJBCheatsMenu-orig.zip");
    string cnZip = Path.Combine(txDir.FullName, "CJBCheatsMenu-cn.zip");

    string origZhContent = """{ "time.title": "Time", "warp.title": "Warp", "skills.title": "Skills", "player.title": "Player" }""";
    string newZhContent = """{ "time.title": "时间设置（新版汉化）", "warp.title": "传送地点（新版汉化）", "skills.title": "技能等级（新版汉化）", "player.title": "玩家属性（新版汉化）" }""";

    using (var zip = ZipFile.Open(origZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "CJBCheatsMenu/manifest.json", """{ "Name": "CJB Cheats Menu", "Author": "CJBok", "Version": "1.42.0", "UniqueID": "CJBok.CheatsMenu", "EntryDll": "CJBCheatsMenu.dll" }""");
        WriteEntry(zip, "CJBCheatsMenu/CJBCheatsMenu.dll", "dummy-dll-bytes");
        WriteEntry(zip, "CJBCheatsMenu/i18n/default.json", origZhContent);
        WriteEntry(zip, "CJBCheatsMenu/i18n/zh.json", origZhContent);
    }
    using (var zip = ZipFile.Open(cnZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "CJBCheatsMenu/i18n/zh.json", newZhContent);
    }

    // 1. Install original CJB Cheats Menu
    var install1 = ModService.InstallModArchiveDetailed(origZip);
    Assert(install1.InstalledCount == 1 && install1.TranslationReappliedCount == 0, "Install original CJB Cheats Menu.");

    var scan1 = ModService.ScanInstalledMods(ensureDirectories: true);
    var cjb = scan1.Mods.Single(m => m.UniqueId.Equals("CJBok.CheatsMenu", StringComparison.OrdinalIgnoreCase));
    string liveZhPath = Path.Combine(cjb.FolderPath, "i18n", "zh.json");
    long expectedNewLen = new System.Text.UTF8Encoding(false).GetByteCount(newZhContent);
    long origZhLen = new FileInfo(liveZhPath).Length;
    long expectedOrigLen = new System.Text.UTF8Encoding(false).GetByteCount(origZhContent);
    Assert(origZhLen == expectedOrigLen, $"Original CJB zh.json should be {expectedOrigLen} bytes, got {origZhLen}.");

    // 2. Detect & stage CJB Chinese translation zip (no manifest.json, mismatched wrapper folder name)
    using (var zip = ZipFile.OpenRead(cnZip))
    {
        var entries = zip.Entries.Where(e => !string.IsNullOrEmpty(e.Name)).Select(e => e.FullName).ToList();
        Assert(ModTranslationService.IsTranslationOverlayEntryList(entries), "Detect pure i18n CJB Chinese zip as translation overlay.");
    }

    var staged = ModTranslationService.StageTranslationPackage(cnZip, Path.GetFileName(cnZip));
    var (candidates, highConfidence) = ModTranslationService.MatchInstalledMods(staged, scan1.Mods);
    Assert(highConfidence && candidates.Count >= 1 && candidates[0].UniqueId.Equals("CJBok.CheatsMenu", StringComparison.OrdinalIgnoreCase),
        "Match CJB Chinese zip to CJBok.CheatsMenu with high confidence.");
    Assert(candidates[0].KeyScore >= 0.90, $"Expected CJB i18n key overlap >= 0.90, got {candidates[0].KeyScore}.");

    // 3. Apply translation: verify merged directly into mod folder without deleting DLL and tracked inline
    var applied = ModTranslationService.ApplyStagedTranslation(staged, cjb);
    Assert(applied.Ok && applied.FileCount == 1, "Apply staged CJB translation.");
    Assert(File.Exists(Path.Combine(cjb.FolderPath, "CJBCheatsMenu.dll")), "Preserve original mod DLL after applying translation.");
    Assert(new FileInfo(liveZhPath).Length == expectedNewLen, "Live zh.json should now be replaced by new Chinese translation.");
    Assert(ModTranslationService.HasInlineTranslation(cjb.FolderPath), "Inline translation marker should exist inside mod folder.");
    Assert(!Directory.Exists(Path.Combine(PathsConfig.ActiveDataRoot, "ModTranslations")), "Should not create external ModTranslations directory.");

    // 4. Upgrade/reinstall CJB mod in-place -> inline translation preserved automatically!
    var install2 = ModService.InstallModArchiveDetailed(origZip);
    Assert(install2.InstalledCount == 1 && install2.UpgradedCount == 1 && install2.TranslationReappliedCount == 1,
        "Upgrading mod in-place should preserve inline translation.");
    var cjbUpgraded = ModService.ScanInstalledMods(ensureDirectories: true).Mods.Single(m => m.UniqueId == "CJBok.CheatsMenu");
    Assert(new FileInfo(Path.Combine(cjbUpgraded.FolderPath, "i18n", "zh.json")).Length == expectedNewLen,
        "Upgraded CJB mod should automatically retain new zh.json.");
    Assert(ModTranslationService.HasInlineTranslation(cjbUpgraded.FolderPath),
        "Upgraded CJB mod should retain inline translation marker.");

    // 5. Delete mod -> mod folder and inline translation removed together with zero leftovers
    Assert(ModService.DeleteModsSafely([cjbUpgraded.FolderPath]) == 1, "Delete CJB mod and its inline translation together.");
    Assert(!Directory.Exists(cjbUpgraded.FolderPath), "Deleted mod directory should be removed.");

    // 7. Standalone .json detection & incomplete manifest (missing EntryDll) protection
    string singleJson = Path.Combine(root.FullName, "zh.json");
    File.WriteAllText(singleJson, "{ \"time.title\": \"时间\", \"warp.title\": \"传送\", \"skills.title\": \"技能\" }");
    Assert(ModTranslationService.IsStandaloneTranslationJsonFile(singleJson, "zh.json"), "Detect standalone zh.json as translation file.");

    Assert(ModTranslationService.IsTranslationOverlayEntryList(
        ["MyMod/manifest.json", "MyMod/i18n/zh.json"],
        rel => rel.EndsWith("manifest.json") ? "{ \"UniqueID\": \"Test.DllMod\", \"EntryDll\": \"Test.dll\" }" : null),
        "Detect incomplete manifest+i18n pack missing EntryDll as translation overlay instead of full mod.");

    // 8. Multi-mod translation bundle (e.g. SVE: [CP] Stardew Valley Expanded + Stardew Valley Expanded Code)
    string sveCpDir = Path.Combine(PathsConfig.DisabledModsDir, "[CP] Stardew Valley Expanded");
    string sveCodeDir = Path.Combine(PathsConfig.DisabledModsDir, "Stardew Valley Expanded Code");
    Directory.CreateDirectory(Path.Combine(sveCpDir, "i18n"));
    Directory.CreateDirectory(Path.Combine(sveCodeDir, "i18n"));
    File.WriteAllText(Path.Combine(sveCpDir, "manifest.json"),
        """{ "Name": "Stardew Valley Expanded", "Author": "FlashShifter", "Version": "1.15.11", "UniqueID": "FlashShifter.StardewValleyExpandedCP", "ContentPackFor": { "UniqueID": "Pathoschild.ContentPatcher" } }""");
    File.WriteAllText(Path.Combine(sveCpDir, "i18n", "default.json"),
        """{ "sve.npc.andy": "Andy", "sve.npc.olivia": "Olivia", "sve.npc.victor": "Victor" }""");
    File.WriteAllText(Path.Combine(sveCodeDir, "manifest.json"),
        """{ "Name": "Stardew Valley Expanded Code", "Author": "FlashShifter", "Version": "1.15.11", "UniqueID": "FlashShifter.StardewValleyExpandedALL", "EntryDll": "StardewValleyExpanded.dll" }""");
    File.WriteAllText(Path.Combine(sveCodeDir, "StardewValleyExpanded.dll"), "dummy");
    File.WriteAllText(Path.Combine(sveCodeDir, "i18n", "default.json"),
        """{ "code.menu.title": "SVE Code", "code.menu.desc": "Desc", "code.menu.ok": "OK" }""");

    string sveBundleZip = Path.Combine(root.FullName, "Stardew_Valley_Expanded_chinese-10342-1-15-11.zip");
    using (var zip = ZipFile.Open(sveBundleZip, ZipArchiveMode.Create))
    {
        var e1 = zip.CreateEntry("Stardew Valley Expanded/[CP] Stardew Valley Expanded/i18n/zh.json");
        using (var sw = new StreamWriter(e1.Open()))
            sw.Write("""{ "sve.npc.andy": "安迪", "sve.npc.olivia": "奥利维亚", "sve.npc.victor": "维克多" }""");
        var e2 = zip.CreateEntry("Stardew Valley Expanded/Stardew Valley Expanded Code/i18n/zh.json");
        using (var sw = new StreamWriter(e2.Open()))
            sw.Write("""{ "code.menu.title": "SVE 核心", "code.menu.desc": "说明", "code.menu.ok": "确定" }""");
    }

    var bundleRes = ArchiveImportService.ImportSmart(sveBundleZip, "mod_translation", displayFileName: Path.GetFileName(sveBundleZip));
    Assert(bundleRes.DetectedKind == DetectedArchiveKind.ModTranslation && bundleRes.ItemCount == 2 && bundleRes.AppliedTranslations.Count == 2,
        $"Multi-mod translation bundle should apply to 2 mods, got count={bundleRes.ItemCount}.");
    Assert(File.Exists(Path.Combine(sveCpDir, "i18n", "zh.json"))
        && File.ReadAllText(Path.Combine(sveCpDir, "i18n", "zh.json")).Contains("安迪"),
        "SVE CP mod should receive i18n/zh.json directly inside its i18n/ directory.");
    Assert(File.Exists(Path.Combine(sveCodeDir, "i18n", "zh.json"))
        && File.ReadAllText(Path.Combine(sveCodeDir, "i18n", "zh.json")).Contains("SVE 核心"),
        "SVE Code mod should receive i18n/zh.json directly inside its i18n/ directory.");
    Assert(!Directory.Exists(Path.Combine(sveCpDir, "[CP] Stardew Valley Expanded"))
        && !Directory.Exists(Path.Combine(sveCpDir, "Stardew Valley Expanded Code")),
        "SVE CP mod should NOT contain nested sibling mod folders.");
    Assert(!Directory.Exists(Path.Combine(sveCodeDir, "[CP] Stardew Valley Expanded"))
        && !Directory.Exists(Path.Combine(sveCodeDir, "Stardew Valley Expanded Code")),
        "SVE Code mod should NOT contain nested sibling mod folders.");
    Directory.Delete(sveCpDir, recursive: true);
    Directory.Delete(sveCodeDir, recursive: true);

    // 9. Fallback preservation of untracked i18n/zh*.json across Mod upgrade without .resdw-i18n.json
    string fallbackV1Zip = Path.Combine(root.FullName, "FallbackMod-1.0.0-cn.zip");
    string fallbackV2EnZip = Path.Combine(root.FullName, "FallbackMod-2.0.0-en.zip");
    string fallbackV3OfficialCnZip = Path.Combine(root.FullName, "FallbackMod-3.0.0-official-cn.zip");
    using (var zip = ZipFile.Open(fallbackV1Zip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "FallbackMod/manifest.json", """{ "Name": "FallbackMod", "Author": "Test", "Version": "1.0.0", "UniqueID": "Test.FallbackI18n", "EntryDll": "FallbackMod.dll" }""");
        WriteEntry(zip, "FallbackMod/FallbackMod.dll", "v1");
        WriteEntry(zip, "FallbackMod/i18n/default.json", """{ "hello": "Hello" }""");
        WriteEntry(zip, "FallbackMod/i18n/zh.json", """{ "hello": "旧版汉化" }""");
    }
    using (var zip = ZipFile.Open(fallbackV2EnZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "FallbackMod/manifest.json", """{ "Name": "FallbackMod", "Author": "Test", "Version": "2.0.0", "UniqueID": "Test.FallbackI18n", "EntryDll": "FallbackMod.dll" }""");
        WriteEntry(zip, "FallbackMod/FallbackMod.dll", "v2");
        WriteEntry(zip, "FallbackMod/i18n/default.json", """{ "hello": "Hello", "world": "World" }""");
    }
    using (var zip = ZipFile.Open(fallbackV3OfficialCnZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "FallbackMod/manifest.json", """{ "Name": "FallbackMod", "Author": "Test", "Version": "3.0.0", "UniqueID": "Test.FallbackI18n", "EntryDll": "FallbackMod.dll" }""");
        WriteEntry(zip, "FallbackMod/FallbackMod.dll", "v3");
        WriteEntry(zip, "FallbackMod/i18n/default.json", """{ "hello": "Hello", "world": "World" }""");
        WriteEntry(zip, "FallbackMod/i18n/zh.json", """{ "hello": "官方新版中文", "world": "世界" }""");
    }

    var fbInstall1 = ModService.InstallModArchiveDetailed(fallbackV1Zip);
    Assert(fbInstall1.InstalledCount == 1 && fbInstall1.TranslationReappliedCount == 0, "Install untracked Chinese mod v1.");
    var fbInstall2 = ModService.InstallModArchiveDetailed(fallbackV2EnZip);
    Assert(fbInstall2.UpgradedCount == 1 && fbInstall2.TranslationReappliedCount == 1,
        "Upgrading to English-only v2 should preserve untracked i18n/zh.json.");
    var fbModV2 = ModService.ScanInstalledMods(ensureDirectories: true).Mods.Single(m => m.UniqueId == "Test.FallbackI18n");
    Assert(File.ReadAllText(Path.Combine(fbModV2.FolderPath, "i18n", "zh.json")).Contains("旧版汉化"),
        "Fallback-preserved i18n/zh.json should keep user's Chinese translation.");
    Assert(!ModTranslationService.HasInlineTranslation(fbModV2.FolderPath),
        "Fallback preservation should not lock .resdw-i18n.json so future official zh.json can take precedence.");

    var fbInstall3 = ModService.InstallModArchiveDetailed(fallbackV3OfficialCnZip);
    Assert(fbInstall3.UpgradedCount == 1 && fbInstall3.TranslationReappliedCount == 0,
        "Upgrading to v3 shipping official i18n/zh.json should not overwrite with old fallback.");
    var fbModV3 = ModService.ScanInstalledMods(ensureDirectories: true).Mods.Single(m => m.UniqueId == "Test.FallbackI18n");
    Assert(File.ReadAllText(Path.Combine(fbModV3.FolderPath, "i18n", "zh.json")).Contains("官方新版中文"),
        "Official v3 i18n/zh.json should take precedence over untracked fallback.");
    ModService.DeleteModsSafely([fbModV3.FolderPath]);
}

static void TestLegacyXnbModRejection(DirectoryInfo root)
{
    var xnbDir = root.CreateSubdirectory("xnb-tests");

    // 1. Standalone .xnb file by extension
    string singleXnb = Path.Combine(xnbDir.FullName, "Abigail.xnb");
    File.WriteAllBytes(singleXnb, [(byte)'X', (byte)'N', (byte)'B', (byte)'w', 5, 0, 0, 0]);
    Assert(ArchiveImportService.DetectArchiveKind(singleXnb, "Abigail.xnb") == DetectedArchiveKind.LegacyXnbMod,
        "Detect standalone .xnb file as LegacyXnbMod.");

    bool threwSingle = false;
    try
    {
        ArchiveImportService.ImportSmart(singleXnb, "mod", displayFileName: "Abigail.xnb");
    }
    catch (LegacyXnbModException ex)
    {
        threwSingle = ex.SourceName == "Abigail.xnb" && ex.Message.Contains("Content Patcher");
    }
    Assert(threwSingle, "ImportSmart should reject standalone .xnb with LegacyXnbModException.");

    // 2. Standalone .xnb file without extension (detected by XNB magic bytes)
    string renamedXnb = Path.Combine(xnbDir.FullName, "import-noext.archive");
    File.WriteAllBytes(renamedXnb, [(byte)'X', (byte)'N', (byte)'B', (byte)'w', 5, 0, 0, 0]);
    Assert(ArchiveImportService.DetectArchiveKind(renamedXnb, "mystery-file") == DetectedArchiveKind.LegacyXnbMod,
        "Detect extensionless XNB binary via magic bytes.");

    // 3. Archive containing only .xnb files (and readme) without manifest.json
    string xnbZip = Path.Combine(xnbDir.FullName, "OldPortraitXnb.zip");
    using (var zip = ZipFile.Open(xnbZip, ZipArchiveMode.Create))
    {
        using (var w = new StreamWriter(zip.CreateEntry("Content/Portraits/Abigail.xnb").Open()))
            w.Write("XNBw_dummy");
        using (var w = new StreamWriter(zip.CreateEntry("README.txt").Open()))
            w.Write("Replace Content/Portraits/Abigail.xnb");
    }
    Assert(ArchiveImportService.DetectArchiveKind(xnbZip, "OldPortraitXnb.zip") == DetectedArchiveKind.LegacyXnbMod,
        "Detect .xnb-only zip without manifest.json as LegacyXnbMod.");

    bool threwZip = false;
    try
    {
        ArchiveImportService.ImportSmart(xnbZip, "auto", displayFileName: "OldPortraitXnb.zip");
    }
    catch (LegacyXnbModException ex)
    {
        threwZip = ex.SourceName == "OldPortraitXnb.zip";
    }
    Assert(threwZip, "ImportSmart should reject .xnb-only zip with LegacyXnbModException.");

    // 4. Legitimate Content Patcher mod shipping .xnb assets alongside manifest.json must NOT be rejected
    string validCpZip = Path.Combine(xnbDir.FullName, "ValidCpMod.zip");
    using (var zip = ZipFile.Open(validCpZip, ZipArchiveMode.Create))
    {
        using (var w = new StreamWriter(zip.CreateEntry("ValidCpMod/manifest.json").Open()))
            w.Write("""{ "Name": "Valid CP", "Author": "Test", "Version": "1.0.0", "UniqueID": "Test.ValidCp", "ContentPackFor": { "UniqueID": "Pathoschild.ContentPatcher" } }""");
        using (var w = new StreamWriter(zip.CreateEntry("ValidCpMod/assets/Abigail.xnb").Open()))
            w.Write("XNBw_dummy");
    }
    Assert(ArchiveImportService.DetectArchiveKind(validCpZip, "ValidCpMod.zip") == DetectedArchiveKind.Mod,
        "Valid CP mod with manifest.json and .xnb assets must still be detected as Mod.");
}

static void TestHiddenSaveMorningRestore()
{
    const string folder = "HiddenFarm_999";
    string hiddenDir = Directory.CreateDirectory(Path.Combine(PathsConfig.HiddenSavesDir, folder)).FullName;
    File.WriteAllText(Path.Combine(hiddenDir, "SaveGameInfo"), "<Farmer><farmName>Hidden</farmName></Farmer>");
    File.WriteAllText(Path.Combine(hiddenDir, folder), "<SaveGame>current</SaveGame>");
    File.WriteAllText(Path.Combine(hiddenDir, "mod-extra.json"), """{"keep":true}""");

    string rollingDir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup", "rolling", folder)).FullName;
    File.WriteAllText(Path.Combine(rollingDir, "SaveGameInfo"), "<Farmer><farmName>Morning</farmName></Farmer>");
    File.WriteAllText(Path.Combine(rollingDir, folder), "<SaveGame>morning</SaveGame>");

    PluginConfigService.RestoreMorningRollingBackup(folder);
    Assert(!Directory.Exists(Path.Combine(PathsConfig.SavesDir, folder)),
        "Restoring a hidden farm morning backup must not duplicate it into SavesDir.");
    Assert(File.ReadAllText(Path.Combine(hiddenDir, folder)) == "<SaveGame>morning</SaveGame>",
        "Hidden farm main save should be restored in place.");
    Assert(File.Exists(Path.Combine(hiddenDir, "mod-extra.json")),
        "Mod attachment files in hidden farm directory must be preserved.");

    // If both visible and hidden copies exist, refuse and keep both untouched.
    string visibleDir = Directory.CreateDirectory(Path.Combine(PathsConfig.SavesDir, folder)).FullName;
    File.WriteAllText(Path.Combine(visibleDir, "SaveGameInfo"), "<Farmer><farmName>Conflict</farmName></Farmer>");
    bool threwConflict = false;
    try
    {
        PluginConfigService.RestoreMorningRollingBackup(folder);
    }
    catch (InvalidOperationException ex)
    {
        threwConflict = ex.Message.Contains("同时存在", StringComparison.Ordinal);
    }
    Assert(threwConflict, "Morning restore must abort with conflict error if both visible and hidden copies exist.");
    Directory.Delete(visibleDir, recursive: true);
    Directory.Delete(hiddenDir, recursive: true);
}

static void TestSaveImportValidation(DirectoryInfo root)
{
    string mixedZip = Path.Combine(root.FullName, "mixed-saves.zip");
    using (var zip = ZipFile.Open(mixedZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "GoodFarm_111/SaveGameInfo", "<Farmer><farmName>Good</farmName></Farmer>");
        WriteEntry(zip, "GoodFarm_111/GoodFarm_111", "<SaveGame>ok</SaveGame>");
        WriteEntry(zip, "BrokenFarm_222/SaveGameInfo", "<Farmer><farmName>Broken</farmName></Farmer>");
    }

    var (imported, skipped, invalid) = SaveService.ImportSaveZipDetailed(mixedZip, overwriteExisting: false);
    Assert(imported == 1 && skipped == 0 && invalid.SequenceEqual(["BrokenFarm_222"]),
        "Import only complete farms and report farms missing their main save file.");
    Assert(Directory.Exists(Path.Combine(PathsConfig.SavesDir, "GoodFarm_111")), "Complete farm should be imported.");
    Assert(!Directory.Exists(Path.Combine(PathsConfig.SavesDir, "BrokenFarm_222")), "Incomplete farm must not be written.");

    string backupZip = SaveService.BackupSave("GoodFarm_111");
    Assert(File.Exists(Path.Combine(PathsConfig.BackupsDir, backupZip)), "Atomic save backup should publish final zip.");
    Assert(!Directory.EnumerateFiles(PathsConfig.BackupsDir, "*.tmp").Any(), "No temporary backup files should remain.");
}

static void TestPluginScanSkipsDataDirs()
{
    string quicksaveDir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup", "QuickSaves", "Slot1")).FullName;
    File.WriteAllText(Path.Combine(quicksaveDir, "FakePluginInQuickSaves.dll"), "not-a-plugin");
    var plugins = ModFixService.ListPlugins(ensureDirectories: false);
    Assert(!plugins.Any(p => p.Id.Equals("FakePluginInQuickSaves", StringComparison.OrdinalIgnoreCase)),
        "ModFixService must skip QuickSaves data directories during plugin discovery.");
}

static void TestFlatRootModArchiveInstall(DirectoryInfo root)
{
    string flatZip = Path.Combine(root.FullName, "096-[CC] Sunberry Village(3).zip");
    using (var zip = ZipFile.Open(flatZip, ZipArchiveMode.Create))
    {
        WriteEntry(zip, "manifest.json", """
            {
              "Name": "Sunberry Village - Custom Companions",
              "Author": "skellady",
              "Version": "1.1.2",
              "UniqueID": "skellady.SBVCC",
              "ContentPackFor": { "UniqueID": "PeacefulEnd.CustomCompanions" },
            }
            """);
        WriteEntry(zip, "Companions/BlackCat/companion.json", """{"Name":"BlackCat"}""");
    }

    Assert(ArchiveImportService.DetectArchiveKind(flatZip) == DetectedArchiveKind.Mod,
        "Flat root manifest.json zip must be detected as Mod.");
    var summary = ModService.InstallModArchiveDetailed(flatZip);
    Assert(summary.InstalledCount == 1, "Flat root manifest.json zip must install 1 mod.");
    var installed = ModService.ScanMods().Mods.FirstOrDefault(m => m.UniqueId == "skellady.SBVCC");
    Assert(installed is { Broken: false, Enabled: true }, "Installed flat-zip mod must be valid and enabled.");
    Assert(File.Exists(Path.Combine(installed!.FolderPath, "Companions", "BlackCat", "companion.json")),
        "Nested assets of flat-zip mod must be preserved.");
}

static void TestHeavyModPerfConfigConflict()
{
    // Restore baseline catalog (TestModCompatibility replaced cache with a test catalog).
    AtomicFile.TryDeleteFile(PathsConfig.ModCompatPath);
    string pluginDir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModFixesDir, "HeavyModPerfFix")).FullName;
    string dllPath = Path.Combine(pluginDir, "HeavyModPerfFix.dll");
    string disabledPath = dllPath + ".disabled";
    AtomicFile.TryDeleteFile(disabledPath);
    File.WriteAllText(dllPath, "dummy");

    string modDir = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "ZeroXPatch.TextureCachePurge")).FullName;
    File.WriteAllText(Path.Combine(modDir, "manifest.json"),
        """{"UniqueID":"ZeroXPatch.TextureCachePurge","Name":"TextureCachePurge","Version":"1.5.0"}""");

    // Sleep cleanup disabled -> no conflict caution.
    File.WriteAllText(Path.Combine(pluginDir, "config.json"), """{"Enabled":true,"EnableSleepMemoryCleanup":false}""");
    var scanOff = ModService.ScanMods();
    var modOff = scanOff.Mods.First(m => m.UniqueId == "ZeroXPatch.TextureCachePurge");
    Assert(modOff.Compat == null, "Do not warn TextureCachePurge when HeavyModPerfFix sleep cleanup is disabled.");

    // Sleep cleanup enabled -> conflict caution appears.
    File.WriteAllText(Path.Combine(pluginDir, "config.json"), """{"Enabled":true,"EnableSleepMemoryCleanup":true}""");
    var scanOn = ModService.ScanMods();
    var modOn = scanOn.Mods.First(m => m.UniqueId == "ZeroXPatch.TextureCachePurge");
    Assert(modOn.Compat != null && modOn.Compat.Status == "caution",
        "Warn TextureCachePurge when HeavyModPerfFix sleep cleanup is enabled.");

    Directory.Delete(modDir, recursive: true);
    Directory.Delete(pluginDir, recursive: true);
}

static void Assert(bool condition, string message)
{
    if (!condition)
        throw new InvalidOperationException(message);
}
