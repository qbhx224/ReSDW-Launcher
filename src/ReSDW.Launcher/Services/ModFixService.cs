using System.IO.Compression;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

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

    public static List<ModFixPluginDto> ListPlugins()
    {
        PathsConfig.EnsureCoreDirectories();
        try
        {
            BundledCoreManager.EnsureModFixesInstalled();
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"EnsureModFixesInstalled warning: {ex.Message}");
        }

        var results = new List<ModFixPluginDto>();
        if (!Directory.Exists(PathsConfig.ModFixesDir)) return results;

        var dllFiles = Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*.dll", SearchOption.AllDirectories)
            .Concat(Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*.dll.disabled", SearchOption.AllDirectories))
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
            string name = pluginId;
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
                    name = obj["name"]?.ToString() ?? name;
                    desc = obj["description"]?.ToString() ?? desc;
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
    public static string? FindPluginDirectory(string pluginId)
    {
        if (string.IsNullOrWhiteSpace(pluginId) || !Directory.Exists(PathsConfig.ModFixesDir))
            return null;

        string targetDll = pluginId + ".dll";
        string targetDisabled = targetDll + ".disabled";

        string? file = Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*", SearchOption.AllDirectories)
            .FirstOrDefault(f =>
            {
                string fn = Path.GetFileName(f);
                return fn.Equals(targetDll, StringComparison.OrdinalIgnoreCase) ||
                       fn.Equals(targetDisabled, StringComparison.OrdinalIgnoreCase);
            });

        return file != null ? Path.GetDirectoryName(file) : null;
    }

    public static bool IsPluginInstalled(string pluginId) => FindPluginDirectory(pluginId) != null;

    public static int RestoreBundledPlugins()
    {
        BundledCoreManager.EnsureModFixesInstalled(force: true);
        return ListPlugins().Count;
    }

    /// <summary>
    /// Uninstalls a single ModFix plugin completely, including its directory (config, presets, quicksaves, rolling backups).
    /// Records removal in ModFixes install state so future APK updates never resurrect it.
    /// </summary>
    public static void DeletePlugin(string pluginId)
    {
        if (string.IsNullOrWhiteSpace(pluginId))
            throw new ArgumentException("无效的补丁插件 ID");

        string? pluginDir = FindPluginDirectory(pluginId);
        if (pluginDir == null)
            throw new FileNotFoundException($"找不到补丁插件: {pluginId}");

        string rootFull = Path.GetFullPath(PathsConfig.ModFixesDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        string dirFull = Path.GetFullPath(pluginDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);

        if (string.Equals(dirFull, rootFull, StringComparison.OrdinalIgnoreCase))
        {
            // Loose DLL directly in ModFixes root: delete only its DLL files, never the ModFixes root itself
            AtomicFile.TryDeleteFile(Path.Combine(rootFull, pluginId + ".dll"));
            AtomicFile.TryDeleteFile(Path.Combine(rootFull, pluginId + ".dll.disabled"));
            BundledCoreManager.RecordPluginRemoved(pluginId);
        }
        else
        {
            string folderName = Path.GetFileName(dirFull);
            Directory.Delete(dirFull, recursive: true);
            BundledCoreManager.RecordPluginRemoved(folderName);
        }

        PathsConfig.AppendLauncherLog($"Uninstalled ModFix plugin: {pluginId}");
    }

    public static void TogglePlugin(string pluginId, bool enable)
    {
        if (string.IsNullOrWhiteSpace(pluginId))
            throw new ArgumentException("无效的补丁插件 ID");

        PathsConfig.EnsureCoreDirectories();
        string targetDllName = pluginId + ".dll";
        string targetDisabledName = targetDllName + ".disabled";

        string? currentPath = Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*", SearchOption.AllDirectories)
            .FirstOrDefault(f =>
            {
                string fn = Path.GetFileName(f);
                return fn.Equals(targetDllName, StringComparison.OrdinalIgnoreCase) ||
                       fn.Equals(targetDisabledName, StringComparison.OrdinalIgnoreCase);
            });

        if (currentPath == null)
            throw new FileNotFoundException($"找不到补丁插件: {pluginId}");

        string dir = Path.GetDirectoryName(currentPath)!;
        string enabledPath = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, Path.GetRelativePath(PathsConfig.ModFixesDir, Path.Combine(dir, targetDllName)));
        string disabledPath = enabledPath + ".disabled";

        if (enable && File.Exists(disabledPath))
        {
            File.Move(disabledPath, enabledPath, overwrite: true);
        }
        else if (!enable && File.Exists(enabledPath))
        {
            File.Move(enabledPath, disabledPath, overwrite: true);
        }
    }

    public static int InstallFixArchive(string archiveFilePath)
    {
        PathsConfig.EnsureCoreDirectories();
        PathsConfig.EnsureAppWritableDirectory(PathsConfig.ModFixesDir);
        int dllCount = 0;

        using var zip = ZipFile.OpenRead(archiveFilePath);

        // Optional wrapper strip if someone zipped the outer "ModFixes/" folder
        string? wrapperPrefix = null;
        var nonEmpty = zip.Entries.Where(e => !string.IsNullOrEmpty(e.Name)).ToList();
        if (nonEmpty.Count > 0 && nonEmpty.All(e =>
            e.FullName.Replace('\\', '/').TrimStart('/').StartsWith("ModFixes/", StringComparison.OrdinalIgnoreCase)))
        {
            wrapperPrefix = "ModFixes/";
        }

        foreach (var entry in nonEmpty)
        {
            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (wrapperPrefix != null && rel.StartsWith(wrapperPrefix, StringComparison.OrdinalIgnoreCase))
                rel = rel[wrapperPrefix.Length..];
            if (string.IsNullOrWhiteSpace(rel)) continue;

            string dest = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, rel);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) PathsConfig.EnsureAppWritableDirectory(parent);

            bool isPresetTemplate = rel.Contains("/presets/", StringComparison.OrdinalIgnoreCase) &&
                entry.Name.EndsWith(".json", StringComparison.OrdinalIgnoreCase);
            if (isPresetTemplate && File.Exists(dest))
                continue;

            if (File.Exists(dest))
            {
                try { File.Delete(dest); } catch { }
            }
            using (var src = entry.Open())
            using (var dst = new FileStream(dest, FileMode.Create, FileAccess.Write, FileShare.None))
            {
                src.CopyTo(dst);
            }

            if (entry.Name.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
                !entry.Name.Equals(SharedLibName, StringComparison.OrdinalIgnoreCase))
            {
                dllCount++;
            }
        }

        if (dllCount == 0)
            throw new InvalidOperationException("压缩包内未找到任何兼容补丁 DLL");

        PathsConfig.AppendLauncherLog($"Imported {dllCount} ModFix plugin DLL(s) from archive");
        return dllCount;
    }
}
