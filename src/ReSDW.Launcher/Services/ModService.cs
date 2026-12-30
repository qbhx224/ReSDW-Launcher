using System.IO.Compression;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class ModItemDto
{
    [JsonProperty("uniqueId")] public string UniqueId { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("alias")] public string Alias { get; set; } = string.Empty;
    [JsonProperty("author")] public string Author { get; set; } = HostStrings.Get("mod.unknown");
    [JsonProperty("version")] public string Version { get; set; } = "0.0.0";
    [JsonProperty("description")] public string Description { get; set; } = string.Empty;
    [JsonProperty("folderPath")] public string FolderPath { get; set; } = string.Empty;
    [JsonProperty("enabled")] public bool Enabled { get; set; }
    [JsonProperty("hasConfig")] public bool HasConfig { get; set; }
    [JsonProperty("isContentPack")] public bool IsContentPack { get; set; }
    [JsonProperty("contentPackFor")] public string? ContentPackFor { get; set; }
    [JsonProperty("requiredDependencies")] public List<string> RequiredDependencies { get; set; } = new();
    [JsonProperty("missingDependencies")] public List<string> MissingDependencies { get; set; } = new();
    [JsonProperty("disabledDependencies")] public List<string> DisabledDependencies { get; set; } = new();
    [JsonProperty("isDuplicate")] public bool IsDuplicate { get; set; }
    [JsonProperty("broken")] public bool Broken { get; set; }
    [JsonProperty("brokenReason")] public string? BrokenReason { get; set; }
    [JsonProperty("updateKeys")] public List<string> UpdateKeys { get; set; } = new();
    [JsonProperty("url")] public string Url { get; set; } = string.Empty;
    [JsonProperty("installedAtMs")] public long InstalledAtMs { get; set; }
    [JsonProperty("compat")] public ModCompatEvaluationDto? Compat { get; set; }
}

public sealed class ModInstallSummary
{
    public int InstalledCount { get; init; }
    public int UpgradedCount { get; init; }
    public int ConfigPreservedCount { get; init; }
    public int TranslationReappliedCount { get; init; }
    public List<string> PreservedModNames { get; init; } = new();
}

public sealed class ModScanResponseDto
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("mods")] public List<ModItemDto> Mods { get; set; } = new();
    [JsonProperty("duplicateIds")] public List<string> DuplicateIds { get; set; } = new();
    [JsonProperty("compatVersion")] public string CompatVersion { get; set; } = "";
    [JsonProperty("compatIncompatibleCount")] public int CompatIncompatibleCount { get; set; }
    [JsonProperty("compatNeedsAttentionCount")] public int CompatNeedsAttentionCount { get; set; }
    [JsonProperty("error")] public string? Error { get; set; }
}

public sealed class ConfigFieldDto
{
    [JsonProperty("key")] public string Key { get; set; } = string.Empty;
    [JsonProperty("type")] public string Type { get; set; } = "string"; // bool | string_bool | number | string | json
    [JsonProperty("value")] public object? Value { get; set; }
    [JsonProperty("label", NullValueHandling = NullValueHandling.Ignore)] public string? Label { get; set; }
    [JsonProperty("description", NullValueHandling = NullValueHandling.Ignore)] public string? Description { get; set; }
}

public sealed class StructuredConfigDto
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("content")] public string Content { get; set; } = "{}";
    [JsonProperty("fields")] public List<ConfigFieldDto> Fields { get; set; } = new();
    [JsonProperty("normalized")] public string? Normalized { get; set; }
}

public static class ModService
{
    private static readonly object ModAliasesLock = new();
    private const int MaxModAliasLength = 60;

    public static ModScanResponseDto ScanMods() => ScanMods(ensureDirectories: true);

    internal static ModScanResponseDto ScanMods(bool ensureDirectories, Lazy<List<ModFixPluginDto>>? installedPlugins = null) =>
        ModCompatService.EvaluateScan(ScanInstalledMods(ensureDirectories), installedPlugins);

    internal static ModScanResponseDto ScanInstalledMods(bool ensureDirectories)
    {
        if (ensureDirectories)
            PathsConfig.EnsureCoreDirectories();

        // Try Rust parallel scanner first (enrich with disabledDependencies afterwards)
        ModScanResponseDto? parsed = null;
        string? rustJson = NativeCoreInterop.TryScanModsJson(PathsConfig.ModsDir, PathsConfig.DisabledModsDir);
        if (!string.IsNullOrEmpty(rustJson))
        {
            var candidate = JsonConvert.DeserializeObject<ModScanResponseDto>(rustJson);
            if (candidate != null && candidate.Ok)
                parsed = candidate;
        }

        if (parsed == null)
        {
            var list = new List<ModItemDto>();
            ScanRoot(PathsConfig.ModsDir, enabled: true, list);
            ScanRoot(PathsConfig.DisabledModsDir, enabled: false, list);

            var enabledCounts = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
            foreach (var m in list.Where(x => x.Enabled && !x.Broken))
            {
                enabledCounts[m.UniqueId] = enabledCounts.GetValueOrDefault(m.UniqueId) + 1;
            }

            var disabledIds = new HashSet<string>(
                list.Where(x => !x.Enabled && !x.Broken).Select(x => x.UniqueId),
                StringComparer.OrdinalIgnoreCase);

            var dups = enabledCounts.Where(kv => kv.Value > 1).Select(kv => kv.Key).OrderBy(x => x).ToList();
            foreach (var m in list.Where(x => x.Enabled && !x.Broken))
            {
                m.IsDuplicate = enabledCounts.GetValueOrDefault(m.UniqueId) > 1;
                var missing = m.RequiredDependencies
                    .Where(dep => !enabledCounts.ContainsKey(dep))
                    .Distinct(StringComparer.OrdinalIgnoreCase)
                    .ToList();
                m.MissingDependencies = missing;
                m.DisabledDependencies = missing.Where(dep => disabledIds.Contains(dep)).ToList();
            }

            ReadModTimestamps(list);
            ApplyModAliases(list);

            list.Sort((a, b) =>
            {
                int brokenCmp = b.Broken.CompareTo(a.Broken);
                if (brokenCmp != 0) return brokenCmp;
                int cmp = b.Enabled.CompareTo(a.Enabled);
                return cmp != 0 ? cmp : string.Compare(a.Name, b.Name, StringComparison.OrdinalIgnoreCase);
            });

            return new ModScanResponseDto { Ok = true, Mods = list, DuplicateIds = dups };
        }

        // Enrich Rust scan result with DisabledDependencies and install timestamps
        var rustDisabledIds = new HashSet<string>(
            parsed.Mods.Where(x => !x.Enabled && !x.Broken).Select(x => x.UniqueId),
            StringComparer.OrdinalIgnoreCase);
        foreach (var m in parsed.Mods)
        {
            LocalizeNativeMod(m);
            if (m.Enabled)
            {
                m.DisabledDependencies = m.MissingDependencies.Where(dep => rustDisabledIds.Contains(dep)).ToList();
            }
        }
        ReadModTimestamps(parsed.Mods);
        ApplyModAliases(parsed.Mods);
        return parsed;
    }

    internal static void LocalizeNativeMod(ModItemDto mod)
    {
        if (!mod.Broken)
        {
            if (mod.Author == "Unknown") mod.Author = HostStrings.Get("mod.unknown");
            return;
        }

        // The native scanner returns the original Simplified Chinese manifest errors.
        foreach (string key in new[] { "mod.missingId", "mod.invalidRoot" })
        {
            if (mod.BrokenReason == HostStrings.Get(HostLanguage.ZhHans, key))
                mod.BrokenReason = HostStrings.Get(key);
        }
        mod.Author = HostStrings.Get("mod.unknown");
        mod.Version = HostStrings.Get("mod.broken");
        mod.Description = HostStrings.Format("mod.parse", mod.BrokenReason);
    }

    public static Dictionary<string, string> LoadModAliases()
    {
        lock (ModAliasesLock)
        {
            return LoadModAliasesLocked();
        }
    }

    public static string SetModAlias(string uniqueId, string? alias)
    {
        string key = (uniqueId ?? string.Empty).Trim().ToLowerInvariant();
        if (string.IsNullOrEmpty(key))
            throw new ArgumentException(HostStrings.Get("mod.idRequired"), nameof(uniqueId));

        string cleaned = (alias ?? string.Empty).Trim();
        if (cleaned.Length > MaxModAliasLength)
            cleaned = cleaned[..MaxModAliasLength].Trim();

        lock (ModAliasesLock)
        {
            var map = LoadModAliasesLocked();
            if (string.IsNullOrEmpty(cleaned))
                map.Remove(key);
            else
                map[key] = cleaned;

            Directory.CreateDirectory(PathsConfig.InternalConfigDir);
            AtomicFile.WriteAllText(
                PathsConfig.ModAliasesPath,
                JsonConvert.SerializeObject(map, Formatting.Indented));
        }

        return cleaned;
    }

    private static void ApplyModAliases(List<ModItemDto> mods)
    {
        if (mods.Count == 0) return;
        var map = LoadModAliases();
        if (map.Count == 0) return;

        foreach (var mod in mods)
        {
            if (string.IsNullOrWhiteSpace(mod.UniqueId)) continue;
            if (map.TryGetValue(mod.UniqueId.Trim().ToLowerInvariant(), out string? alias) && !string.IsNullOrWhiteSpace(alias))
            {
                mod.Alias = alias;
            }
        }
    }

    private static Dictionary<string, string> LoadModAliasesLocked()
    {
        var result = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            if (!File.Exists(PathsConfig.ModAliasesPath))
                return result;

            string json = File.ReadAllText(PathsConfig.ModAliasesPath);
            var raw = JsonConvert.DeserializeObject<Dictionary<string, string>>(json);
            if (raw == null) return result;

            foreach (var kv in raw)
            {
                string key = (kv.Key ?? string.Empty).Trim().ToLowerInvariant();
                string value = (kv.Value ?? string.Empty).Trim();
                if (!string.IsNullOrEmpty(key) && !string.IsNullOrEmpty(value))
                    result[key] = value.Length > MaxModAliasLength ? value[..MaxModAliasLength].Trim() : value;
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"LoadModAliases failed: {ex.Message}");
        }
        return result;
    }

    private static void ReadModTimestamps(List<ModItemDto> mods)
    {
        static void Read(ModItemDto mod) => mod.InstalledAtMs = GetModTimestampMs(mod.FolderPath);
        if (mods.Count < 16)
        {
            mods.ForEach(Read);
            return;
        }
        var options = new ParallelOptions { MaxDegreeOfParallelism = Math.Clamp(System.Environment.ProcessorCount, 2, 6) };
        Parallel.ForEach(mods, options, Read);
    }

    private static long GetModTimestampMs(string folderPath)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(folderPath)) return 0;
            var dirTime = new DirectoryInfo(folderPath).LastWriteTimeUtc;
            if (dirTime == DateTime.FromFileTimeUtc(0)) return 0;
            var manifestTime = new FileInfo(Path.Combine(folderPath, "manifest.json")).LastWriteTimeUtc;
            return new DateTimeOffset(manifestTime > dirTime ? manifestTime : dirTime).ToUnixTimeMilliseconds();
        }
        catch
        {
            return 0;
        }
    }

    private static void ScanRoot(string root, bool enabled, List<ModItemDto> output)
    {
        if (!Directory.Exists(root)) return;
        var queue = new Queue<string>();
        foreach (string sub in Directory.EnumerateDirectories(root)) queue.Enqueue(sub);

        while (queue.Count > 0)
        {
            string dir = queue.Dequeue();
            string name = Path.GetFileName(dir);
            if (name.StartsWith('.')) continue;

            string manifestPath = Path.Combine(dir, "manifest.json");
            if (File.Exists(manifestPath))
            {
                output.Add(ParseManifest(dir, manifestPath, enabled));
                continue;
            }
            try
            {
                foreach (string child in Directory.EnumerateDirectories(dir)) queue.Enqueue(child);
            }
            catch { }
        }
    }

    private static JToken? GetTokenIgnoreCase(JObject obj, string propertyName) =>
        obj.GetValue(propertyName, StringComparison.OrdinalIgnoreCase);

    private static ModItemDto ParseManifest(string dir, string manifestPath, bool enabled)
    {
        string folderName = Path.GetFileName(dir);
        try
        {
            var settings = new JsonLoadSettings { CommentHandling = CommentHandling.Ignore };
            var obj = JObject.Parse(File.ReadAllText(manifestPath), settings);
            string uniqueId = GetTokenIgnoreCase(obj, "UniqueID")?.ToString() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(uniqueId))
                throw new InvalidDataException(HostStrings.Get("mod.missingId"));

            var reqDeps = new List<string>();
            var contentPack = GetTokenIgnoreCase(obj, "ContentPackFor") as JObject;
            string? contentPackFor = null;
            if (contentPack != null)
            {
                string? cpId = GetTokenIgnoreCase(contentPack, "UniqueID")?.ToString();
                if (!string.IsNullOrWhiteSpace(cpId))
                {
                    contentPackFor = cpId.Trim();
                    reqDeps.Add(cpId);
                }
            }

            if (GetTokenIgnoreCase(obj, "Dependencies") is JArray deps)
            {
                foreach (var d in deps.OfType<JObject>())
                {
                    bool required = GetTokenIgnoreCase(d, "IsRequired")?.Value<bool>() ?? true;
                    string? depId = GetTokenIgnoreCase(d, "UniqueID")?.ToString();
                    if (required && !string.IsNullOrWhiteSpace(depId)) reqDeps.Add(depId);
                }
            }

            string version = "0.0.0";
            var verToken = GetTokenIgnoreCase(obj, "Version");
            if (verToken?.Type == JTokenType.String)
                version = verToken.ToString();
            else if (verToken is JObject versionObject)
            {
                var major = GetTokenIgnoreCase(versionObject, "MajorVersion") ?? 0;
                var minor = GetTokenIgnoreCase(versionObject, "MinorVersion") ?? 0;
                var patch = GetTokenIgnoreCase(versionObject, "PatchVersion") ?? 0;
                version = $"{major}.{minor}.{patch}";
            }

            var updateKeys = new List<string>();
            if (GetTokenIgnoreCase(obj, "UpdateKeys") is JArray ukArr)
            {
                foreach (var k in ukArr)
                {
                    string s = k.ToString().Trim();
                    if (!string.IsNullOrEmpty(s)) updateKeys.Add(s);
                }
            }

            string url = ResolveModUrl(updateKeys);

            return new ModItemDto
            {
                UniqueId = uniqueId,
                Name = GetTokenIgnoreCase(obj, "Name")?.ToString() ?? folderName,
                Author = GetTokenIgnoreCase(obj, "Author")?.ToString() ?? HostStrings.Get("mod.unknown"),
                Version = version,
                Description = GetTokenIgnoreCase(obj, "Description")?.ToString() ?? string.Empty,
                FolderPath = dir,
                Enabled = enabled,
                HasConfig = File.Exists(Path.Combine(dir, "config.json")),
                IsContentPack = contentPack != null,
                ContentPackFor = contentPackFor,
                RequiredDependencies = reqDeps,
                UpdateKeys = updateKeys,
                Url = url
            };
        }
        catch (Exception ex)
        {
            // Keep broken manifest folders visible & deletable instead of silently hiding them
            return new ModItemDto
            {
                UniqueId = $"broken:{folderName}",
                Name = folderName,
                Author = HostStrings.Get("mod.unknown"),
                Version = HostStrings.Get("mod.broken"),
                Description = HostStrings.Format("mod.parse", ex.Message),
                FolderPath = dir,
                Enabled = enabled,
                HasConfig = File.Exists(Path.Combine(dir, "config.json")),
                Broken = true,
                BrokenReason = ex.Message
            };
        }
    }

    internal static string ResolveModUrl(IReadOnlyList<string> updateKeys)
    {
        foreach (string raw in updateKeys)
        {
            int colon = raw.IndexOf(':');
            if (colon <= 0) continue;
            string site = raw[..colon].Trim().ToLowerInvariant();
            string id = raw[(colon + 1)..].Trim().Split('@')[0].Trim();
            if (string.IsNullOrEmpty(id)) continue;

            if (site == "nexus" && id.All(char.IsDigit))
                return $"https://www.nexusmods.com/stardewvalley/mods/{id}";
            if (site == "github" && id.Contains('/'))
                return $"https://github.com/{id}";
            if (site == "moddrop" && id.All(char.IsDigit))
                return $"https://www.moddrop.com/stardew-valley/mods/{id}";
            if (site == "curseforge" && id.All(char.IsDigit))
                return $"https://www.curseforge.com/projects/{id}";
        }
        return string.Empty;
    }

    public static bool ToggleMod(string folderPath, bool enable)
    {
        ModProfileService.EnsureNotLaunching();
        string? movedPath = ToggleModWithPath(folderPath, enable, allowCopyFallback: true);
        if (movedPath is null)
            return false;
        if (!enable && ReadModUniqueId(Path.Combine(movedPath, "manifest.json")) is { } uniqueId)
            ScreenKeyService.RemoveButtonsForMods([uniqueId], allPresets: false);
        return true;
    }

    internal static string? ToggleModWithPath(string folderPath, bool enable, bool allowCopyFallback = false)
    {
        EnsureInsideAllowedRoots(folderPath);
        if (!Directory.Exists(folderPath))
            throw new DirectoryNotFoundException(HostStrings.Get("mod.folder"));

        string targetRoot = enable ? PathsConfig.ModsDir : PathsConfig.DisabledModsDir;
        if (Path.GetFullPath(folderPath).StartsWith(Path.GetFullPath(targetRoot) + Path.DirectorySeparatorChar, StringComparison.Ordinal))
            return null;
        Directory.CreateDirectory(targetRoot);
        string baseName = Path.GetFileName(folderPath);
        string dest = Path.Combine(targetRoot, baseName);
        int suffix = 1;
        while (Directory.Exists(dest))
        {
            dest = Path.Combine(targetRoot, $"{baseName}_{suffix++}");
        }

        MoveDirectorySafe(folderPath, dest, allowCopyFallback);
        PruneEmptyParent(Path.GetDirectoryName(folderPath));
        return dest;
    }

    public static bool EnableModByUniqueId(string uniqueId)
    {
        ModProfileService.EnsureNotLaunching();
        if (string.IsNullOrWhiteSpace(uniqueId)) return false;
        var scan = ScanMods();
        var disabledMatch = scan.Mods.FirstOrDefault(m =>
            !m.Enabled && !m.Broken && string.Equals(m.UniqueId, uniqueId, StringComparison.OrdinalIgnoreCase));
        if (disabledMatch == null) return false;
        ToggleMod(disabledMatch.FolderPath, enable: true);
        return true;
    }

    /// <summary>
    /// Symlink-safe and path-traversal-hardened mod deletion (supports deleting broken mods too).
    /// </summary>
    public static int DeleteModsSafely(IEnumerable<string> folderPaths)
    {
        ModProfileService.EnsureNotLaunching();
        int deleted = 0;
        var deletedModIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            foreach (string rawPath in folderPaths.Distinct(StringComparer.Ordinal))
            {
                string full = Path.GetFullPath(rawPath);
                EnsureInsideAllowedRoots(full);
                if (!Directory.Exists(full)) continue;
                string manifestPath = Path.Combine(full, "manifest.json");
                if (!File.Exists(manifestPath))
                    throw new InvalidOperationException(HostStrings.Format("mod.unsafeDelete", full));

                VerifyNoSymlinks(full);
                string? uniqueId = ReadModUniqueId(manifestPath);
                Directory.Delete(full, recursive: true);
                if (uniqueId is not null)
                    deletedModIds.Add(uniqueId);
                deleted++;
                PruneEmptyParent(Path.GetDirectoryName(full));
            }
        }
        finally
        {
            if (deletedModIds.Count > 0)
            {
                ScreenKeyService.RemoveButtonsForMods(deletedModIds, allPresets: true);
                var remainingIds = ScanInstalledMods(ensureDirectories: false).Mods
                    .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId))
                    .Select(m => m.UniqueId)
                    .ToHashSet(StringComparer.OrdinalIgnoreCase);
                var fullyRemovedIds = deletedModIds
                    .Where(id => !remainingIds.Contains(id))
                    .ToList();
                ModUpdateService.ClearIgnoreRulesForMods(fullyRemovedIds);
            }
        }
        return deleted;
    }

    private static string? ReadModUniqueId(string manifestPath)
    {
        var manifest = PluginConfigService.TryParseJsonFile(manifestPath);
        string? id = manifest is not null && GetTokenIgnoreCase(manifest, "UniqueID") is { Type: JTokenType.String } token
            ? token.ToString().Trim()
            : null;
        return string.IsNullOrEmpty(id) ? null : id;
    }

    /// <summary>
    /// Atomic multi-mod archive installer using same-partition .staging directory for instant atomic moves.
    /// Automatically preserves and merges existing config.json when upgrading an installed Mod with the same UniqueID.
    /// </summary>
    public static int InstallModArchive(string archiveFilePath) =>
        InstallModArchiveDetailed(archiveFilePath).InstalledCount;

    public static ModInstallSummary InstallModArchiveDetailed(
        string archiveFilePath,
        Action<string, int, int, int>? onProgress = null)
    {
        PathsConfig.EnsureCoreDirectories(force: true);
        string stageDir = Path.Combine(PathsConfig.StagingDir, $"mod-stage-{Guid.NewGuid():N}");
        Directory.CreateDirectory(stageDir);

        try
        {
            onProgress?.Invoke(HostStrings.Get("mod.extracting"), 30, 0, 0);
            ArchiveExtractor.ExtractSafe(archiveFilePath, stageDir, skipEntry: null, onProgress: (done, total) =>
            {
                int pct = total > 0 ? 30 + (int)Math.Round(done * 58.0 / total) : 55;
                string msg = total > 0
                    ? HostStrings.Format("mod.progress", done, total)
                    : HostStrings.Format("mod.extracted", done);
                onProgress?.Invoke(msg, Math.Clamp(pct, 30, 88), done, total);
            });

            onProgress?.Invoke(HostStrings.Get("mod.installing"), 90, 0, 0);

            return InstallStagedMods(stageDir);
        }
        finally
        {
            try { if (Directory.Exists(stageDir)) Directory.Delete(stageDir, recursive: true); } catch { }
        }
    }

    internal static ModInstallSummary InstallStagedMods(string stageDir, ProfileImportTransaction? transaction = null)
    {
        var stagedMods = new List<ModItemDto>();
        string rootManifest = Path.Combine(stageDir, "manifest.json");
        if (File.Exists(rootManifest))
            stagedMods.Add(ParseManifest(stageDir, rootManifest, enabled: true));
        else
            ScanRoot(stageDir, enabled: true, stagedMods);
        foreach (var mod in stagedMods.Where(m => m.Broken))
            PathsConfig.AppendLauncherLog($"Skipped broken mod directory '{Path.GetFileName(mod.FolderPath)}': {mod.BrokenReason}");
        var validMods = stagedMods.Where(m => !m.Broken).ToList();
        if (validMods.Count == 0)
        {
            string reason = stagedMods.FirstOrDefault()?.BrokenReason ?? HostStrings.Get("mod.noManifest");
            throw new InvalidOperationException(HostStrings.Format("mod.installFailed", reason));
        }

        // Match existing mods across BOTH Mods/ and DisabledMods/ (preferring enabled if duplicated)
        var existingById = ScanMods().Mods
            .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId))
            .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(
                g => g.Key,
                g => g.OrderByDescending(x => x.Enabled).First().FolderPath,
                StringComparer.OrdinalIgnoreCase);

        int installed = 0;
        int upgraded = 0;
        int configPreserved = 0;
        int translationReapplied = 0;
        var preservedNames = new List<string>();
        DateTime nowUtc = DateTime.UtcNow;

        foreach (var mod in validMods)
        {
            string targetDir;
            string? backupDir = null;
            if (existingById.TryGetValue(mod.UniqueId, out string? existingPath) && Directory.Exists(existingPath))
            {
                targetDir = existingPath;
                backupDir = transaction == null
                    ? existingPath + $".backup-{Guid.NewGuid():N}"
                    : Path.Combine(transaction.Root, $"backup-{Guid.NewGuid():N}");
                Directory.Move(existingPath, backupDir);
            }
            else
            {
                string safeFolder = SanitizeFolderName(Path.GetFileName(mod.FolderPath));
                if (string.IsNullOrWhiteSpace(safeFolder) || safeFolder.StartsWith("mod-stage-"))
                    safeFolder = SanitizeFolderName(mod.Name);
                targetDir = Path.Combine(PathsConfig.ModsDir, safeFolder);
                int i = 1;
                while (Directory.Exists(targetDir))
                    targetDir = Path.Combine(PathsConfig.ModsDir, $"{safeFolder}_{i++}");
            }

            transaction?.Undo.Push(() =>
            {
                if (Directory.Exists(targetDir)) Directory.Delete(targetDir, recursive: true);
                if (backupDir != null) Directory.Move(backupDir, targetDir);
            });
            try
            {
                // Same-partition staging makes MoveDirectorySafe O(1) atomic rename
                MoveDirectorySafe(mod.FolderPath, targetDir);

                if (backupDir != null)
                {
                    upgraded++;
                    string oldCfg = Path.Combine(backupDir, "config.json");
                    if (File.Exists(oldCfg))
                    {
                        string newCfg = Path.Combine(targetDir, "config.json");
                        if (PreserveModConfig(oldCfg, newCfg))
                        {
                            configPreserved++;
                            preservedNames.Add(string.IsNullOrWhiteSpace(mod.Name) ? mod.UniqueId : mod.Name);
                        }
                    }
                    if (ModTranslationService.PreserveTranslationAcrossUpgrade(backupDir, targetDir) > 0)
                        translationReapplied++;
                    if (transaction == null && Directory.Exists(backupDir))
                        Directory.Delete(backupDir, recursive: true);
                }

                // Update directory timestamp so "最近安装" sort always surfaces newly installed/upgraded mods first
                try { Directory.SetLastWriteTimeUtc(targetDir, nowUtc); } catch { }
                installed++;
            }
            catch when (transaction == null)
            {
                if (Directory.Exists(targetDir)) Directory.Delete(targetDir, recursive: true);
                if (backupDir != null && Directory.Exists(backupDir))
                    Directory.Move(backupDir, targetDir);
                throw;
            }
        }

        return new ModInstallSummary
        {
            InstalledCount = installed,
            UpgradedCount = upgraded,
            ConfigPreservedCount = configPreserved,
            TranslationReappliedCount = translationReapplied,
            PreservedModNames = preservedNames
        };
    }

    /// <summary>
    /// Preserves the user's previous config.json during an in-place Mod upgrade.
    /// If the new Mod version also ships a default config.json, merges user values on top of
    /// the new defaults so newly introduced config keys are retained alongside user preferences.
    /// </summary>
    private static bool PreserveModConfig(string oldCfgPath, string newCfgPath)
    {
        try
        {
            if (!File.Exists(newCfgPath))
            {
                File.Copy(oldCfgPath, newCfgPath, overwrite: true);
                return true;
            }

            string oldRaw = File.ReadAllText(oldCfgPath);
            string newRaw = File.ReadAllText(newCfgPath);
            var loadOpts = new JsonLoadSettings { CommentHandling = CommentHandling.Ignore };
            if (JToken.Parse(oldRaw, loadOpts) is JObject oldObj &&
                JToken.Parse(newRaw, loadOpts) is JObject newObj)
            {
                MergeUserConfigOntoDefault(newObj, oldObj);
                AtomicFile.WriteAllText(newCfgPath, newObj.ToString(Formatting.Indented));
                return true;
            }

            File.Copy(oldCfgPath, newCfgPath, overwrite: true);
            return true;
        }
        catch
        {
            try
            {
                File.Copy(oldCfgPath, newCfgPath, overwrite: true);
                return true;
            }
            catch
            {
                return false;
            }
        }
    }

    private static void MergeUserConfigOntoDefault(JObject targetDefault, JObject userOld)
    {
        foreach (var prop in userOld.Properties())
        {
            var existing = targetDefault.Property(prop.Name, StringComparison.OrdinalIgnoreCase);
            if (existing != null && existing.Value is JObject defChild && prop.Value is JObject oldChild)
            {
                MergeUserConfigOntoDefault(defChild, oldChild);
            }
            else if (existing != null)
            {
                existing.Value = prop.Value.DeepClone();
            }
            else
            {
                targetDefault[prop.Name] = prop.Value.DeepClone();
            }
        }
    }

    public static string BackupMod(string folderPath) => BackupMod(folderPath, null);

    public static string BackupMod(
        string folderPath,
        Action<string, int, int, int>? onProgress)
    {
        EnsureInsideAllowedRoots(folderPath);
        if (!Directory.Exists(folderPath))
            throw new DirectoryNotFoundException(HostStrings.Get("mod.noFolder"));

        string folderName = Path.GetFileName(folderPath);
        string manifestPath = Path.Combine(folderPath, "manifest.json");
        var info = File.Exists(manifestPath) ? ParseManifest(folderPath, manifestPath, true) : null;
        string uniqueId = info?.UniqueId ?? folderName;
        string safeName = SanitizeFolderName(info?.Name ?? folderName);

        Directory.CreateDirectory(PathsConfig.BackupsDir);
        string zipName = $"mod_{safeName}_{DateTime.Now:yyyyMMdd_HHmmss}.zip";
        string zipPath = Path.Combine(PathsConfig.BackupsDir, zipName);
        string tempZipPath = Path.Combine(PathsConfig.BackupsDir, $".{zipName}.{Guid.NewGuid():N}.tmp");

        try
        {
            onProgress?.Invoke(HostStrings.Get("pack.scanning"), 3, 0, 0);
            var files = Directory.EnumerateFiles(folderPath, "*", SearchOption.AllDirectories).ToList();
            int totalFiles = files.Count;
            int doneFiles = 0;
            var sw = System.Diagnostics.Stopwatch.StartNew();
            long lastEmitMs = -1000;

            using (var archive = ZipFile.Open(tempZipPath, ZipArchiveMode.Create))
            {
                var meta = new BackupMetadataDto
                {
                    Type = "mod",
                    Name = info?.Name ?? folderName,
                    UniqueId = uniqueId,
                    FolderName = folderName,
                    GameVersion = StardewApkTool.CurrentVersionString,
                    CreatedAt = DateTime.UtcNow.ToString("O")
                };
                var metaEntry = archive.CreateEntry("resdw-backup.json", CompressionLevel.Optimal);
                using (var swMeta = new StreamWriter(metaEntry.Open()))
                    swMeta.Write(JsonConvert.SerializeObject(meta, Formatting.Indented));

                foreach (string file in files)
                {
                    string rel = Path.GetRelativePath(folderPath, file).Replace('\\', '/');
                    archive.CreateEntryFromFile(file, $"{folderName}/{rel}", CompressionLevel.Optimal);
                    doneFiles++;
                    if (onProgress != null && (doneFiles == totalFiles || sw.ElapsedMilliseconds - lastEmitMs >= 90))
                    {
                        lastEmitMs = sw.ElapsedMilliseconds;
                        int pct = totalFiles > 0 ? 5 + (int)Math.Round(doneFiles * 87.0 / totalFiles) : 85;
                        onProgress(HostStrings.Format("pack.packing", doneFiles, totalFiles), Math.Clamp(pct, 5, 92), doneFiles, totalFiles);
                    }
                }
            }

            onProgress?.Invoke(HostStrings.Get("pack.verifying"), 96, doneFiles, totalFiles);
            SaveService.VerifyBackupZip(tempZipPath);
            File.Move(tempZipPath, zipPath, overwrite: true);
            return zipName;
        }
        catch
        {
            AtomicFile.TryDeleteFile(tempZipPath);
            throw;
        }
    }

    public static (string zipName, int backedUpCount) BackupMods(IEnumerable<string> folderPaths)
        => BackupMods(folderPaths, null);

    public static (string zipName, int backedUpCount) BackupMods(
        IEnumerable<string> folderPaths,
        Action<string, int, int, int, int, int, string>? onProgress)
    {
        var distinctPaths = (folderPaths ?? Array.Empty<string>())
            .Where(p => !string.IsNullOrWhiteSpace(p))
            .Distinct(StringComparer.Ordinal)
            .ToList();

        if (distinctPaths.Count == 0)
            throw new ArgumentException(HostStrings.Get("mod.select"));

        if (distinctPaths.Count == 1)
        {
            string singleName = Path.GetFileName(distinctPaths[0]);
            return (BackupMod(distinctPaths[0], onProgress == null
                ? null
                : (msg, pct, done, total) => onProgress(msg, pct, 1, 1, done, total, singleName)), 1);
        }

        var validDirs = new List<(string fullPath, string folderName, string displayName)>();
        var usedFolderNames = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (string rawPath in distinctPaths)
        {
            string full = Path.GetFullPath(rawPath);
            EnsureInsideAllowedRoots(full);
            if (!Directory.Exists(full)) continue;

            string baseFolder = Path.GetFileName(full);
            string manifestPath = Path.Combine(full, "manifest.json");
            var info = File.Exists(manifestPath) ? ParseManifest(full, manifestPath, true) : null;

            string entryFolder = baseFolder;
            int suffix = 2;
            while (!usedFolderNames.Add(entryFolder))
                entryFolder = $"{baseFolder}_{suffix++}";

            validDirs.Add((full, entryFolder, info?.Name ?? baseFolder));
        }

        if (validDirs.Count == 0)
            throw new DirectoryNotFoundException(HostStrings.Get("mod.none"));

        if (validDirs.Count == 1)
        {
            string singleName = validDirs[0].displayName;
            return (BackupMod(validDirs[0].fullPath, onProgress == null
                ? null
                : (msg, pct, done, total) => onProgress(msg, pct, 1, 1, done, total, singleName)), 1);
        }

        Directory.CreateDirectory(PathsConfig.BackupsDir);
        string zipName = $"mods_batch_{validDirs.Count}_{DateTime.Now:yyyyMMdd_HHmmss}.zip";
        string zipPath = Path.Combine(PathsConfig.BackupsDir, zipName);
        string tempZipPath = Path.Combine(PathsConfig.BackupsDir, $".{zipName}.{Guid.NewGuid():N}.tmp");

        try
        {
            onProgress?.Invoke(HostStrings.Get("pack.scanning"), 3, 1, validDirs.Count, 0, 0, string.Empty);
            var perModFiles = new List<(string fullPath, string entryFolder, string displayName, List<string> files)>(validDirs.Count);
            int totalFiles = 0;
            foreach (var (fullPath, entryFolder, displayName) in validDirs)
            {
                var files = Directory.EnumerateFiles(fullPath, "*", SearchOption.AllDirectories).ToList();
                totalFiles += files.Count;
                perModFiles.Add((fullPath, entryFolder, displayName, files));
            }

            int doneFiles = 0;
            var sw = System.Diagnostics.Stopwatch.StartNew();
            long lastEmitMs = -1000;

            using (var archive = ZipFile.Open(tempZipPath, ZipArchiveMode.Create))
            {
                var meta = new BackupMetadataDto
                {
                    Type = "mod",
                    Name = HostStrings.Format("mod.batchBackup", validDirs.Count),
                    UniqueId = string.Empty,
                    FolderName = string.Empty,
                    GameVersion = StardewApkTool.CurrentVersionString,
                    CreatedAt = DateTime.UtcNow.ToString("O")
                };
                var metaEntry = archive.CreateEntry("resdw-backup.json", CompressionLevel.Optimal);
                using (var swMeta = new StreamWriter(metaEntry.Open()))
                    swMeta.Write(JsonConvert.SerializeObject(meta, Formatting.Indented));

                for (int m = 0; m < perModFiles.Count; m++)
                {
                    var (fullPath, entryFolder, displayName, files) = perModFiles[m];
                    int modIdx = m + 1;
                    foreach (string file in files)
                    {
                        string rel = Path.GetRelativePath(fullPath, file).Replace('\\', '/');
                        archive.CreateEntryFromFile(file, $"{entryFolder}/{rel}", CompressionLevel.Optimal);
                        doneFiles++;
                        if (onProgress != null && (doneFiles == totalFiles || sw.ElapsedMilliseconds - lastEmitMs >= 90))
                        {
                            lastEmitMs = sw.ElapsedMilliseconds;
                            int pct = totalFiles > 0 ? 5 + (int)Math.Round(doneFiles * 87.0 / totalFiles) : 85;
                            onProgress(
                                HostStrings.Format("pack.packingMod", displayName, doneFiles, totalFiles),
                                Math.Clamp(pct, 5, 92),
                                modIdx,
                                perModFiles.Count,
                                doneFiles,
                                totalFiles,
                                displayName);
                        }
                    }
                }
            }

            onProgress?.Invoke(HostStrings.Get("pack.verifying"), 96, validDirs.Count, validDirs.Count, doneFiles, totalFiles, string.Empty);
            SaveService.VerifyBackupZip(tempZipPath);
            File.Move(tempZipPath, zipPath, overwrite: true);
            return (zipName, validDirs.Count);
        }
        catch
        {
            AtomicFile.TryDeleteFile(tempZipPath);
            throw;
        }
    }

    public static int RestoreModBackup(string backupFileName) => RestoreModBackup(backupFileName, null);

    public static int RestoreModBackup(
        string backupFileName,
        Action<string, int, int, int>? onProgress)
    {
        string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, backupFileName);
        if (!File.Exists(zipPath))
            throw new FileNotFoundException(HostStrings.Format("mod.backupMissing", backupFileName));

        var meta = SaveService.ReadBackupMetadata(zipPath);
        if (meta != null && !string.Equals(meta.Type, "mod", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException(HostStrings.Format("mod.backupType", meta.Type));

        return InstallModArchiveDetailed(zipPath, onProgress).InstalledCount;
    }

    public static bool ModDirectoryExists(string folderPath)
    {
        EnsureInsideAllowedRoots(folderPath);
        return Directory.Exists(folderPath);
    }

    public static string ReadModConfig(string folderPath)
    {
        EnsureInsideAllowedRoots(folderPath);
        string cfg = Path.Combine(folderPath, "config.json");
        if (!File.Exists(cfg)) throw new FileNotFoundException(HostStrings.Get("mod.noConfig"));
        return File.ReadAllText(cfg);
    }

    public static StructuredConfigDto ReadModConfigStructured(string folderPath)
    {
        string raw = ReadModConfig(folderPath);
        try
        {
            var dto = ParseModConfigText(raw);
            ApplyModI18nLabels(folderPath, dto);
            return dto;
        }
        catch (FormatException)
        {
            return new StructuredConfigDto { Content = raw };
        }
    }

    public static StructuredConfigDto ParseModConfigText(string content)
    {
        var token = ParseConfigJson(content);
        var result = new StructuredConfigDto
        {
            Content = content,
            Normalized = token.ToString(Formatting.Indented)
        };
        if (token is JObject obj)
        {
            foreach (var prop in obj.Properties())
            {
                (string type, object? value) = prop.Value switch
                {
                    JValue { Type: JTokenType.Boolean } boolean => ("bool", boolean.Value),
                    JValue { Type: JTokenType.String } str when IsBooleanString(str.Value?.ToString()) =>
                        ("string_bool", str.Value),
                    JValue { Type: JTokenType.String } str => ("string", str.Value),
                    JValue { Value: long or double } number => ("number", number.Value),
                    _ => ("json", prop.Value.ToString(Formatting.None))
                };
                result.Fields.Add(new ConfigFieldDto { Key = prop.Name, Type = type, Value = value });
            }
        }
        return result;
    }

    private static bool IsBooleanString(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return false;
        string trimmed = raw.Trim();
        return trimmed.Equals("true", StringComparison.OrdinalIgnoreCase)
            || trimmed.Equals("false", StringComparison.OrdinalIgnoreCase);
    }

    private static void ApplyModI18nLabels(string folderPath, StructuredConfigDto dto)
    {
        if (dto.Fields.Count == 0 || string.IsNullOrWhiteSpace(folderPath))
            return;

        try
        {
            string i18nDir = Path.Combine(folderPath, "i18n");
            if (!Directory.Exists(i18nDir))
                return;

            string[] candidates = HostLocale.Current switch
            {
                HostLanguage.ZhHans => ["zh.json", "zh-CN.json", "zh-Hans.json"],
                HostLanguage.ZhHant => ["zh-TW.json", "zh-Hant.json", "zh.json"],
                _ => ["default.json", "en.json"]
            };

            string? i18nFile = candidates
                .Select(name => Path.Combine(i18nDir, name))
                .FirstOrDefault(File.Exists);
            if (i18nFile == null)
                return;

            using var reader = new JsonTextReader(new StringReader(File.ReadAllText(i18nFile))) { DateParseHandling = DateParseHandling.None };
            if (JToken.Load(reader, new JsonLoadSettings { CommentHandling = CommentHandling.Ignore }) is not JObject i18nObj)
                return;

            var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (var p in i18nObj.Properties())
            {
                if (p.Value.Type == JTokenType.String)
                {
                    string val = p.Value.ToString().Trim();
                    if (!string.IsNullOrEmpty(val))
                        map[p.Name] = val;
                }
            }

            foreach (var field in dto.Fields)
            {
                string key = field.Key;
                if (TryGetFirst(map, out string label, $"config.{key}.name", $"config.{key}", $"gmcm.{key}.name", $"{key}.name")
                    && !label.Equals(key, StringComparison.OrdinalIgnoreCase))
                {
                    field.Label = label;
                }
                if (TryGetFirst(map, out string desc, $"config.{key}.description", $"config.{key}.tooltip", $"gmcm.{key}.tooltip", $"gmcm.{key}.description"))
                {
                    field.Description = desc;
                }
            }
        }
        catch { }
    }

    private static bool TryGetFirst(Dictionary<string, string> map, out string value, params string[] keys)
    {
        foreach (string k in keys)
        {
            if (map.TryGetValue(k, out string? found) && !string.IsNullOrWhiteSpace(found))
            {
                value = found;
                return true;
            }
        }
        value = string.Empty;
        return false;
    }

    private static JToken ParseConfigJson(string content)
    {
        if (string.IsNullOrWhiteSpace(content))
            throw new FormatException(HostStrings.Get("mod.emptyConfig"));

        try
        {
            using var reader = new JsonTextReader(new StringReader(content)) { DateParseHandling = DateParseHandling.None };
            var token = JToken.Load(reader, new JsonLoadSettings { CommentHandling = CommentHandling.Ignore });
            while (reader.Read())
            {
                if (reader.TokenType != JsonToken.Comment)
                    throw new JsonReaderException(HostStrings.Get("mod.singleConfig"));
            }
            return token;
        }
        catch (JsonException ex)
        {
            throw new FormatException(HostStrings.Format("mod.invalidConfig", ex.Message), ex);
        }
    }

    public static void WriteModConfig(string folderPath, string jsonContent)
    {
        EnsureInsideAllowedRoots(folderPath);
        ParseConfigJson(jsonContent);
        string cfg = Path.Combine(folderPath, "config.json");
        AtomicFile.WriteAllText(cfg, jsonContent);
    }

    private static void EnsureInsideAllowedRoots(string path)
    {
        string full = Path.GetFullPath(path);
        string modsRoot = Path.GetFullPath(PathsConfig.ModsDir) + Path.DirectorySeparatorChar;
        string disRoot = Path.GetFullPath(PathsConfig.DisabledModsDir) + Path.DirectorySeparatorChar;
        if (!full.StartsWith(modsRoot, StringComparison.Ordinal) &&
            !full.StartsWith(disRoot, StringComparison.Ordinal))
        {
            throw new UnauthorizedAccessException(HostStrings.Format("mod.denied", full));
        }
    }

    private static void VerifyNoSymlinks(string dirPath)
    {
        var info = new DirectoryInfo(dirPath);
        if (info.Attributes.HasFlag(FileAttributes.ReparsePoint))
            throw new UnauthorizedAccessException(HostStrings.Get("mod.symlink"));

        foreach (string entry in Directory.EnumerateFileSystemEntries(dirPath, "*", SearchOption.AllDirectories))
        {
            if (File.GetAttributes(entry).HasFlag(FileAttributes.ReparsePoint))
                throw new UnauthorizedAccessException(HostStrings.Format("mod.symlinkFound", entry));
        }
    }

    private static void PruneEmptyParent(string? parent)
    {
        if (string.IsNullOrEmpty(parent)) return;
        string full = Path.GetFullPath(parent);
        if (full == Path.GetFullPath(PathsConfig.ModsDir) || full == Path.GetFullPath(PathsConfig.DisabledModsDir))
            return;
        try
        {
            if (Directory.Exists(full) && !Directory.EnumerateFileSystemEntries(full).Any())
                Directory.Delete(full);
        }
        catch { }
    }

    internal static void MoveDirectorySafe(string src, string dst, bool allowCopyFallback = true)
    {
        try
        {
            Directory.Move(src, dst);
        }
        catch (IOException) when (allowCopyFallback)
        {
            CopyDirectory(src, dst);
            Directory.Delete(src, recursive: true);
        }
    }

    private static void CopyDirectory(string src, string dst)
    {
        Directory.CreateDirectory(dst);
        foreach (string file in Directory.EnumerateFiles(src))
            File.Copy(file, Path.Combine(dst, Path.GetFileName(file)), overwrite: true);
        foreach (string sub in Directory.EnumerateDirectories(src))
            CopyDirectory(sub, Path.Combine(dst, Path.GetFileName(sub)));
    }

    private static string SanitizeFolderName(string raw)
    {
        var invalid = Path.GetInvalidFileNameChars();
        string clean = new string(raw.Where(c => !invalid.Contains(c)).ToArray()).Trim().Trim('.');
        return string.IsNullOrEmpty(clean) ? "ImportedMod" : clean;
    }
}
