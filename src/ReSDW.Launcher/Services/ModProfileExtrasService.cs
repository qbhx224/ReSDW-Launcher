using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;
using SharpCompress.Archives;
using SharpCompress.Archives.Rar;

namespace ReSDW.Launcher.Services;

public sealed class ModProfileExportOptions
{
    [JsonProperty("saveFolders")] public List<string> SaveFolders { get; set; } = [];
    [JsonProperty("includeScreenKeyPreset")] public bool IncludeScreenKeyPreset { get; set; }
    [JsonProperty("includePluginConfigs")] public bool IncludePluginConfigs { get; set; }
}

internal sealed class ProfileImportTransaction : IDisposable
{
    internal string Root { get; } = Directory.CreateDirectory(
        Path.Combine(PathsConfig.StagingDir, $"profile-{Guid.NewGuid():N}")).FullName;
    internal Stack<Action> Undo { get; } = new();

    private bool _keepBackup;

    internal void Rollback()
    {
        while (Undo.TryPop(out var restore))
        {
            try { restore(); }
            catch (Exception ex)
            {
                _keepBackup = true;
                PathsConfig.AppendLauncherLog($"Profile rollback failed, retained {Root}: {ex.Message}");
            }
        }
    }

    public void Dispose()
    {
        if (!_keepBackup)
        {
            try { Directory.Delete(Root, true); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}

public static partial class ModProfileService
{
    private const int MaxFiles = 100_000;
    private const long MaxBytes = 4L * 1024 * 1024 * 1024;
    private const int MaxJson = 2 * 1024 * 1024;
    private const string ProfilePath = "resdw-profile.json";
    private const string ExtrasPath = "Extras/resdw-extras.json";
    private const string KeysPath = "Extras/ScreenKeys/preset.json";
    private const string PluginsPath = "Extras/Compatibility/settings.json";
    private static InvalidDataException UnsafeBundle() => new(HostStrings.Get("profile.bundleUnsafe"));
    private static InvalidDataException InvalidBundle() => new(HostStrings.Get("profile.invalid"));

    private sealed class ExtrasManifest
    {
        [JsonProperty("schemaVersion")] public int Version { get; set; }
        [JsonProperty("saves")] public List<string> Saves { get; set; } = [];
        [JsonProperty("screenKeyPreset")] public bool ScreenKeyPreset { get; set; }
        [JsonProperty("pluginConfigs")] public List<string> PluginConfigs { get; set; } = [];
    }

    // Only these boolean preferences are portable. Never infer fields from incoming data.
    private static readonly Dictionary<string, string[]> PortableSettings = new(StringComparer.OrdinalIgnoreCase)
    {
        ["HeavyModPerfFix"] = ["Enabled", "EnableAutomateReloadThrottling", "EnableNpcMapProjectionCache", "EnableSleepMemoryCleanup"],
        ["LookupAnythingFix"] = ["EnableAimMode", "EnableLongPress", "EnableTouchDragScroll"],
        ["MenuAutoFit"] = ["Enabled", "RespectDisplayCutout", "AutoFitDialogueBoxes", "ExpandBackdropRects"],
        ["MobileCoopEnhancer"] = ["Enabled", "EnableLanDiscovery", "ShowHostBannerOnStart", "AutoFixClientHud"],
        ["MobileModUiFix"] = ["EnableTextInput", "EnableBackButton", "EnlargeCutsceneSkip"],
        ["MobilePhoneFix"] = ["DockNextToQuestButton", "KeepFixedPhoneSize"],
        ["SmartSaveBackup"] = ["Enabled", "AutoClearQuickSaveOnNextDay", "KeepRollingMorningCopy", "ShowParchmentToast"],
        ["TitleExitButton"] = ["Enabled", "ConfirmBeforeExit"],
        ["ScreenKeyOverlay"] = ["StartCollapsed", "AutoCollapseAfterPress"]
    };

    private static JObject FilterSettings(string id, JObject config)
    {
        var result = new JObject();
        foreach (var key in PortableSettings[id])
            if (config[key]?.Type == JTokenType.Boolean) result[key] = config[key];
        return result;
    }

    private static JObject ExportSettings()
    {
        var settings = new JObject();
        foreach (var plugin in ModFixService.ListPlugins())
        {
            if (!plugin.Enabled || !PortableSettings.ContainsKey(plugin.Id) ||
                ModFixService.FindPluginDirectory(plugin.Id) is not { } dir ||
                PluginConfigService.TryParseJsonFile(Path.Combine(dir, "config.json")) is not { } config)
                continue;
            var values = FilterSettings(plugin.Id, config);
            if (values.Count > 0)
                settings[plugin.Id] = new JObject { ["version"] = plugin.Version, ["values"] = values };
        }
        return settings;
    }

    private static bool SafeName(string name) => !string.IsNullOrWhiteSpace(name) &&
        name is not "." and not ".." && !name.EndsWith('.') && !name.EndsWith(' ') &&
        name.IndexOfAny(['/', '\\', ':', '\0']) < 0;

    private static Dictionary<string, string> LinkedSaves(ModProfilesStoreDto store, string id)
    {
        var saves = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (string root in new[] { PathsConfig.SavesDir, PathsConfig.HiddenSavesDir })
        {
            if (!Directory.Exists(root)) continue;
            foreach (string dir in Directory.EnumerateDirectories(root))
            {
                string name = Path.GetFileName(dir);
                if (SafeName(name) && store.SaveBindings.TryGetValue(name, out var bound) &&
                    id.Equals(bound, StringComparison.OrdinalIgnoreCase) &&
                    File.Exists(Path.Combine(dir, name)) && File.Exists(Path.Combine(dir, "SaveGameInfo")))
                    saves.TryAdd(name, dir);
            }
        }
        return saves;
    }

    private static readonly Regex PrivateField = new(
        @"api[-_ ]?key|access[-_ ]?token|refresh[-_ ]?token|auth[-_ ]?token|room[-_ ]?key|session[-_ ]?(id|key)|authorization",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    private static readonly Regex PrivateAssignment = new(
        @"(?:[\w.-]*(?:api[-_ ]?key|access[-_ ]?token|refresh[-_ ]?token|auth[-_ ]?token|bearer[-_ ]?token|password|passwd|room[-_ ]?secret|network[-_ ]?secret|client[-_ ]?secret|room[-_ ]?key|session[-_ ]?(?:id|key|token)|authorization|credentials))[""']?\s*[:=]",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);

    private static bool IsCoreModFile(string lowerRel)
    {
        string normalized = lowerRel.Replace('\\', '/');
        string fileName = Path.GetFileName(normalized);
        if (fileName is "manifest.json" or "content.json")
            return true;
        if (normalized.StartsWith("assets/", StringComparison.Ordinal) ||
            normalized.StartsWith("i18n/", StringComparison.Ordinal))
            return true;
        string ext = Path.GetExtension(fileName);
        return ext is ".dll" or ".pdb" or ".png" or ".tmx" or ".tbin" or ".xnb"
            or ".wav" or ".ogg" or ".mp3" or ".fnt" or ".fx" or ".mgfxo" or ".ttf" or ".otf";
    }

    private static bool IsLauncherSensitiveFile(string lowerRel)
    {
        string normalized = lowerRel.Replace('\\', '/');
        string fileName = Path.GetFileName(normalized);
        return PrivateField.IsMatch(normalized) ||
            normalized.Contains("ai-diagnosis", StringComparison.Ordinal) ||
            normalized.Contains("remote-coop-session", StringComparison.Ordinal) ||
            normalized.Contains("registry-cache", StringComparison.Ordinal) ||
            normalized.Contains("online-rules", StringComparison.Ordinal) ||
            normalized.Contains("rules-cache", StringComparison.Ordinal) ||
            normalized.Contains("credentials", StringComparison.Ordinal) ||
            fileName is "mod-compat.json" or "launcher-settings.json" or "token.json"
                or "cookies.txt" or "cookies.json" or "account.json" ||
            fileName.EndsWith(".env", StringComparison.Ordinal);
    }

    private static IEnumerable<string> BundleFiles(string root, bool save)
    {
        if ((File.GetAttributes(root) & FileAttributes.ReparsePoint) != 0) throw UnsafeBundle();
        var options = new EnumerationOptions { RecurseSubdirectories = !save, IgnoreInaccessible = false,
            AttributesToSkip = FileAttributes.ReparsePoint };
        foreach (string file in Directory.EnumerateFiles(root, "*", options))
        {
            string rel = Path.GetRelativePath(root, file);
            if (save)
            {
                // Only game-owned save files, never arbitrary sidecars or nested manifests.
                string name = rel.EndsWith("_old", StringComparison.Ordinal) ? rel[..^4] : rel;
                if (name != Path.GetFileName(root) && name != "SaveGameInfo") continue;
            }
            else
            {
                string lower = rel.ToLowerInvariant();
                if (!IsCoreModFile(lower))
                {
                    if (IsLauncherSensitiveFile(lower)) continue;
                    if (lower.EndsWith(".json") || lower.EndsWith(".txt") || lower.EndsWith(".ini") || lower.EndsWith(".toml") ||
                        lower.EndsWith(".yaml") || lower.EndsWith(".yml") || lower.EndsWith(".xml") || lower.EndsWith(".cfg"))
                    {
                        if (File.ReadLines(file).Any(line => PrivateAssignment.IsMatch(line))) continue;
                    }
                }
            }
            yield return file;
        }
    }

    private static void AddBundleFiles(ZipArchive archive, string root, string folder, bool save, Action? onFilePacked = null)
    {
        foreach (string file in BundleFiles(root, save))
        {
            string rel = Path.GetRelativePath(root, file).Replace('\\', '/');
            if (!rel.Split('/').All(SafeName)) throw UnsafeBundle();
            archive.CreateEntryFromFile(file, $"{folder}/{rel}", CompressionLevel.Optimal);
            onFilePacked?.Invoke();
        }
    }

    private static byte[] JsonBytes(object value) => Encoding.UTF8.GetBytes(JsonConvert.SerializeObject(value));

    private static byte[]? PresetBytes(ModProfileDto profile)
    {
        var preset = ScreenKeyService.ReadProfilePreset(profile.ScreenKeyPresetId);
        if (preset?["Buttons"] is not JArray || preset.Descendants().OfType<JProperty>()
            .Any(p => PrivateAssignment.IsMatch(p.Name + ":"))) return null;
        if (JsonBytes(preset).Length > MaxJson) return null;
        return JsonBytes(new { shareCode = ScreenKeyService.EncodePresetShareCode(preset) });
    }

    public static object PreviewProfileBundle(string profileId)
    {
        var store = LoadStore();
        var profile = FindProfile(store, profileId);
        var mods = ResolveInstalledModsForProfile(profile);
        var settings = ExportSettings();
        var saves = LinkedSaves(store, profile.Id).Select(pair => new
        {
            folderName = pair.Key,
            bytes = BundleFiles(pair.Value, true).Sum(file => new FileInfo(file).Length)
        }).ToArray();
        return new
        {
            ok = true, modCount = mods.Count,
            totalBytes = mods.Sum(m => BundleFiles(m.FolderPath, false).Sum(file => new FileInfo(file).Length))
                + JsonBytes(BuildShareManifest(profile)).Length,
            saves, presetBytes = PresetBytes(profile)?.Length ?? 0,
            pluginCount = settings.Count, pluginBytes = settings.Count == 0 ? 0 : JsonBytes(settings).Length
        };
    }

    private static void WriteJsonEntry(ZipArchive archive, string name, byte[] bytes)
    {
        if (bytes.Length > MaxJson) throw UnsafeBundle();
        using var output = archive.CreateEntry(name).Open();
        output.Write(bytes);
    }

    private static void WriteExtras(ZipArchive archive, ModProfilesStoreDto store, ModProfileDto profile, ModProfileExportOptions options)
    {
        var manifest = new ExtrasManifest { Version = 1 };
        if (options.SaveFolders.Count > 0)
        {
            var available = LinkedSaves(store, profile.Id);
            foreach (string selected in options.SaveFolders.Distinct(StringComparer.OrdinalIgnoreCase))
            {
                if (!available.TryGetValue(selected, out string? dir)) throw InvalidBundle();
                string name = Path.GetFileName(dir);
                SaveRestoreTransaction.ValidateSaveFiles(dir, name);
                AddBundleFiles(archive, dir, $"Extras/Saves/{name}", true);
                manifest.Saves.Add(name);
            }
        }
        if (options.IncludeScreenKeyPreset)
        {
            WriteJsonEntry(archive, KeysPath, PresetBytes(profile) ?? throw InvalidBundle());
            manifest.ScreenKeyPreset = true;
        }
        if (options.IncludePluginConfigs)
        {
            var settings = ExportSettings();
            manifest.PluginConfigs = settings.Properties().Select(p => p.Name).ToList();
            if (settings.Count > 0) WriteJsonEntry(archive, PluginsPath, JsonBytes(settings));
        }
        if (manifest.Saves.Count > 0 || manifest.ScreenKeyPreset || manifest.PluginConfigs.Count > 0)
            WriteJsonEntry(archive, ExtrasPath, JsonBytes(manifest));
    }

    private sealed class StagedProfile(ModProfileShareFileDto profile)
    {
        public ModProfileShareFileDto Profile { get; } = profile;
        public string? ModsDir;
        public ExtrasManifest? Extras;
        public JObject? Preset;
        public JObject? Settings;
        public HashSet<string> Conflicts { get; } = new(StringComparer.OrdinalIgnoreCase);
        public int Imported, Skipped, Merged;
    }

    private static StagedProfile StageProfile(string file, string root)
    {
        if (new FileInfo(file).Length <= MaxJson)
        {
            string text = File.ReadAllText(file);
            if (IsProfileShareJsonContent(text))
                return new StagedProfile(JsonConvert.DeserializeObject<ModProfileShareFileDto>(text) ?? throw InvalidBundle());
        }

        // Both archive readers write ordinary files only. Check actual output as well as declared sizes.
        var paths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        long remaining = MaxBytes;
        byte[] buffer = new byte[81920];
        void Stage(string path, long length, bool directory, Func<Stream> open)
        {
            string rel = path.Replace('\\', '/');
            if (directory) rel = rel.TrimEnd('/');
            if (rel.Length > 4096 || rel.Count(c => c == '/') > 128 || paths.Count >= MaxFiles || !paths.Add(rel) || !rel.Split('/').All(SafeName) ||
                length < 0 || length > remaining) throw UnsafeBundle();
            remaining -= length;
            if (directory) return;
            if (rel.StartsWith("Mods/", StringComparison.OrdinalIgnoreCase)) rel = "Mods/" + rel[5..];
            else if (rel.StartsWith("Extras/Saves/", StringComparison.Ordinal))
            {
                string[] parts = rel.Split('/');
                if (parts.Length != 4) return;
                string name = parts[3].EndsWith("_old", StringComparison.Ordinal) ? parts[3][..^4] : parts[3];
                if (name != parts[2] && name != "SaveGameInfo") return;
            }
            else if (rel is ExtrasPath or KeysPath or PluginsPath or ProfilePath)
            {
                if (length > MaxJson) throw UnsafeBundle();
            }
            else if (rel.Contains('/') || !rel.EndsWith(".json", StringComparison.OrdinalIgnoreCase) || length > MaxJson)
                return;

            string dest = PathsConfig.ResolveSafeChild(root, rel);
            Directory.CreateDirectory(Path.GetDirectoryName(dest)!);
            using var input = open();
            using var output = new FileStream(dest, FileMode.CreateNew, FileAccess.Write);
            int read;
            while ((read = input.Read(buffer)) > 0)
            {
                if ((length -= read) < 0) throw UnsafeBundle();
                output.Write(buffer, 0, read);
            }
            if (length != 0) throw InvalidBundle();
        }

        if (ArchiveExtractor.IsRarFile(file))
        {
            using var rar = RarArchive.OpenArchive(file);
            foreach (var entry in rar.Entries)
                Stage(entry.Key ?? "", entry.Size, entry.IsDirectory, () => entry.OpenEntryStream());
        }
        else
        {
            using var zip = ZipFile.OpenRead(file);
            foreach (var entry in zip.Entries)
                Stage(entry.FullName, entry.Length, entry.FullName.EndsWith('/') || entry.FullName.EndsWith('\\'), entry.Open);
        }

        string profilePath = Path.Combine(root, ProfilePath);
        string? json = File.Exists(profilePath) ? File.ReadAllText(profilePath) :
            Directory.EnumerateFiles(root, "*.json").Select(File.ReadAllText).FirstOrDefault(IsProfileShareJsonContent);
        if (json == null || !IsProfileShareJsonContent(json)) throw InvalidBundle();
        var staged = new StagedProfile(JsonConvert.DeserializeObject<ModProfileShareFileDto>(json) ?? throw InvalidBundle());
        string mods = Path.Combine(root, "Mods");
        if (Directory.Exists(mods) && Directory.EnumerateFiles(mods, "*", SearchOption.AllDirectories)
            .Any(p => Path.GetFileName(p).Equals("manifest.json", StringComparison.OrdinalIgnoreCase)))
            staged.ModsDir = mods;

        string extraPath = Path.Combine(root, ExtrasPath);
        if (!File.Exists(extraPath)) return staged;
        var extras = JsonConvert.DeserializeObject<ExtrasManifest>(File.ReadAllText(extraPath)) ?? throw InvalidBundle();
        if (extras.Version != 1) return staged;
        staged.Extras = extras;
        if (extras.Saves == null || extras.PluginConfigs == null ||
            extras.Saves.Distinct(StringComparer.OrdinalIgnoreCase).Count() != extras.Saves.Count) throw InvalidBundle();
        foreach (string name in extras.Saves)
        {
            if (!SafeName(name)) throw UnsafeBundle();
            SaveRestoreTransaction.ValidateSaveFiles(Path.Combine(root, "Extras", "Saves", name), name);
        }
        if (extras.ScreenKeyPreset)
        {
            var preset = JObject.Parse(File.ReadAllText(Path.Combine(root, KeysPath)));
            staged.Preset = ScreenKeyService.DecodeProfilePreset((string?)preset["shareCode"] ?? throw InvalidBundle());
        }
        if (extras.PluginConfigs.Count > 0)
            staged.Settings = JObject.Parse(File.ReadAllText(Path.Combine(root, PluginsPath)));
        return staged;
    }

    private static void PreviewConflicts(StagedProfile bundle, Action<string, int, int, int>? progress)
    {
        if (bundle.Extras is not { Saves.Count: > 0 } extras) return;
        var occupied = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (string root in new[] { PathsConfig.SavesDir, PathsConfig.HiddenSavesDir })
            foreach (string path in Directory.EnumerateFileSystemEntries(root))
                occupied.Add(Path.GetFileName(path));

        bundle.Conflicts.UnionWith(extras.Saves.Where(occupied.Contains));
        if (bundle.Conflicts.Count > 0)
            progress?.Invoke(HostStrings.Format("profile.skipConflicts", bundle.Conflicts.Count), 65, 0, 0);
    }

    private static void ApplyExtras(StagedProfile bundle, ModProfilesStoreDto store, ModProfileDto profile,
        ProfileImportTransaction transaction)
    {
        if (bundle.Extras is not { } extras) return;
        foreach (string name in extras.Saves)
        {
            if (bundle.Conflicts.Contains(name) || Directory.Exists(Path.Combine(PathsConfig.HiddenSavesDir, name)))
            {
                bundle.Skipped++;
                continue;
            }
            string source = Path.Combine(transaction.Root, "Extras", "Saves", name);
            string target = Path.Combine(PathsConfig.SavesDir, name);
            Directory.Move(source, target);
            transaction.Undo.Push(() => Directory.Move(target, source));
            store.SaveBindings[name] = profile.Id;
            store.KnownSaves.Add(name);
            bundle.Imported++;
        }

        if (bundle.Preset is { } preset)
        {
            preset["Id"] = "p-" + Guid.NewGuid().ToString("N");
            profile.ScreenKeyPresetId = (string?)ScreenKeyService.SavePreset(preset)["Id"] ?? throw InvalidBundle();
            transaction.Undo.Push(() => ScreenKeyService.DeletePresetIfExists(profile.ScreenKeyPresetId));
        }

        if (bundle.Settings == null) return;
        var allowed = extras.PluginConfigs.ToHashSet(StringComparer.OrdinalIgnoreCase);
        foreach (var plugin in ModFixService.ListPlugins())
        {
            if (!allowed.Contains(plugin.Id) || !PortableSettings.ContainsKey(plugin.Id) ||
                bundle.Settings[plugin.Id] is not JObject item || (string?)item["version"] != plugin.Version ||
                item["values"] is not JObject values || ModFixService.FindPluginDirectory(plugin.Id) is not { } dir)
                continue;
            JObject patch = FilterSettings(plugin.Id, values);
            if (patch.Count == 0) continue;
            string path = Path.Combine(dir, "config.json");
            byte[]? original = File.Exists(path) ? File.ReadAllBytes(path) : null;
            if (original != null && PluginConfigService.TryParseJsonFile(path) == null) continue;
            PluginConfigService.WritePluginConfig(plugin.Id, patch);
            transaction.Undo.Push(() =>
            {
                if (original == null) File.Delete(path);
                else AtomicFile.WriteAllBytes(path, original);
            });
            bundle.Merged++;
        }
    }
}
