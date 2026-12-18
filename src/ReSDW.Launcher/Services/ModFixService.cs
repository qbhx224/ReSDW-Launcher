using System.IO.Compression;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class ModFixPluginDto
{
    [JsonProperty("id")] public string Id { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("description")] public string Description { get; set; } = string.Empty;
    [JsonProperty("targetModId")] public string TargetModId { get; set; } = string.Empty;
    [JsonProperty("version")] public string Version { get; set; } = "1.0.0";
    [JsonProperty("fileName")] public string FileName { get; set; } = string.Empty;
    [JsonProperty("enabled")] public bool Enabled { get; set; }
    [JsonProperty("configurable")] public bool Configurable { get; set; }
    [JsonProperty("configEditor")] public string ConfigEditor { get; set; } = "none";
    [JsonProperty("hotReload")] public bool HotReload { get; set; }
}

/// <summary>
/// Manages hot-pluggable SDWModFixes (IMobileFixPlugin) DLLs located under ExternalFilesDir/ModFixes.
/// Toggling a plugin atomically renames *.dll to or from *.dll.disabled so SMAPI-Android's ModFixPluginLoader
/// skips disabled plugins cleanly.
/// </summary>
public static class ModFixService
{
    private const string SharedLibName = "SDWModFixes.Shared.dll";
    private static readonly object PluginMutationLock = new();
    private static readonly HashSet<string> SkippedDataDirectories = new(StringComparer.OrdinalIgnoreCase)
    {
        "QuickSaves",
        "RollingBackups",
        "rolling",
        "morning_hold",
        "Presets",
        "Backups",
        "Cache",
        "Logs"
    };

    private static IEnumerable<string> EnumeratePluginDllFiles(string root)
    {
        if (!Directory.Exists(root))
            yield break;

        var pending = new Stack<string>();
        pending.Push(root);
        while (pending.Count > 0)
        {
            string current = pending.Pop();
            IEnumerable<string> files;
            try
            {
                files = Directory.EnumerateFiles(current);
            }
            catch
            {
                continue;
            }

            foreach (string file in files)
            {
                if (file.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) ||
                    file.EndsWith(".dll.disabled", StringComparison.OrdinalIgnoreCase))
                {
                    yield return file;
                }
            }

            IEnumerable<string> subDirs;
            try
            {
                subDirs = Directory.EnumerateDirectories(current);
            }
            catch
            {
                continue;
            }

            foreach (string subDir in subDirs)
            {
                string name = Path.GetFileName(subDir);
                if (name.StartsWith('.') || SkippedDataDirectories.Contains(name))
                    continue;
                pending.Push(subDir);
            }
        }
    }

    public static List<ModFixPluginDto> ListPlugins() => ListPlugins(ensureDirectories: true);

    internal static List<ModFixPluginDto> ListPlugins(bool ensureDirectories)
    {
        if (ensureDirectories)
            PathsConfig.EnsureCoreDirectories();

        var results = new List<ModFixPluginDto>();
        if (!Directory.Exists(PathsConfig.ModFixesDir)) return results;

        var dllFiles = EnumeratePluginDllFiles(PathsConfig.ModFixesDir)
            .OrderBy(p => p, StringComparer.OrdinalIgnoreCase);

        var seenIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (string file in dllFiles)
        {
            string fileName = Path.GetFileName(file);
            if (fileName.Equals(SharedLibName, StringComparison.OrdinalIgnoreCase) ||
                fileName.Equals(SharedLibName + ".disabled", StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            bool enabled = file.EndsWith(".dll", StringComparison.OrdinalIgnoreCase);
            string baseDllName = enabled ? fileName : fileName[..^".disabled".Length];
            string pluginId = Path.GetFileNameWithoutExtension(baseDllName);
            if (!seenIds.Add(pluginId)) continue;

            string dir = Path.GetDirectoryName(file) ?? PathsConfig.ModFixesDir;
            string name = ModCompatService.PluginName(pluginId);
            string desc = "";
            string targetModId = "";
            string version = "1.0.0";
            string configEditor = "none";
            bool hotReload = false;

            string infoPath = Path.Combine(dir, "info.json");
            if (File.Exists(infoPath))
            {
                try
                {
                    var obj = JObject.Parse(File.ReadAllText(infoPath));
                    name = LocalizedMetadata.PluginText(obj, pluginId, "name", name);
                    desc = LocalizedMetadata.PluginText(obj, pluginId, "description");
                    targetModId = obj["targetModId"]?.ToString() ?? targetModId;
                    version = obj["version"]?.ToString() ?? version;
                    hotReload = obj["hotReload"]?.Value<bool>() ?? false;

                    string declaredEditor = obj["configEditor"]?.ToString()?.Trim() ?? "";
                    bool hasSettingsSchema = obj["settings"] is JArray arr && arr.Count > 0;
                    if (!string.IsNullOrEmpty(declaredEditor))
                    {
                        configEditor = declaredEditor;
                    }
                    else if (hasSettingsSchema)
                    {
                        configEditor = "schema";
                    }
                }
                catch { }
            }

            // Fallback: if a plugin has a config.json on disk without declaring info.json settings,
            // allow generic schema-inferred editing automatically.
            if (configEditor.Equals("none", StringComparison.OrdinalIgnoreCase) &&
                File.Exists(Path.Combine(dir, "config.json")))
            {
                configEditor = "schema";
            }

            bool configurable = !configEditor.Equals("none", StringComparison.OrdinalIgnoreCase);

            results.Add(new ModFixPluginDto
            {
                Id = pluginId,
                Name = name,
                Description = desc,
                TargetModId = targetModId,
                Version = version,
                FileName = baseDllName,
                Enabled = enabled,
                Configurable = configurable,
                ConfigEditor = configEditor,
                HotReload = hotReload
            });
        }

        return results.OrderBy(p => p.Name, StringComparer.OrdinalIgnoreCase).ToList();
    }

    /// <summary>
    /// Locates the directory of an actually installed ModFix plugin (*.dll or *.dll.disabled).
    /// Returns null if the plugin is not present on disk.
    /// </summary>
    public static string? FindPluginDirectory(string pluginId) =>
        Path.GetDirectoryName(FindPluginFiles(pluginId).FirstOrDefault());

    internal static IEnumerable<string> FindPluginFiles(string pluginId)
    {
        string root = PathsConfig.ModFixesDir;
        if (string.IsNullOrWhiteSpace(pluginId) || !Directory.Exists(root))
            return [];

        string targetDll = pluginId + ".dll";
        string targetDisabled = targetDll + ".disabled";
        return EnumeratePluginDllFiles(root)
            .Where(file =>
            {
                string name = Path.GetFileName(file);
                return name.Equals(targetDll, StringComparison.OrdinalIgnoreCase) ||
                       name.Equals(targetDisabled, StringComparison.OrdinalIgnoreCase);
            });
    }

    /// <summary>
    /// Uninstalls a single ModFix plugin completely, including its directory (config, presets, quicksaves, rolling backups).
    /// </summary>
    public static void DeletePlugin(string pluginId)
    {
        if (string.IsNullOrWhiteSpace(pluginId))
            throw new ArgumentException(HostStrings.Get("patch.invalidId"));

        lock (PluginMutationLock)
        {
            string? pluginDir = FindPluginDirectory(pluginId);
            if (pluginDir == null)
                throw new FileNotFoundException(HostStrings.Format("patch.missing", pluginId));

            string rootFull = Path.GetFullPath(PathsConfig.ModFixesDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);

            // Remove all matching copies (both subdirectory and any legacy root-level DLL)
            int guard = 0;
            while (pluginDir != null && guard++ < 8)
            {
                string dirFull = Path.GetFullPath(pluginDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
                if (string.Equals(dirFull, rootFull, StringComparison.OrdinalIgnoreCase))
                {
                    AtomicFile.TryDeleteFile(Path.Combine(rootFull, pluginId + ".dll"));
                    AtomicFile.TryDeleteFile(Path.Combine(rootFull, pluginId + ".dll.disabled"));
                }
                else
                {
                    Directory.Delete(dirFull, recursive: true);
                }
                pluginDir = FindPluginDirectory(pluginId);
            }

            PathsConfig.AppendLauncherLog($"Uninstalled ModFix plugin: {pluginId}");
        }
    }

    public static void TogglePlugin(string pluginId, bool enable)
    {
        if (string.IsNullOrWhiteSpace(pluginId))
            throw new ArgumentException(HostStrings.Get("patch.invalidId"));

        lock (PluginMutationLock)
        {
            PathsConfig.EnsureCoreDirectories(force: true);
            string? currentPath = FindPluginFiles(pluginId).FirstOrDefault();

            if (currentPath == null)
                throw new FileNotFoundException(HostStrings.Format("patch.missing", pluginId));

            bool disabled = currentPath.EndsWith(".disabled", StringComparison.OrdinalIgnoreCase);
            if (enable != disabled)
                return;

            string destination = enable ? currentPath[..^".disabled".Length] : currentPath + ".disabled";
            string safePath = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, Path.GetRelativePath(PathsConfig.ModFixesDir, destination));
            File.Move(currentPath, safePath, overwrite: true);
        }
    }

    public static int InstallFixArchive(
        string archiveFilePath,
        Action<string, int, int, int>? onProgress = null)
    {
        if (!ArchiveExtractor.IsRarFile(archiveFilePath))
        {
            try
            {
                using var zip = ZipFile.OpenRead(archiveFilePath);
                onProgress?.Invoke(HostStrings.Get("patch.installing"), 65, 0, 0);
                lock (PluginMutationLock)
                {
                    return InstallFixEntries(zip);
                }
            }
            catch (InvalidDataException)
            {
                // Fall through to staging extraction for .7z / non-ZIP archives
            }
        }

        PathsConfig.EnsureCoreDirectories(force: true);
        string stageDir = Path.Combine(PathsConfig.StagingDir, $"fix-stage-{Guid.NewGuid():N}");
        Directory.CreateDirectory(stageDir);
        try
        {
            onProgress?.Invoke(HostStrings.Get("patch.extracting"), 30, 0, 0);
            ArchiveExtractor.ExtractSafe(archiveFilePath, stageDir, skipEntry: null, onProgress: (done, total) =>
            {
                int pct = total > 0 ? 30 + (int)Math.Round(done * 50.0 / total) : 55;
                string msg = total > 0
                    ? HostStrings.Format("patch.progress", done, total)
                    : HostStrings.Format("patch.extracted", done);
                onProgress?.Invoke(msg, Math.Clamp(pct, 30, 80), done, total);
            });
            onProgress?.Invoke(HostStrings.Get("patch.writing"), 88, 0, 0);
            string tempZip = Path.Combine(PathsConfig.StagingDir, $"fix-repack-{Guid.NewGuid():N}.zip");
            try
            {
                ZipFile.CreateFromDirectory(stageDir, tempZip, CompressionLevel.Fastest, includeBaseDirectory: false);
                using var zip = ZipFile.OpenRead(tempZip);
                lock (PluginMutationLock)
                {
                    return InstallFixEntries(zip);
                }
            }
            finally
            {
                AtomicFile.TryDeleteFile(tempZip);
            }
        }
        finally
        {
            try { if (Directory.Exists(stageDir)) Directory.Delete(stageDir, recursive: true); } catch { }
        }
    }

    private static int InstallFixEntries(ZipArchive zip)
    {
        string root = PathsConfig.ModFixesDir;
        const string wrapper = "ModFixes/";
        var files = zip.Entries
            .Where(entry => !string.IsNullOrEmpty(entry.Name))
            .Select(entry => (Entry: entry, RelativePath: entry.FullName.Replace('\\', '/').TrimStart('/')))
            .ToList();
        bool stripWrapper = files.All(file => file.RelativePath.StartsWith(wrapper, StringComparison.OrdinalIgnoreCase));

        var entries = new List<(ZipArchiveEntry Entry, string Destination)>();
        foreach (var (entry, relativePath) in files)
        {
            string relative = stripWrapper ? relativePath[wrapper.Length..] : relativePath;
            if (string.IsNullOrWhiteSpace(relative)) continue;
            entries.Add((entry, PathsConfig.ResolveSafeChild(root, relative)));
        }

        // Resolve every DLL before writing any archive entry.
        var pluginTargets = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var directoryAliases = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var (_, destination) in entries)
        {
            string name = Path.GetFileName(destination);
            if (!IsPluginDll(name)) continue;

            string pluginId = Path.GetFileNameWithoutExtension(name);
            string targetDir = Path.GetDirectoryName(destination)!;
            if (pluginTargets.TryGetValue(pluginId, out string? previous))
            {
                if (!string.Equals(Path.GetDirectoryName(previous), targetDir, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException(HostStrings.Format("patch.duplicate", pluginId));
                continue;
            }

            string target = ResolvePluginUpgradePath(pluginId, destination, targetDir);
            pluginTargets.Add(pluginId, target);
            string actualDir = Path.GetDirectoryName(target)!;
            if (!actualDir.Equals(targetDir, StringComparison.Ordinal))
                directoryAliases[targetDir] = actualDir;
        }

        PathsConfig.EnsureCoreDirectories(force: true);
        foreach (var (entry, destination) in entries)
        {
            string name = Path.GetFileName(destination);
            string target = IsPluginDll(name)
                ? pluginTargets[Path.GetFileNameWithoutExtension(name)]
                : UseInstalledDirectoryCasing(destination, directoryAliases);

            bool preserveExisting = IsPluginUserData(Path.GetRelativePath(root, target));
            if (preserveExisting && File.Exists(target))
                continue;

            PathsConfig.EnsureAppWritableDirectory(Path.GetDirectoryName(target)!);
            ExtractPluginFile(entry, target, preserveExisting);
        }

        int dllCount = pluginTargets.Count;
        if (dllCount == 0 && !File.Exists(Path.Combine(root, SharedLibName)))
            throw new InvalidOperationException(HostStrings.Get("patch.noDll"));

        PathsConfig.AppendLauncherLog($"Imported {dllCount} ModFix plugin DLL(s) from archive");
        return dllCount;
    }

    private static bool IsPluginDll(string name) =>
        name.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
        !name.Equals(SharedLibName, StringComparison.OrdinalIgnoreCase);

    private static string ResolvePluginUpgradePath(string pluginId, string destination, string targetDir)
    {
        string? enabledPath = null;
        string? disabledPath = null;
        foreach (string installed in FindPluginFiles(pluginId))
        {
            string installedPath = Path.GetFullPath(installed);
            string installedDir = Path.GetDirectoryName(installedPath)!;
            if (!installedDir.Equals(targetDir, StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException(
                    HostStrings.Format("patch.conflict", pluginId, installedDir, targetDir));
            }

            if (installedPath.EndsWith(".disabled", StringComparison.OrdinalIgnoreCase))
                disabledPath ??= installedPath;
            else
                enabledPath ??= installedPath;
        }

        return enabledPath ?? disabledPath ?? destination;
    }

    private static string UseInstalledDirectoryCasing(string path, Dictionary<string, string> directoryAliases)
    {
        if (directoryAliases.Count == 0)
            return path;

        for (string? dir = Path.GetDirectoryName(path); dir != null; dir = Path.GetDirectoryName(dir))
        {
            if (directoryAliases.TryGetValue(dir, out string? actualDir))
                return Path.Combine(actualDir, Path.GetRelativePath(dir, path));
        }
        return path;
    }

    private static bool IsPluginUserData(string relativePath)
    {
        string path = "/" + relativePath.Replace('\\', '/');
        return Path.GetFileName(path).Equals("config.json", StringComparison.OrdinalIgnoreCase) ||
               path.Contains("/quicksaves/", StringComparison.OrdinalIgnoreCase) ||
               path.Contains("/rolling/", StringComparison.OrdinalIgnoreCase) ||
               (path.EndsWith(".json", StringComparison.OrdinalIgnoreCase) &&
                path.Contains("/presets/", StringComparison.OrdinalIgnoreCase));
    }

    private static void ExtractPluginFile(ZipArchiveEntry entry, string destination, bool preserveExisting)
    {
        string tempFile = destination + $".{Guid.NewGuid():N}.tmp";
        try
        {
            using (var source = entry.Open())
            using (var target = new FileStream(tempFile, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                source.CopyTo(target);
            }

            try
            {
                File.Move(tempFile, destination, overwrite: !preserveExisting);
            }
            catch (IOException) when (preserveExisting && File.Exists(destination))
            {
                // A user configuration may have been saved while the default was being extracted.
            }
        }
        finally
        {
            AtomicFile.TryDeleteFile(tempFile);
        }
    }
}
