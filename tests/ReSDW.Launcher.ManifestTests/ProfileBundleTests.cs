using System.IO.Compression;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

internal static class ProfileBundleTests
{
    private static void Check(bool ok, string message)
    {
        if (!ok) throw new Exception(message);
    }

    public static void Run()
    {
        const string id = "Test.Extras";
        string mod = Directory.CreateDirectory(Path.Combine(PathsConfig.ModsDir, "BundleTest")).FullName;
        File.WriteAllText(Path.Combine(mod, "manifest.json"), """{"Name":"BundleTest","UniqueID":"Test.Extras","Version":"1.1.0"}""");
        File.WriteAllText(Path.Combine(mod, "content.json"), """{"Format":"2.0.0","DynamicTokens":[{"Name":"SecretToken","Value":"ok"}],"Changes":[]}""");
        File.WriteAllBytes(Path.Combine(mod, "SecretNoteFramework.dll"), [0x4D, 0x5A]);
        Directory.CreateDirectory(Path.Combine(mod, "assets"));
        File.WriteAllText(Path.Combine(mod, "assets", "SecretCookie.json"), """{"Cookie":"Chocolate","Tokens":["a"]}""");
        string config = Path.Combine(mod, "config.json");
        File.WriteAllText(config, """{"Difficulty":2}""");
        foreach (string name in new[] { "ai-diagnosis.json", "remote-coop-session.json", "cookies.txt",
            "mod-compat.json", "registry-cache.json", "account.json", "online-rules.json", "settings.json" })
            File.WriteAllText(Path.Combine(mod, name), """{"ApiKey":"DO-NOT-SHARE"}""");
        string plugin = Directory.CreateDirectory(Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup")).FullName;
        File.WriteAllBytes(Path.Combine(plugin, "SmartSaveBackup.dll"), []);
        string settings = Path.Combine(plugin, "config.json");
        File.WriteAllText(settings, """{"Enabled":true,"LocalPath":"DO-NOT-SHARE","RoomSecret":"DO-NOT-SHARE"}""");

        var profile = ModProfileService.CreateProfileFromCurrent("BundleTest");
        profile = ModProfileService.UpdateProfile(profile.Id, profile.Name, [id]);
        string presetId = profile.ScreenKeyPresetId!;
        ScreenKeyService.SavePreset(new JObject { ["Id"] = presetId, ["Name"] = "My keys",
            ["Buttons"] = new JArray(new JObject { ["Id"] = "test-button" }) });
        const string visible = "Extras_123", hidden = "Other_456";
        string farm = CreateSave(PathsConfig.SavesDir, visible);
        string other = CreateSave(PathsConfig.HiddenSavesDir, hidden);
        string CreateSave(string root, string name)
        {
            string folder = Directory.CreateDirectory(Path.Combine(root, name)).FullName;
            File.WriteAllText(Path.Combine(folder, name), "game");
            File.WriteAllText(Path.Combine(folder, "SaveGameInfo"), "info");
            File.WriteAllText(Path.Combine(folder, "ai-diagnosis.json"), "DO-NOT-SHARE");
            ModProfileService.BindSaveToProfile(name, profile.Id);
            return folder;
        }

        var preview = JObject.FromObject(ModProfileService.PreviewProfileBundle(profile.Id));
        Check(preview["saves"]!.Count() == 2 && preview.Value<int>("presetBytes") > 0 &&
            preview.Value<int>("pluginCount") > 0, "Preview visible and hidden saves, keys and plugins.");
        string old = ModProfileService.ExportProfileBundleForShare(profile.Id).filePath;
        using (var zip = ZipFile.OpenRead(old))
            Check(!zip.Entries.Any(e => e.FullName.StartsWith("Extras/")), "Extras require opt-in.");
        string legacy = old + ".legacy.zip";
        File.Copy(old, legacy);
        string file = ModProfileService.ExportProfileBundleForShare(profile.Id, new()
        {
            SaveFolders = [visible, hidden], IncludePluginConfigs = true, IncludeScreenKeyPreset = true
        }).filePath;
        using (var zip = ZipFile.OpenRead(file))
        {
            Check(zip.Entries.Any(e => e.FullName.EndsWith("/content.json", StringComparison.OrdinalIgnoreCase)),
                "Export must preserve content.json containing DynamicTokens.");
            Check(zip.Entries.Any(e => e.FullName.EndsWith("/SecretNoteFramework.dll", StringComparison.OrdinalIgnoreCase)),
                "Export must preserve mod DLLs containing 'Secret' in filename.");
            Check(zip.Entries.Any(e => e.FullName.EndsWith("/assets/SecretCookie.json", StringComparison.OrdinalIgnoreCase)),
                "Export must preserve assets/ files containing game terms like Secret/Cookie/Tokens.");
            foreach (var entry in zip.Entries)
            {
                using var reader = new StreamReader(entry.Open());
                string text = reader.ReadToEnd();
                Check(!text.Contains("DO-NOT-SHARE"), "Sensitive export: " + entry.FullName);
                if (entry.FullName == "resdw-profile.json")
                    Check(JObject.Parse(text).Value<int>("version") == 1, "Retain v1.");
            }
        }
        using (var zip = ZipFile.Open(file, ZipArchiveMode.Update))
        {
            Add(zip, "Extras/Fake/manifest.json", """{"UniqueID":"Bad.Mod"}""");
            Add(zip, "Extras/Saves/Extras_123/manifest.json", """{"UniqueID":"Fake.Save"}""");
        }
        Directory.Delete(farm, true);
        File.WriteAllText(Path.Combine(other, hidden), "local");
        File.WriteAllText(config, """{"Difficulty":9}""");
        File.WriteAllText(settings, """{"Enabled":false,"LocalPath":"local"}""");
        Check(ArchiveImportService.DetectArchiveKind(file) == DetectedArchiveKind.ModProfile, "Profile dispatch");
        var result = ModProfileService.ImportProfileFromFile(file);
        Check(result.InstalledBundledModCount == 1 && result.ConfigPreservedCount == 1 &&
            JObject.Parse(File.ReadAllText(config)).Value<int>("Difficulty") == 9, "Install only Mods/ and preserve config.");
        Check(result.ImportedSaveCount == 1 && result.SkippedSaveCount == 1 &&
            File.ReadAllText(Path.Combine(other, hidden)) == "local" &&
            ModProfileService.LoadStore().SaveBindings[visible] == result.Profile.Id, "Skip existing hidden save and bind new farm.");
        Check(result.ImportedScreenKeyPreset && result.Profile.ScreenKeyPresetId != presetId &&
            File.ReadAllText(Path.Combine(ScreenKeyService.ScreenKeyPresetsDir, result.Profile.ScreenKeyPresetId + ".json"))
                .Contains("test-button"), "Link imported preset without starter overwrite.");
        var merged = JObject.Parse(File.ReadAllText(settings));
        Check(result.MergedPluginCount > 0 && merged.Value<bool>("Enabled") &&
            merged.Value<string>("LocalPath") == "local", "Merge portable plugin fields only.");
        using (var zip = ZipFile.Open(file, ZipArchiveMode.Update))
        {
            var entry = zip.GetEntry("Extras/Compatibility/settings.json")!;
            JObject configs;
            using (var reader = new StreamReader(entry.Open())) configs = JObject.Parse(reader.ReadToEnd());
            entry.Delete();
            configs["SmartSaveBackup"]!["version"] = "999.0";
            Add(zip, "Extras/Compatibility/settings.json", configs.ToString());
        }
        File.WriteAllText(settings, """{"Enabled":false}""");
        var mismatched = ModProfileService.ImportProfileFromFile(file);
        Check(mismatched.SkippedSaveCount == 2 && !JObject.Parse(File.ReadAllText(settings)).Value<bool>("Enabled"),
            "Skip both active and hidden conflicts and mismatched plugin versions.");
        using (var zip = ZipFile.Open(file, ZipArchiveMode.Update))
        {
            zip.GetEntry("Extras/Compatibility/settings.json")!.Delete();
            Add(zip, "Extras/Compatibility/settings.json",
                """{"SmartSaveBackup":{"version":"1.0.0","values":{"Enabled":true}}}""");
        }
        var plain = ModProfileService.ImportProfileFromFile(legacy);
        Check(!plain.HasExtras && plain.InstalledBundledModCount == 1, "Legacy ZIP import.");

        string extrasOnly = file + ".extras.zip";
        using (var zip = ZipFile.Open(extrasOnly, ZipArchiveMode.Create))
        {
            Add(zip, "Extras/decoy.json", """{"name":"Decoy","enabledModIds":[]}""");
            Add(zip, "Extras/Mods/Decoy/manifest.json", """{"UniqueID":"Unwanted"}""");
            Add(zip, "Extras/resdw-extras.json",
                """{"schemaVersion":1,"pluginConfigs":["NotInstalled","Unknown"]}""");
            Add(zip, "Extras/Compatibility/settings.json",
                """{"NotInstalled":{"version":"1.0","values":{"Enabled":true}}}""");
            Add(zip, "resdw-profile.json", """{"name":"Root wins","enabledModIds":[]}""");
        }
        var isolated = ModProfileService.ImportProfileFromFile(extrasOnly);
        Check(isolated.Profile.Name == "Root wins" && isolated.InstalledBundledModCount == 0 &&
            isolated.MergedPluginCount == 0 && !Directory.Exists(Path.Combine(PathsConfig.ModFixesDir, "NotInstalled")),
            "Prefer the exact root profile and ignore unknown plugins and nested manifests.");
        using (var zip = ZipFile.Open(extrasOnly, ZipArchiveMode.Update))
            Add(zip, "Extras/ScreenKeys/preset.json", new string('x', 2 * 1024 * 1024 + 1));
        try
        {
            ModProfileService.ImportProfileFromFile(extrasOnly);
            throw new Exception("Oversized metadata accepted.");
        }
        catch (InvalidDataException) { }

        // Force a late write failure after the save, preset and Mod have been installed.
        Directory.Delete(farm, true);
        File.WriteAllText(Path.Combine(mod, "rollback.txt"), "original");
        int count = Directory.GetFiles(ScreenKeyService.ScreenKeyPresetsDir).Length;
        File.Delete(settings);
        Directory.CreateDirectory(settings);
        try
        {
            ModProfileService.ImportProfileFromFile(file);
            throw new Exception("Expected a failed config write.");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
        Check(!Directory.Exists(farm) && File.Exists(Path.Combine(mod, "rollback.txt")) &&
            Directory.GetFiles(ScreenKeyService.ScreenKeyPresetsDir).Length == count, "Roll back all staged changes.");

        using (var zip = ZipFile.Open(file, ZipArchiveMode.Update))
            Add(zip, "Extras/Saves/../escape", "blocked");
        try
        {
            ModProfileService.ImportProfileFromFile(file);
            throw new Exception("Traversal accepted.");
        }
        catch (InvalidDataException) { }
        Console.WriteLine("Passed profile bundle preview, privacy, isolation, round trip, conflict, legacy, rollback and traversal tests.");
    }

    private static void Add(ZipArchive zip, string name, string content)
    {
        using var writer = new StreamWriter(zip.CreateEntry(name).Open());
        writer.Write(content);
    }
}
