using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

/// <summary>
/// Generic schema-driven config.json manager for SDWModFixes plugins,
/// plus SmartSaveBackup isolated QuickSave slot &amp; rolling morning backup readers/restorers.
/// (ScreenKeyOverlay's dedicated preset/share/hotkey logic lives in ScreenKeyService.)
/// </summary>
public static class PluginConfigService
{
    private static string? FindSaveBackupPlugin() =>
        ModFixService.FindPluginDirectory("SmartSaveBackup") ??
        ModFixService.FindPluginDirectory("DisableSaveBackup");

    public static bool IsSaveBackupPluginInstalled() => FindSaveBackupPlugin() != null;

    public static (string QuickSavesDir, string RollingBackupsDir)? TryGetSaveBackupDirs() =>
        FindSaveBackupPlugin() is { } dir
            ? (Path.Combine(dir, "quicksaves"), Path.Combine(dir, "rolling"))
            : null;

    public static string SmartSaveDir => FindSaveBackupPlugin() ?? Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup");
    public static string QuickSavesDir => Path.Combine(SmartSaveDir, "quicksaves");
    public static string RollingBackupsDir => Path.Combine(SmartSaveDir, "rolling");

    public static object ReadPluginConfig(string pluginId)
    {
        string pluginDir = ModFixService.FindPluginDirectory(pluginId)
            ?? throw new FileNotFoundException($"插件「{pluginId}」未安装");

        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        JObject? existing = TryParseJsonFile(Path.Combine(pluginDir, "config.json"));

        string name = info?["name"]?.ToString() ?? pluginId;
        bool hotReload = info?["hotReload"]?.Value<bool>() ?? false;
        string configEditor = info?["configEditor"]?.ToString()?.Trim() ?? "";

        JArray schema = info?["settings"] is JArray declared && declared.Count > 0
            ? (JArray)declared.DeepClone()
            : InferSchemaFromConfig(existing);

        if (string.IsNullOrEmpty(configEditor))
            configEditor = schema.Count > 0 ? "schema" : "none";

        JObject merged = new();
        foreach (var field in schema.OfType<JObject>())
        {
            string? key = field["key"]?.ToString();
            if (!string.IsNullOrWhiteSpace(key) && field["default"] != null)
                merged[key] = field["default"]!.DeepClone();
        }
        if (existing != null)
        {
            foreach (var prop in existing.Properties())
                merged[prop.Name] = prop.Value.DeepClone();
        }

        return new
        {
            pluginId,
            name,
            hotReload,
            configEditor,
            schema,
            config = merged
        };
    }

    public static JObject WritePluginConfig(string pluginId, JObject config)
    {
        string pluginDir = ModFixService.FindPluginDirectory(pluginId)
            ?? throw new FileNotFoundException($"插件「{pluginId}」未安装");

        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        JObject? existing = TryParseJsonFile(Path.Combine(pluginDir, "config.json"));
        JArray? schema = info?["settings"] as JArray;

        JObject normalized = existing != null ? (JObject)existing.DeepClone() : new JObject();

        if (schema != null)
        {
            foreach (var field in schema.OfType<JObject>())
            {
                string? key = field["key"]?.ToString();
                if (!string.IsNullOrWhiteSpace(key) && normalized[key] == null && field["default"] != null)
                    normalized[key] = field["default"]!.DeepClone();
            }
        }

        foreach (var prop in config.Properties())
            normalized[prop.Name] = prop.Value.DeepClone();

        if (schema != null)
        {
            foreach (var field in schema.OfType<JObject>())
            {
                string? key = field["key"]?.ToString();
                if (string.IsNullOrWhiteSpace(key) || normalized[key] == null) continue;
                string type = (field["type"]?.ToString() ?? "").ToLowerInvariant();
                if (type == "int")
                {
                    int val = normalized[key]!.Value<int>();
                    if (field["min"] != null) val = Math.Max(val, field["min"]!.Value<int>());
                    if (field["max"] != null) val = Math.Min(val, field["max"]!.Value<int>());
                    normalized[key] = val;
                }
                else if (type == "double" || type == "float" || type == "number")
                {
                    double val = normalized[key]!.Value<double>();
                    if (field["min"] != null) val = Math.Max(val, field["min"]!.Value<double>());
                    if (field["max"] != null) val = Math.Min(val, field["max"]!.Value<double>());
                    normalized[key] = Math.Round(val, 4);
                }
                else if (type == "bool")
                {
                    normalized[key] = normalized[key]!.Value<bool>();
                }
            }
        }

        AtomicFile.WriteAllText(Path.Combine(pluginDir, "config.json"), normalized.ToString(Formatting.Indented));
        return normalized;
    }

    internal static JObject? TryParseJsonFile(string path)
    {
        if (!File.Exists(path)) return null;
        try { return JObject.Parse(File.ReadAllText(path)); }
        catch { return null; }
    }

    private static JArray InferSchemaFromConfig(JObject? existing)
    {
        var schema = new JArray();
        if (existing == null) return schema;
        foreach (var prop in existing.Properties())
        {
            switch (prop.Value.Type)
            {
                case JTokenType.Boolean:
                    schema.Add(new JObject { ["key"] = prop.Name, ["type"] = "bool", ["title"] = prop.Name, ["default"] = prop.Value.Value<bool>() });
                    break;
                case JTokenType.Integer:
                    schema.Add(new JObject { ["key"] = prop.Name, ["type"] = "int", ["title"] = prop.Name, ["default"] = prop.Value.Value<int>() });
                    break;
                case JTokenType.Float:
                    schema.Add(new JObject { ["key"] = prop.Name, ["type"] = "double", ["title"] = prop.Name, ["default"] = prop.Value.Value<double>() });
                    break;
                case JTokenType.String:
                    schema.Add(new JObject { ["key"] = prop.Name, ["type"] = "string", ["title"] = prop.Name, ["default"] = prop.Value.ToString() });
                    break;
            }
        }
        return schema;
    }

    public static QuickSaveSnapshotDto? ReadQuickSaveSnapshot(string saveFolderName) =>
        ReadQuickSaveSnapshot(null, saveFolderName);

    public static QuickSaveSnapshotDto? ReadQuickSaveSnapshot(string? quickSavesDir, string saveFolderName)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(saveFolderName)) return null;
            string slotDir = PathsConfig.ResolveSafeChild(quickSavesDir ?? QuickSavesDir, saveFolderName);
            string snapPath = Path.Combine(slotDir, "snapshot.json");
            if (!File.Exists(snapPath)) return null;
            return JsonConvert.DeserializeObject<QuickSaveSnapshotDto>(File.ReadAllText(snapPath));
        }
        catch
        {
            return null;
        }
    }

    public static (bool Exists, string ModifiedText) CheckMorningRollingBackup(string saveFolderName) =>
        CheckMorningRollingBackup(null, saveFolderName);

    public static (bool Exists, string ModifiedText) CheckMorningRollingBackup(string? rollingBackupsDir, string saveFolderName)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(saveFolderName)) return (false, string.Empty);
            string dir = PathsConfig.ResolveSafeChild(rollingBackupsDir ?? RollingBackupsDir, saveFolderName);
            string info = Path.Combine(dir, "SaveGameInfo");
            string main = Path.Combine(dir, saveFolderName);
            if (!File.Exists(info) || !File.Exists(main)) return (false, string.Empty);
            return (true, File.GetLastWriteTime(info).ToString("yyyy-MM-dd HH:mm"));
        }
        catch
        {
            return (false, string.Empty);
        }
    }

    public static void DeleteQuickSaveSlot(string saveFolderName)
    {
        if (string.IsNullOrWhiteSpace(saveFolderName))
            throw new ArgumentException("无效的存档名称");
        string slotDir = PathsConfig.ResolveSafeChild(QuickSavesDir, saveFolderName);
        if (Directory.Exists(slotDir))
            Directory.Delete(slotDir, recursive: true);
    }

    public static void RestoreMorningRollingBackup(string saveFolderName)
    {
        if (string.IsNullOrWhiteSpace(saveFolderName))
            throw new ArgumentException("无效的存档名称");

        string rollingDir = PathsConfig.ResolveSafeChild(RollingBackupsDir, saveFolderName);
        string srcMain = Path.Combine(rollingDir, saveFolderName);
        string srcInfo = Path.Combine(rollingDir, "SaveGameInfo");
        if (!File.Exists(srcMain) || !File.Exists(srcInfo))
            throw new FileNotFoundException("未找到该存档的清晨防损备份");

        string targetDir = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, saveFolderName);
        Directory.CreateDirectory(targetDir);

        AtomicFile.WriteAllBytes(Path.Combine(targetDir, saveFolderName), File.ReadAllBytes(srcMain));
        AtomicFile.WriteAllBytes(Path.Combine(targetDir, "SaveGameInfo"), File.ReadAllBytes(srcInfo));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.SavesDir, "EMERGENCY_SAVE"));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.HiddenSavesDir, "EMERGENCY_SAVE"));
    }
}

public sealed class QuickSaveSnapshotDto
{
    [JsonProperty("SchemaVersion")] public int SchemaVersion { get; set; }
    [JsonProperty("SaveFolderName")] public string SaveFolderName { get; set; } = string.Empty;
    [JsonProperty("LocationName")] public string LocationName { get; set; } = string.Empty;
    [JsonProperty("LocationDisplayName")] public string LocationDisplayName { get; set; } = string.Empty;
    [JsonProperty("TileX")] public int TileX { get; set; }
    [JsonProperty("TileY")] public int TileY { get; set; }
    [JsonProperty("FacingDirection")] public int FacingDirection { get; set; }
    [JsonProperty("TimeOfDay")] public int TimeOfDay { get; set; }
    [JsonProperty("Stamina")] public double Stamina { get; set; }
    [JsonProperty("Health")] public int Health { get; set; }
    [JsonProperty("DayOfMonth")] public int DayOfMonth { get; set; }
    [JsonProperty("Season")] public string Season { get; set; } = "spring";
    [JsonProperty("Year")] public int Year { get; set; }
    [JsonProperty("SavedAtUtc")] public string SavedAtUtc { get; set; } = string.Empty;
}
