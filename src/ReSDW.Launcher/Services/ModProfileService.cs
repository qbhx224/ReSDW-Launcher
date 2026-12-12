using System.IO.Compression;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

public sealed class ModProfileDto
{
    [JsonProperty("id")] public string Id { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("builtin")] public bool Builtin { get; set; }
    [JsonProperty("enabledModIds")] public List<string> EnabledModIds { get; set; } = new();
    [JsonProperty("modHints")] public List<ModProfileShareModEntry> ModHints { get; set; } = new();
    [JsonProperty("screenKeyPresetId")] public string? ScreenKeyPresetId { get; set; }
    [JsonProperty("updatedAt")] public string UpdatedAt { get; set; } = string.Empty;
}

public sealed class ModProfilesStoreDto
{
    [JsonProperty("activeProfileId")] public string ActiveProfileId { get; set; } = "default";
    [JsonProperty("profiles")] public List<ModProfileDto> Profiles { get; set; } = new();
    [JsonProperty("saveBindings")] public Dictionary<string, string> SaveBindings { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    [JsonProperty("lastLaunchProfileId")] public string? LastLaunchProfileId { get; set; }
    [JsonProperty("knownSaves")] public List<string> KnownSaves { get; set; } = new();
}

public sealed class ModProfileShareModEntry
{
    [JsonProperty("uniqueId")] public string UniqueId { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("version")] public string Version { get; set; } = string.Empty;
}

public sealed class ModProfileShareFileDto
{
    [JsonProperty("format")] public string Format { get; set; } = "resdw-mod-profile";
    [JsonProperty("version")] public int Version { get; set; } = 1;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("exportedAt")] public string ExportedAt { get; set; } = string.Empty;
    [JsonProperty("enabledModIds")] public List<string> EnabledModIds { get; set; } = new();
    [JsonProperty("mods")] public List<ModProfileShareModEntry> Mods { get; set; } = new();
}

public sealed class ModProfileImportResult
{
    [JsonProperty("profile")] public ModProfileDto Profile { get; init; } = new();
    [JsonProperty("installedBundledModCount")] public int InstalledBundledModCount { get; init; }
    [JsonProperty("configPreservedCount")] public int ConfigPreservedCount { get; init; }
    [JsonProperty("matchedCount")] public int MatchedCount { get; init; }
    [JsonProperty("missingCount")] public int MissingCount { get; init; }
    [JsonProperty("missingNames")] public List<string> MissingNames { get; init; } = new();
    [JsonProperty("missingMods")] public List<ModProfileShareModEntry> MissingMods { get; init; } = new();
}

/// <summary>
/// Lightweight single-store Mod Profile manager with:
/// - Exact state reconciliation: closing all mods -> "vanilla", enabling all -> "default",
///   matching any saved profile -> that profile, deviating from a saved profile -> "custom" (never mutates saved profiles).
/// - Automatic Save-folder visibility isolation and newly created save attribution to the active launch profile.
/// - Profile editing, JSON/ZIP export sharing, and import.
/// </summary>
public static class ModProfileService
{
    public const string DefaultId = "default";
    public const string VanillaId = "vanilla";
    public const string CustomUnsavedId = "custom";
    public const string ShareFormatId = "resdw-mod-profile";

    private static string StorePath => PathsConfig.ModProfilesPath;
    private static readonly object StoreLock = new();
    private static bool _launchChangesPending;
    private static Action? _rollbackLaunchScreenKeyPreset;

    internal static void EnsureNotLaunching()
    {
        lock (StoreLock)
        {
            if (_launchChangesPending)
                throw new InvalidOperationException("游戏正在启动，请稍后再操作模组");
        }
    }

    public static ModProfilesStoreDto LoadStore() => LoadStore(null);

    internal static ModProfilesStoreDto LoadStore(Lazy<ModScanResponseDto>? modScan)
    {
        lock (StoreLock)
        {
            bool reconcile = !_launchChangesPending;
            return LoadStoreLocked(reconcileMods: reconcile, reconcileSaves: reconcile,
                modScan: modScan, persistChanges: reconcile);
        }
    }

    private static ModProfilesStoreDto ReadStoreLocked()
    {
        ModProfilesStoreDto? store = null;
        try
        {
            if (File.Exists(StorePath))
            {
                store = JsonConvert.DeserializeObject<ModProfilesStoreDto>(File.ReadAllText(StorePath));
            }
        }
        catch { }

        store ??= new ModProfilesStoreDto();
        store.Profiles ??= new List<ModProfileDto>();
        store.SaveBindings ??= new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        store.KnownSaves ??= new List<string>();
        return store;
    }

    private static ModProfilesStoreDto LoadStoreLocked(bool reconcileMods, bool reconcileSaves,
        Lazy<ModScanResponseDto>? modScan = null, bool persistChanges = true, bool logAutoBindings = true)
    {
        if (_launchChangesPending && persistChanges)
            throw new InvalidOperationException("游戏正在启动，请稍后再修改方案");

        var store = ReadStoreLocked();
        bool changed = false;
        var (allModIds, enabledModIds) = ScanInstalledModIdSets(modScan);

        // Builtin 1: Default = ALWAYS all installed mods
        var def = store.Profiles.FirstOrDefault(p => p.Id.Equals(DefaultId, StringComparison.OrdinalIgnoreCase));
        if (def == null)
        {
            def = new ModProfileDto
            {
                Id = DefaultId,
                Name = "默认方案（全部模组）",
                Builtin = true,
                EnabledModIds = allModIds,
                UpdatedAt = DateTime.UtcNow.ToString("O")
            };
            store.Profiles.Insert(0, def);
            changed = true;
        }
        else
        {
            if (def.Name != "默认方案（全部模组）")
            {
                def.Name = "默认方案（全部模组）";
                changed = true;
            }
            def.Builtin = true;
            def.EnabledModIds = allModIds;
        }

        // Builtin 2: Vanilla = ALWAYS 0 mods
        var van = store.Profiles.FirstOrDefault(p => p.Id.Equals(VanillaId, StringComparison.OrdinalIgnoreCase));
        if (van == null)
        {
            van = new ModProfileDto
            {
                Id = VanillaId,
                Name = "原版无模组",
                Builtin = true,
                EnabledModIds = new List<string>(),
                UpdatedAt = DateTime.UtcNow.ToString("O")
            };
            store.Profiles.Insert(1, van);
            changed = true;
        }
        else
        {
            if (van.Name != "原版无模组")
            {
                van.Name = "原版无模组";
                changed = true;
            }
            van.Builtin = true;
            van.EnabledModIds = new List<string>();
        }

        // Ensure default is first, vanilla is second
        if (store.Profiles[0].Id != DefaultId || store.Profiles[1].Id != VanillaId)
        {
            var customs = store.Profiles.Where(p => !p.Builtin).ToList();
            store.Profiles = new List<ModProfileDto> { def, van };
            store.Profiles.AddRange(customs);
            changed = true;
        }

        if (reconcileMods && ReconcileActiveProfileLocked(store, allModIds, enabledModIds))
        {
            changed = true;
        }

        if (reconcileSaves && ReconcileDiscoveredSavesLocked(store, logAutoBindings))
        {
            changed = true;
        }

        if (changed && persistChanges) SaveStoreLocked(store);
        return store;
    }

    private static void SaveStoreLocked(ModProfilesStoreDto store)
    {
        AtomicFile.WriteAllText(StorePath, JsonConvert.SerializeObject(store, Formatting.Indented));
    }

    private static void EnsureScreenKeyPreset(ModProfileDto profile)
    {
        if (string.Equals(profile.Id, VanillaId, StringComparison.OrdinalIgnoreCase))
        {
            if (!string.IsNullOrWhiteSpace(profile.ScreenKeyPresetId))
                ScreenKeyService.DeletePresetIfExists(profile.ScreenKeyPresetId);
            ScreenKeyService.DeletePresetIfExists("profile-vanilla");
            profile.ScreenKeyPresetId = null;
            return;
        }
        profile.ScreenKeyPresetId = ScreenKeyService.EnsureEmptyPresetForModProfile(profile.Id, profile.Name, profile.ScreenKeyPresetId)
            ?? profile.ScreenKeyPresetId;
    }

    private static void SaveProfileWithScreenKeyPresetLocked(ModProfilesStoreDto store, ModProfileDto profile)
    {
        string? previous = profile.ScreenKeyPresetId;
        EnsureScreenKeyPreset(profile);
        try
        {
            SaveStoreLocked(store);
        }
        catch
        {
            if (!string.Equals(previous, profile.ScreenKeyPresetId, StringComparison.OrdinalIgnoreCase))
                ScreenKeyService.DeletePresetIfExists(profile.ScreenKeyPresetId);
            throw;
        }
    }

    private static (List<string> allIds, List<string> enabledIds) ScanInstalledModIdSets(Lazy<ModScanResponseDto>? modScan = null)
    {
        try
        {
            var mods = (modScan?.Value ?? ModService.ScanMods()).Mods
                .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId))
                .ToList();

            var all = mods
                .Select(m => m.UniqueId)
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .OrderBy(id => id, StringComparer.OrdinalIgnoreCase)
                .ToList();

            var enabled = mods
                .Where(m => m.Enabled)
                .Select(m => m.UniqueId)
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .OrderBy(id => id, StringComparer.OrdinalIgnoreCase)
                .ToList();

            return (all, enabled);
        }
        catch when (modScan == null)
        {
            return (new List<string>(), new List<string>());
        }
    }

    private static bool ProfileMatchesEnabledSet(
        ModProfileDto profile,
        HashSet<string> enabledSet,
        HashSet<string> allSet)
    {
        if (profile.Id.Equals(DefaultId, StringComparison.OrdinalIgnoreCase))
            return enabledSet.SetEquals(allSet);

        if (profile.Id.Equals(VanillaId, StringComparison.OrdinalIgnoreCase))
            return enabledSet.Count == 0;

        var targetInstalled = new HashSet<string>(
            profile.EnabledModIds.Where(id => allSet.Contains(id)),
            StringComparer.OrdinalIgnoreCase);

        if (profile.EnabledModIds.Count == 0)
            return enabledSet.Count == 0;

        // If none of the custom profile's mods are installed locally, avoid falsely matching vanilla
        if (targetInstalled.Count == 0)
            return false;

        return enabledSet.SetEquals(targetInstalled);
    }

    /// <summary>
    /// Automatically derives the active profile from the real enabled mod set:
    /// - Keeps current active saved profile if it still matches (clean tie-breaking).
    /// - All mods disabled (when >=1 mod installed) -> "vanilla".
    /// - All mods enabled -> "default".
    /// - Matches a saved custom profile -> switches to that profile.
    /// - Otherwise -> "custom" (temporary unsaved tweaks; never overwrites saved profiles).
    /// </summary>
    private static bool ReconcileActiveProfileLocked(
        ModProfilesStoreDto store,
        List<string> allModIds,
        List<string> enabledModIds)
    {
        var allSet = new HashSet<string>(allModIds, StringComparer.OrdinalIgnoreCase);
        var enabledSet = new HashSet<string>(enabledModIds, StringComparer.OrdinalIgnoreCase);

        // 1. Keep current saved profile if it still matches exact enabled set
        var current = store.Profiles.FirstOrDefault(p => p.Id.Equals(store.ActiveProfileId, StringComparison.OrdinalIgnoreCase));
        if (current != null && ProfileMatchesEnabledSet(current, enabledSet, allSet))
            return false;

        string nextId;
        if (allSet.Count == 0)
        {
            // Zero mods installed: respect vanilla if chosen, otherwise default
            nextId = store.ActiveProfileId.Equals(VanillaId, StringComparison.OrdinalIgnoreCase)
                ? VanillaId
                : DefaultId;
        }
        else if (enabledSet.Count == 0)
        {
            nextId = VanillaId;
        }
        else if (enabledSet.SetEquals(allSet))
        {
            nextId = DefaultId;
        }
        else
        {
            var matchedCustom = store.Profiles.FirstOrDefault(p =>
                !p.Builtin && ProfileMatchesEnabledSet(p, enabledSet, allSet));
            nextId = matchedCustom?.Id ?? CustomUnsavedId;
        }

        if (!string.Equals(store.ActiveProfileId, nextId, StringComparison.OrdinalIgnoreCase))
        {
            store.ActiveProfileId = nextId;
            return true;
        }
        return false;
    }

    /// <summary>
    /// Detects brand-new saves created during the last game session and automatically binds them
    /// to LastLaunchProfileId (e.g., creating a save under CJB profile binds it to CJB profile!).
    /// </summary>
    private static bool ReconcileDiscoveredSavesLocked(ModProfilesStoreDto store, bool logAutoBindings)
    {
        // Never prune save bindings if external storage is momentarily unavailable
        if (!PathsConfig.IsExternalStorageReady)
            return false;

        bool changed = false;
        var activeDirSaves = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var allDirSaves = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        if (Directory.Exists(PathsConfig.SavesDir))
        {
            foreach (string dir in Directory.EnumerateDirectories(PathsConfig.SavesDir))
            {
                if (File.Exists(Path.Combine(dir, "SaveGameInfo")))
                {
                    string name = Path.GetFileName(dir);
                    activeDirSaves.Add(name);
                    allDirSaves.Add(name);
                }
            }
        }
        if (Directory.Exists(PathsConfig.HiddenSavesDir))
        {
            foreach (string dir in Directory.EnumerateDirectories(PathsConfig.HiddenSavesDir))
            {
                if (File.Exists(Path.Combine(dir, "SaveGameInfo")))
                {
                    allDirSaves.Add(Path.GetFileName(dir));
                }
            }
        }

        var knownSet = new HashSet<string>(store.KnownSaves, StringComparer.OrdinalIgnoreCase);
        bool firstSeed = knownSet.Count == 0 && string.IsNullOrWhiteSpace(store.LastLaunchProfileId);

        if (firstSeed)
        {
            if (allDirSaves.Count > 0)
            {
                store.KnownSaves = allDirSaves.OrderBy(s => s, StringComparer.OrdinalIgnoreCase).ToList();
                changed = true;
            }
            return changed;
        }

        // Check if LastLaunchProfileId points to a valid non-default profile
        string? launchProfile = store.LastLaunchProfileId;
        bool hasSpecificLaunchProfile =
            !string.IsNullOrWhiteSpace(launchProfile) &&
            !launchProfile.Equals(DefaultId, StringComparison.OrdinalIgnoreCase) &&
            !launchProfile.Equals(CustomUnsavedId, StringComparison.OrdinalIgnoreCase) &&
            store.Profiles.Any(p => p.Id.Equals(launchProfile, StringComparison.OrdinalIgnoreCase));

        foreach (string folderName in activeDirSaves)
        {
            if (!knownSet.Contains(folderName))
            {
                knownSet.Add(folderName);
                changed = true;
                if (hasSpecificLaunchProfile && !store.SaveBindings.ContainsKey(folderName))
                {
                    store.SaveBindings[folderName] = launchProfile!;
                    if (logAutoBindings)
                        PathsConfig.AppendLauncherLog(
                            $"Auto-bound newly created save '{folderName}' to profile '{launchProfile}'");
                }
            }
        }

        // Also ensure hidden saves are tracked as known
        foreach (string folderName in allDirSaves)
        {
            if (knownSet.Add(folderName))
                changed = true;
        }

        // Prune saves that no longer exist on disk
        int beforeKnown = knownSet.Count;
        knownSet.RemoveWhere(s => !allDirSaves.Contains(s));
        if (knownSet.Count != beforeKnown)
            changed = true;

        var staleBindings = store.SaveBindings.Keys.Where(k => !allDirSaves.Contains(k)).ToList();
        foreach (var k in staleBindings)
        {
            store.SaveBindings.Remove(k);
            changed = true;
        }

        if (changed)
        {
            store.KnownSaves = knownSet.OrderBy(s => s, StringComparer.OrdinalIgnoreCase).ToList();
        }
        return changed;
    }

    public static void MarkSavesAsKnown(IEnumerable<string> folderNames)
    {
        try
        {
            lock (StoreLock)
            {
                var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: false);
                var knownSet = new HashSet<string>(store.KnownSaves, StringComparer.OrdinalIgnoreCase);
                bool changed = false;
                foreach (string name in folderNames)
                {
                    if (!string.IsNullOrWhiteSpace(name) && knownSet.Add(name))
                        changed = true;
                }
                if (changed)
                {
                    store.KnownSaves = knownSet.OrderBy(s => s, StringComparer.OrdinalIgnoreCase).ToList();
                    SaveStoreLocked(store);
                }
            }
        }
        catch { }
    }

    public static void RemoveSaveTracking(string folderName)
    {
        if (string.IsNullOrWhiteSpace(folderName)) return;
        try
        {
            lock (StoreLock)
            {
                var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: false);
                bool changed = store.SaveBindings.Remove(folderName);
                int removed = store.KnownSaves.RemoveAll(s => s.Equals(folderName, StringComparison.OrdinalIgnoreCase));
                if (changed || removed > 0)
                    SaveStoreLocked(store);
            }
        }
        catch { }
    }

    public static ModProfileDto CreateProfileFromCurrent(string name)
    {
        string cleanName = (name ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(cleanName))
            throw new ArgumentException("方案名称不能为空");
        if (cleanName.Length > 24)
            cleanName = cleanName[..24];

        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            if (store.Profiles.Any(p => p.Name.Equals(cleanName, StringComparison.OrdinalIgnoreCase)))
                throw new InvalidOperationException($"已经有叫「{cleanName}」的方案了");

            var (_, enabledIds) = ScanInstalledModIdSets();
            var profile = new ModProfileDto
            {
                Id = "p_" + Guid.NewGuid().ToString("N")[..8],
                Name = cleanName,
                Builtin = false,
                EnabledModIds = enabledIds,
                UpdatedAt = DateTime.UtcNow.ToString("O")
            };
            store.Profiles.Add(profile);
            store.ActiveProfileId = profile.Id;
            SaveProfileWithScreenKeyPresetLocked(store, profile);
            ScreenKeyService.ActivatePresetIfExists(profile.ScreenKeyPresetId);
            return profile;
        }
    }

    public static ModProfileDto SnapshotCurrentIntoProfile(string profileId)
    {
        if (string.Equals(profileId, VanillaId, StringComparison.OrdinalIgnoreCase) ||
            string.Equals(profileId, DefaultId, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("内置方案不能修改，可以新建一个方案");

        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            var target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
            var (_, enabledIds) = ScanInstalledModIdSets();
            target.EnabledModIds = enabledIds;
            target.UpdatedAt = DateTime.UtcNow.ToString("O");
            store.ActiveProfileId = target.Id;
            SaveProfileWithScreenKeyPresetLocked(store, target);
            ScreenKeyService.ActivatePresetIfExists(target.ScreenKeyPresetId);
            return target;
        }
    }

    public static ModProfileDto UpdateProfile(string profileId, string newName, List<string> enabledModIds, bool applyNow = false)
    {
        if (string.Equals(profileId, VanillaId, StringComparison.OrdinalIgnoreCase) ||
            string.Equals(profileId, DefaultId, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("内置方案不能修改");

        string cleanName = (newName ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(cleanName))
            throw new ArgumentException("方案名称不能为空");
        if (cleanName.Length > 24)
            cleanName = cleanName[..24];

        var cleanIds = (enabledModIds ?? new List<string>())
            .Where(id => !string.IsNullOrWhiteSpace(id))
            .Select(id => id.Trim())
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(id => id, StringComparer.OrdinalIgnoreCase)
            .ToList();

        bool wasActive;
        ModProfileDto updated;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            var target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
            if (target.Builtin)
                throw new InvalidOperationException("内置方案不能修改");

            if (store.Profiles.Any(p => !p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase) &&
                                        p.Name.Equals(cleanName, StringComparison.OrdinalIgnoreCase)))
                throw new InvalidOperationException($"已经有叫「{cleanName}」的方案了");

            wasActive = store.ActiveProfileId.Equals(profileId, StringComparison.OrdinalIgnoreCase);
            bool renamed = !target.Name.Equals(cleanName, StringComparison.Ordinal);
            target.Name = cleanName;
            target.EnabledModIds = cleanIds;
            target.UpdatedAt = DateTime.UtcNow.ToString("O");

            if (!applyNow && !wasActive)
            {
                var (allIds, curEnabledIds) = ScanInstalledModIdSets();
                ReconcileActiveProfileLocked(store, allIds, curEnabledIds);
            }

            if (applyNow || wasActive)
                SaveProfileWithScreenKeyPresetLocked(store, target);
            else
                SaveStoreLocked(store);
            if (renamed)
                ScreenKeyService.RenamePresetIfExists(target.ScreenKeyPresetId, cleanName);
            updated = target;
        }

        if (applyNow || wasActive)
        {
            ApplyProfile(profileId);
        }

        return updated;
    }

    public static void DeleteProfile(string profileId)
    {
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            var target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
            if (target.Builtin)
                throw new InvalidOperationException("内置方案无法删除");

            store.Profiles.Remove(target);
            if (store.ActiveProfileId.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                store.ActiveProfileId = CustomUnsavedId;

            if (string.Equals(store.LastLaunchProfileId, profileId, StringComparison.OrdinalIgnoreCase))
                store.LastLaunchProfileId = DefaultId;

            foreach (var key in store.SaveBindings.Where(kv => kv.Value.Equals(profileId, StringComparison.OrdinalIgnoreCase)).Select(kv => kv.Key).ToList())
            {
                store.SaveBindings.Remove(key);
                EnsureSaveVisible(key);
            }

            var (allIds, enabledIds) = ScanInstalledModIdSets();
            ReconcileActiveProfileLocked(store, allIds, enabledIds);
            SaveStoreLocked(store);
            ScreenKeyService.DeletePresetIfExists(target.ScreenKeyPresetId);
        }
    }

    public static void BindSaveToProfile(string folderName, string? profileId)
    {
        if (string.IsNullOrWhiteSpace(folderName))
            throw new ArgumentException("存档目录名不能为空");

        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            if (string.IsNullOrWhiteSpace(profileId) ||
                string.Equals(profileId, DefaultId, StringComparison.OrdinalIgnoreCase))
            {
                store.SaveBindings.Remove(folderName);
                EnsureSaveVisible(folderName);
            }
            else
            {
                if (!store.Profiles.Any(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase)))
                    throw new KeyNotFoundException("找不到这个方案");
                store.SaveBindings[folderName] = profileId;
            }
            SaveStoreLocked(store);
        }
    }

    /// <summary>
    /// Fast same-partition O(1) directory move between Mods/ and DisabledMods/ to match the target profile.
    /// </summary>
    public static (string profileName, int enabledCount, int disabledCount) ApplyProfile(string profileId)
    {
        ModProfileDto target;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException($"找不到模组方案: {profileId}");

            store.ActiveProfileId = target.Id;
            SaveProfileWithScreenKeyPresetLocked(store, target);
            ScreenKeyService.ActivatePresetIfExists(target.ScreenKeyPresetId);
        }

        int enabledCount = 0;
        int disabledCount = 0;

        foreach (var (mod, shouldEnable) in GetProfileModTargets(target, ModService.ScanMods()))
        {
            if (mod.Enabled != shouldEnable)
            {
                try
                {
                    // Profile switches preserve the shortcut presets for every profile.
                    ModService.ToggleModWithPath(mod.FolderPath, shouldEnable, allowCopyFallback: true);
                }
                catch (Exception ex)
                {
                    PathsConfig.AppendLauncherLog($"ApplyProfile toggle warning ({mod.UniqueId}): {ex.Message}");
                }
            }
            if (shouldEnable) enabledCount++;
            else disabledCount++;
        }

        PathsConfig.AppendLauncherLog($"Applied Mod profile '{target.Name}' (enabled={enabledCount}, disabled={disabledCount})");
        return (target.Name, enabledCount, disabledCount);
    }

    /// <summary>
    /// Called after any manual Mod toggle/delete/enable in ModsPage:
    /// Never overwrites any saved profile! Strictly matches the current enabled Mod set against
    /// built-in and saved profiles, or falls back to "custom" (临时调整).
    /// </summary>
    public static void SyncActiveProfileAfterManualToggle()
    {
        try
        {
            lock (StoreLock)
            {
                var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: false);
                var (allIds, enabledIds) = ScanInstalledModIdSets();
                if (ReconcileActiveProfileLocked(store, allIds, enabledIds))
                {
                    SaveStoreLocked(store);
                }
            }
        }
        catch { }
    }

    public static (int modCount, long totalBytes) EstimateProfileBundleInfo(string profileId)
    {
        ModProfileDto target;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: true, reconcileSaves: false);
            target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
        }

        var modsToPack = ResolveInstalledModsForProfile(target);
        long total = 0;
        foreach (var m in modsToPack)
            total += AtomicFile.ComputeDirectorySize(m.FolderPath);
        return (modsToPack.Count, total);
    }

    private static List<ModItemDto> ResolveInstalledModsForProfile(ModProfileDto target)
    {
        var allMods = ModService.ScanMods().Mods
            .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId) && Directory.Exists(m.FolderPath))
            .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
            .Select(g => g.OrderByDescending(x => x.Enabled).First())
            .ToList();

        if (target.Id.Equals(VanillaId, StringComparison.OrdinalIgnoreCase))
            return new List<ModItemDto>();

        if (target.Id.Equals(DefaultId, StringComparison.OrdinalIgnoreCase))
            return allMods;

        var wanted = new HashSet<string>(target.EnabledModIds, StringComparer.OrdinalIgnoreCase);
        return allMods.Where(m => wanted.Contains(m.UniqueId)).ToList();
    }

    private static ModProfileShareFileDto BuildShareManifest(ModProfileDto target)
    {
        var installedById = ModService.ScanMods().Mods
            .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId))
            .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.OrderByDescending(x => x.Enabled).First(), StringComparer.OrdinalIgnoreCase);

        var ids = target.Id.Equals(DefaultId, StringComparison.OrdinalIgnoreCase)
            ? installedById.Keys.OrderBy(k => k, StringComparer.OrdinalIgnoreCase).ToList()
            : target.Id.Equals(VanillaId, StringComparison.OrdinalIgnoreCase)
                ? new List<string>()
                : target.EnabledModIds.Distinct(StringComparer.OrdinalIgnoreCase).OrderBy(k => k, StringComparer.OrdinalIgnoreCase).ToList();

        return new ModProfileShareFileDto
        {
            Format = ShareFormatId,
            Version = 1,
            Name = target.Name,
            ExportedAt = DateTime.UtcNow.ToString("O"),
            EnabledModIds = ids,
            Mods = ids.Select(id =>
            {
                installedById.TryGetValue(id, out var mod);
                return new ModProfileShareModEntry
                {
                    UniqueId = id,
                    Name = mod?.Name ?? id,
                    Version = mod?.Version ?? string.Empty
                };
            }).ToList()
        };
    }

    /// <summary>
    /// Exports a Mod Profile as a lightweight shareable JSON file into app cache for FileProvider sharing.
    /// </summary>
    public static (string filePath, string fileName) ExportProfileForShare(string profileId)
    {
        ModProfileDto target;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: true, reconcileSaves: false);
            target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
        }

        var shareDto = BuildShareManifest(target);
        string safeName = SanitizeFileName(target.Name);
        string fileName = $"{safeName}_模组方案.json";
        string exportDir = Path.Combine(Android.App.Application.Context.CacheDir!.AbsolutePath, "share_exports");
        Directory.CreateDirectory(exportDir);

        string outPath = Path.Combine(exportDir, fileName);
        AtomicFile.WriteAllText(outPath, JsonConvert.SerializeObject(shareDto, Formatting.Indented));
        return (outPath, fileName);
    }

    /// <summary>
    /// Exports a Mod Profile together with all of its installed Mod folders as a single .zip bundle
    /// containing resdw-profile.json + Mods/{modFolder}/... so a friend can import everything in one tap.
    /// </summary>
    public static (string filePath, string fileName, int modCount) ExportProfileBundleForShare(string profileId)
    {
        ModProfileDto target;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: true, reconcileSaves: false);
            target = store.Profiles.FirstOrDefault(p => p.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
                ?? throw new KeyNotFoundException("找不到这个方案");
        }

        var shareDto = BuildShareManifest(target);
        var modsToPack = ResolveInstalledModsForProfile(target);

        string safeName = SanitizeFileName(target.Name);
        string fileName = $"{safeName}_模组整合包.zip";
        string exportDir = Path.Combine(Android.App.Application.Context.CacheDir!.AbsolutePath, "share_exports");
        Directory.CreateDirectory(exportDir);

        // Prune stale share exports older than 1 hour
        try
        {
            var cutoff = DateTime.UtcNow.AddHours(-1);
            foreach (string old in Directory.EnumerateFiles(exportDir, "*.zip"))
            {
                if (File.GetLastWriteTimeUtc(old) < cutoff)
                    AtomicFile.TryDeleteFile(old);
            }
        }
        catch { }

        string zipPath = Path.Combine(exportDir, fileName);
        AtomicFile.TryDeleteFile(zipPath);

        using (var archive = ZipFile.Open(zipPath, ZipArchiveMode.Create))
        {
            var metaEntry = archive.CreateEntry("resdw-profile.json", CompressionLevel.Optimal);
            using (var sw = new StreamWriter(metaEntry.Open()))
                sw.Write(JsonConvert.SerializeObject(shareDto, Formatting.Indented));

            var usedFolderNames = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var mod in modsToPack)
            {
                string baseFolder = Path.GetFileName(mod.FolderPath);
                if (string.IsNullOrWhiteSpace(baseFolder))
                    baseFolder = SanitizeFileName(mod.Name);
                string entryFolder = baseFolder;
                int suffix = 2;
                while (!usedFolderNames.Add(entryFolder))
                    entryFolder = $"{baseFolder}_{suffix++}";

                foreach (string file in Directory.EnumerateFiles(mod.FolderPath, "*", SearchOption.AllDirectories))
                {
                    string rel = Path.GetRelativePath(mod.FolderPath, file).Replace('\\', '/');
                    archive.CreateEntryFromFile(file, $"Mods/{entryFolder}/{rel}", CompressionLevel.Optimal);
                }
            }
        }

        return (zipPath, fileName, modsToPack.Count);
    }

    public static bool IsProfileShareJsonContent(string text)
    {
        if (string.IsNullOrWhiteSpace(text)) return false;
        string t = text.TrimStart();
        if (!t.StartsWith("{")) return false;
        try
        {
            var obj = JObject.Parse(t);
            string? fmt = obj["format"]?.ToString();
            if (string.Equals(fmt, ShareFormatId, StringComparison.OrdinalIgnoreCase))
                return true;
            return obj["enabledModIds"] is JArray && !string.IsNullOrWhiteSpace(obj["name"]?.ToString());
        }
        catch
        {
            return false;
        }
    }

    /// <summary>
    /// Imports a Mod Profile from a .json share file or a .zip bundle (which may also contain Mods/).
    /// If the .zip bundle includes bundled Mods, installs them automatically (preserving existing config.json)
    /// and reports any still-missing Mods with full Name + Version details.
    /// </summary>
    public static ModProfileImportResult ImportProfileFromFile(string filePath)
    {
        if (!File.Exists(filePath))
            throw new FileNotFoundException("找不到要导入的方案文件");

        string? jsonText = null;
        bool hasBundledMods = false;

        // Case 1: direct JSON file
        try
        {
            var fi = new FileInfo(filePath);
            if (fi.Length <= 2 * 1024 * 1024)
            {
                string raw = File.ReadAllText(filePath);
                if (IsProfileShareJsonContent(raw))
                    jsonText = raw;
            }
        }
        catch { }

        // Case 2: ZIP archive containing a profile JSON (and optionally bundled Mods/)
        if (jsonText == null)
        {
            try
            {
                using var zip = ZipFile.OpenRead(filePath);
                foreach (var entry in zip.Entries)
                {
                    if (string.IsNullOrEmpty(entry.Name)) continue;
                    if (entry.Name.Equals("manifest.json", StringComparison.OrdinalIgnoreCase))
                        hasBundledMods = true;
                    if (jsonText == null &&
                        entry.Name.EndsWith(".json", StringComparison.OrdinalIgnoreCase) &&
                        entry.Length <= 2 * 1024 * 1024)
                    {
                        using var sr = new StreamReader(entry.Open());
                        string content = sr.ReadToEnd();
                        if (IsProfileShareJsonContent(content))
                            jsonText = content;
                    }
                }
            }
            catch { }
        }

        // Case 3: RAR archive containing a profile JSON (and optionally bundled Mods/)
        if (jsonText == null && ArchiveExtractor.TryInspectRarEntries(
            filePath,
            out var rarPaths,
            out _,
            out string? rarProfileJson,
            IsProfileShareJsonContent))
        {
            if (!string.IsNullOrWhiteSpace(rarProfileJson))
                jsonText = rarProfileJson;
            if (rarPaths.Any(p => Path.GetFileName(p).Equals("manifest.json", StringComparison.OrdinalIgnoreCase)))
                hasBundledMods = true;
        }

        if (string.IsNullOrWhiteSpace(jsonText))
            throw new InvalidOperationException("这个文件不是有效的模组方案");

        var dto = JsonConvert.DeserializeObject<ModProfileShareFileDto>(jsonText)
            ?? throw new InvalidOperationException("模组方案内容解析失败");

        // Install bundled Mods first if this is a full profile bundle (.zip)
        int installedBundled = 0;
        int configPreserved = 0;
        if (hasBundledMods)
        {
            var modInstall = ModService.InstallModArchiveDetailed(filePath);
            installedBundled = modInstall.InstalledCount;
            configPreserved = modInstall.ConfigPreservedCount;
        }

        string baseName = (dto.Name ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(baseName)) baseName = "导入的方案";
        if (baseName.Length > 20) baseName = baseName[..20];

        var modIds = (dto.EnabledModIds ?? new List<string>())
            .Where(id => !string.IsNullOrWhiteSpace(id))
            .Select(id => id.Trim())
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(id => id, StringComparer.OrdinalIgnoreCase)
            .ToList();

        var entryLookup = (dto.Mods ?? new List<ModProfileShareModEntry>())
            .Where(m => !string.IsNullOrWhiteSpace(m.UniqueId))
            .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.First(), StringComparer.OrdinalIgnoreCase);

        var (allIds, _) = ScanInstalledModIdSets();
        var installedSet = new HashSet<string>(allIds, StringComparer.OrdinalIgnoreCase);
        int matched = 0;
        var missingMods = new List<ModProfileShareModEntry>();
        var missingNames = new List<string>();
        foreach (string id in modIds)
        {
            if (installedSet.Contains(id))
            {
                matched++;
            }
            else
            {
                entryLookup.TryGetValue(id, out var entry);
                string dispName = !string.IsNullOrWhiteSpace(entry?.Name) ? entry!.Name : id;
                string dispVer = entry?.Version ?? string.Empty;
                missingMods.Add(new ModProfileShareModEntry
                {
                    UniqueId = id,
                    Name = dispName,
                    Version = dispVer
                });
                missingNames.Add(string.IsNullOrEmpty(dispVer) ? dispName : $"{dispName} (v{dispVer})");
            }
        }

        ModProfileDto created;
        lock (StoreLock)
        {
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true);
            string finalName = baseName;
            int suffix = 2;
            while (store.Profiles.Any(p => p.Name.Equals(finalName, StringComparison.OrdinalIgnoreCase)))
            {
                string tag = $" ({suffix++})";
                int maxPrefix = Math.Max(1, 24 - tag.Length);
                finalName = (baseName.Length > maxPrefix ? baseName[..maxPrefix] : baseName) + tag;
            }

            created = new ModProfileDto
            {
                Id = "p_" + Guid.NewGuid().ToString("N")[..8],
                Name = finalName,
                Builtin = false,
                EnabledModIds = modIds,
                ModHints = dto.Mods ?? new List<ModProfileShareModEntry>(),
                UpdatedAt = DateTime.UtcNow.ToString("O")
            };
            store.Profiles.Add(created);
            var (curAll, curEnabled) = ScanInstalledModIdSets();
            ReconcileActiveProfileLocked(store, curAll, curEnabled);
            SaveProfileWithScreenKeyPresetLocked(store, created);
            if (store.ActiveProfileId.Equals(created.Id, StringComparison.OrdinalIgnoreCase))
                ScreenKeyService.ActivatePresetIfExists(created.ScreenKeyPresetId);
        }

        return new ModProfileImportResult
        {
            Profile = created,
            InstalledBundledModCount = installedBundled,
            ConfigPreservedCount = configPreserved,
            MatchedCount = matched,
            MissingCount = missingMods.Count,
            MissingNames = missingNames,
            MissingMods = missingMods
        };
    }

    internal static void ValidateLaunchTarget(string? profileId, string? saveFolderName)
    {
        if (!string.IsNullOrWhiteSpace(profileId) &&
            !profileId.Equals(DefaultId, StringComparison.OrdinalIgnoreCase) &&
            !profileId.Equals(VanillaId, StringComparison.OrdinalIgnoreCase))
        {
            lock (StoreLock)
                _ = FindProfile(ReadStoreLocked(), profileId);
        }

        if (!string.IsNullOrWhiteSpace(saveFolderName))
        {
            if (saveFolderName.Contains('/') || saveFolderName.Contains('\\'))
                throw new ArgumentException("无效的存档名称");
            var saveDir = SaveService.ResolveExistingSaveDir(saveFolderName);
            if (!File.Exists(Path.Combine(saveDir, "SaveGameInfo")))
                throw new FileNotFoundException($"找不到存档：{saveFolderName}");
        }
    }

    internal static bool HasPendingLaunchChanges(string? profileId, string? saveFolderName)
    {
        lock (StoreLock)
        {
            var modScan = new Lazy<ModScanResponseDto>(() => ModService.ScanInstalledMods(ensureDirectories: false));
            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true,
                modScan: modScan, persistChanges: false, logAutoBindings: false);

            ModProfileDto? target = ResolveLaunchProfile(store, profileId, saveFolderName);
            if (target is not null)
            {
                if (!string.Equals(store.ActiveProfileId, target.Id, StringComparison.OrdinalIgnoreCase) ||
                    GetProfileModTargets(target, modScan.Value).Any(change => change.Mod.Enabled != change.Enable))
                    return true;
            }
            else
            {
                var (allModIds, enabledModIds) = ScanInstalledModIdSets(modScan);
                if (ReconcileActiveProfileLocked(store, allModIds, enabledModIds))
                    return true;
            }

            if (!string.IsNullOrWhiteSpace(store.LastLaunchProfileId) &&
                !string.Equals(store.LastLaunchProfileId, store.ActiveProfileId, StringComparison.OrdinalIgnoreCase))
                return true;

            return PlanLaunchSaveVisibility(store, saveFolderName).Moves.Count > 0;
        }
    }

    private static ModProfileDto FindProfile(ModProfilesStoreDto store, string profileId) =>
        store.Profiles.FirstOrDefault(profile => profile.Id.Equals(profileId, StringComparison.OrdinalIgnoreCase))
        ?? throw new KeyNotFoundException($"找不到模组方案：{profileId}");

    private static ModProfileDto? ResolveLaunchProfile(ModProfilesStoreDto store, string? profileId, string? saveFolderName)
    {
        if (!string.IsNullOrWhiteSpace(profileId))
            return FindProfile(store, profileId);
        if (!string.IsNullOrWhiteSpace(saveFolderName) && store.SaveBindings.TryGetValue(saveFolderName, out string? boundId))
            return store.Profiles.FirstOrDefault(profile => profile.Id.Equals(boundId, StringComparison.OrdinalIgnoreCase));
        return null;
    }

    internal static List<ModItemDto> GetModsEnabledForLaunch(string? profileId, string? saveFolderName)
    {
        lock (StoreLock)
        {
            var scan = new Lazy<ModScanResponseDto>(() => ModService.ScanInstalledMods(ensureDirectories: false));
            if (string.IsNullOrWhiteSpace(profileId) && string.IsNullOrWhiteSpace(saveFolderName))
                return GetProfileModTargets(null, scan.Value).Where(change => change.Enable).Select(change => change.Mod).ToList();

            var store = LoadStoreLocked(reconcileMods: false, reconcileSaves: true,
                modScan: scan, persistChanges: false, logAutoBindings: false);
            ModProfileDto? target = ResolveLaunchProfile(store, profileId, saveFolderName);
            return GetProfileModTargets(target, scan.Value).Where(change => change.Enable).Select(change => change.Mod).ToList();
        }
    }

    private static IEnumerable<(ModItemDto Mod, bool Enable)> GetProfileModTargets(
        ModProfileDto? profile, ModScanResponseDto scan)
    {
        bool enableAll = profile?.Id.Equals(DefaultId, StringComparison.OrdinalIgnoreCase) == true;
        bool disableAll = profile?.Id.Equals(VanillaId, StringComparison.OrdinalIgnoreCase) == true;
        var wanted = profile is null ? null : new HashSet<string>(profile.EnabledModIds, StringComparer.OrdinalIgnoreCase);

        foreach (var mod in scan.Mods)
        {
            if (!mod.Broken && !string.IsNullOrWhiteSpace(mod.UniqueId))
                yield return (mod, wanted is null ? mod.Enabled : enableAll || (!disableAll && wanted.Contains(mod.UniqueId)));
        }
    }

    internal static (ModProfilesStoreDto Store, string? ProfileName, int EnabledCount) ApplyLaunchChanges(
        string? profileId, string? targetSaveFolder, List<(string OriginalPath, string MovedPath)> moves,
        bool disableCriticalMods = false)
    {
        lock (StoreLock)
        {
            var modScan = new Lazy<ModScanResponseDto>(() => ModService.ScanInstalledMods(ensureDirectories: true));
            bool hasProfile = !string.IsNullOrWhiteSpace(profileId);
            var store = LoadStoreLocked(reconcileMods: !hasProfile, reconcileSaves: true,
                modScan: modScan, persistChanges: false);
            _launchChangesPending = true;

            string? profileName = null;
            int enabledCount = 0;
            ModProfileDto? target = ResolveLaunchProfile(store, profileId, targetSaveFolder);
            if (target is not null || disableCriticalMods)
            {
                var exclusions = disableCriticalMods ? ModCompatService.GetCriticalModPaths(modScan.Value.Mods) : null;
                foreach (var (mod, enable) in GetProfileModTargets(target, modScan.Value))
                {
                    bool shouldEnable = enable && exclusions?.Contains(mod.FolderPath) != true;
                    if (mod.Enabled != shouldEnable && ModService.ToggleModWithPath(mod.FolderPath, shouldEnable) is { } movedPath)
                    {
                        moves.Add((mod.FolderPath, movedPath));
                        mod.Enabled = shouldEnable;
                    }
                    if (shouldEnable) enabledCount++;
                }
                if (target is not null)
                {
                    store.ActiveProfileId = target.Id;
                    profileName = target.Name;
                }
                else
                {
                    var (allIds, enabledIds) = ScanInstalledModIdSets(modScan);
                    ReconcileActiveProfileLocked(store, allIds, enabledIds);
                }
            }
            else
            {
                enabledCount = modScan.Value.Mods.Count(m => !m.Broken && m.Enabled);
            }

            var (saveMoves, saveNames) = PlanLaunchSaveVisibility(store, targetSaveFolder);
            foreach (var (original, destination) in saveMoves)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(destination)!);
                Directory.Move(original, destination);
                moves.Add((original, destination));
            }
            store.KnownSaves = saveNames;
            store.LastLaunchProfileId = store.ActiveProfileId;
            if (store.Profiles.FirstOrDefault(p => p.Id.Equals(store.ActiveProfileId, StringComparison.OrdinalIgnoreCase)) is { } activeProfile)
            {
                string? previous = activeProfile.ScreenKeyPresetId;
                EnsureScreenKeyPreset(activeProfile);
                string? created = string.Equals(previous, activeProfile.ScreenKeyPresetId, StringComparison.OrdinalIgnoreCase)
                    ? null : activeProfile.ScreenKeyPresetId;
                string? launchPresetId = string.Equals(activeProfile.Id, VanillaId, StringComparison.OrdinalIgnoreCase)
                    ? "profile-vanilla"
                    : activeProfile.ScreenKeyPresetId;
                Action? restore = ScreenKeyService.ActivatePresetForLaunch(launchPresetId);
                if (restore is not null || created is not null)
                {
                    _rollbackLaunchScreenKeyPreset = () =>
                    {
                        restore?.Invoke();
                        if (created is not null)
                            ScreenKeyService.DeletePresetIfExists(created);
                    };
                }
            }
            return (store, profileName, enabledCount);
        }
    }

    private static (List<(string Original, string Destination)> Moves, List<string> SaveNames)
        PlanLaunchSaveVisibility(ModProfilesStoreDto store, string? targetSaveFolder)
    {
        var allSaveNames = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (string root in new[] { PathsConfig.SavesDir, PathsConfig.HiddenSavesDir })
        {
            if (!Directory.Exists(root)) continue;
            foreach (string dir in Directory.EnumerateDirectories(root))
            {
                if (File.Exists(Path.Combine(dir, "SaveGameInfo")))
                    allSaveNames.Add(Path.GetFileName(dir));
            }
        }

        bool hasTarget = !string.IsNullOrWhiteSpace(targetSaveFolder);
        if (hasTarget && !allSaveNames.Contains(targetSaveFolder!))
            throw new FileNotFoundException($"找不到存档：{targetSaveFolder}");

        string activeId = store.ActiveProfileId;
        string visibleProfile = activeId.Equals(CustomUnsavedId, StringComparison.OrdinalIgnoreCase)
            ? DefaultId
            : activeId;

        var moves = new List<(string Original, string Destination)>();
        foreach (string folderName in allSaveNames)
        {
            string effectiveBound = DefaultId;
            if (store.SaveBindings.TryGetValue(folderName, out string? boundId) &&
                store.Profiles.Any(profile => profile.Id.Equals(boundId, StringComparison.OrdinalIgnoreCase)))
            {
                effectiveBound = boundId!;
            }

            bool visible = hasTarget
                ? folderName.Equals(targetSaveFolder, StringComparison.OrdinalIgnoreCase)
                : effectiveBound.Equals(visibleProfile, StringComparison.OrdinalIgnoreCase);
            string original = Path.Combine(visible ? PathsConfig.HiddenSavesDir : PathsConfig.SavesDir, folderName);
            string destination = Path.Combine(visible ? PathsConfig.SavesDir : PathsConfig.HiddenSavesDir, folderName);
            if (Directory.Exists(original))
                moves.Add((original, destination));
        }

        return (moves, allSaveNames.OrderBy(name => name, StringComparer.OrdinalIgnoreCase).ToList());
    }

    internal static void CommitLaunchChanges(ModProfilesStoreDto store)
    {
        lock (StoreLock)
        {
            _rollbackLaunchScreenKeyPreset = null;
            SaveStoreLocked(store);
        }
    }

    internal static void EndLaunchChanges()
    {
        lock (StoreLock)
        {
            _rollbackLaunchScreenKeyPreset?.Invoke();
            _rollbackLaunchScreenKeyPreset = null;
            _launchChangesPending = false;
        }
    }

    private static string SanitizeFileName(string raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "ModProfile";
        var invalid = Path.GetInvalidFileNameChars();
        var cleaned = new string(raw.Trim().Select(c => invalid.Contains(c) || c == '/' || c == '\\' ? '_' : c).ToArray());
        return string.IsNullOrWhiteSpace(cleaned) ? "ModProfile" : cleaned;
    }

    private static void EnsureSaveVisible(string folderName)
    {
        string hiddenPath = Path.Combine(PathsConfig.HiddenSavesDir, folderName);
        string activePath = Path.Combine(PathsConfig.SavesDir, folderName);
        if (Directory.Exists(hiddenPath) && !Directory.Exists(activePath))
        {
            try { Directory.Move(hiddenPath, activePath); } catch { }
        }
    }
}
