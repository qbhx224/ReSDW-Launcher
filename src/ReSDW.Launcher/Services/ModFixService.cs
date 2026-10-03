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
        BundledCoreManager.EnsureModFixesInstalled();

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
            string desc = "移动端模组兼容补丁";
            string targetModId = "";
            string version = "1.0.0";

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
                }
                catch { }
            }

            results.Add(new ModFixPluginDto
            {
                Id = pluginId,
                Name = name,
                Description = desc,
                TargetModId = targetModId,
                Version = version,
                FileName = baseDllName,
                Enabled = enabled
            });
        }

        return results.OrderBy(p => p.Name, StringComparer.OrdinalIgnoreCase).ToList();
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
        int dllCount = 0;

        using var zip = ZipFile.OpenRead(archiveFilePath);
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string dest = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, entry.FullName);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
            entry.ExtractToFile(dest, overwrite: true);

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
