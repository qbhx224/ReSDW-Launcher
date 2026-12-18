using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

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
            ?? throw new FileNotFoundException(HostStrings.Format("patch.notInstalled", pluginId));

        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        JObject? existing = TryParseJsonFile(Path.Combine(pluginDir, "config.json"));

        string name = info == null ? pluginId : LocalizedMetadata.PluginText(info, pluginId, "name", pluginId);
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
            LocalizedMetadata.LocalizeSetting(field, pluginId);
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
            ?? throw new FileNotFoundException(HostStrings.Format("patch.notInstalled", pluginId));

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
            throw new ArgumentException(HostStrings.Get("save.invalidName"));
        string slotDir = PathsConfig.ResolveSafeChild(QuickSavesDir, saveFolderName);
        if (Directory.Exists(slotDir))
            Directory.Delete(slotDir, recursive: true);
    }

    public static void RestoreMorningRollingBackup(string saveFolderName)
    {
        if (string.IsNullOrWhiteSpace(saveFolderName))
            throw new ArgumentException(HostStrings.Get("save.invalidName"));

        using var restoreLock = SmapiCoreManager.LockSaveRestore();
        SaveRestoreTransaction.RecoverInterrupted();

        string rollingDir = PathsConfig.ResolveSafeChild(RollingBackupsDir, saveFolderName);
        SaveRestoreTransaction.ValidateSaveFiles(rollingDir, saveFolderName);

        string destPrimary = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, saveFolderName);
        string destHidden = PathsConfig.ResolveSafeChild(PathsConfig.HiddenSavesDir, saveFolderName);
        bool primaryExists = Directory.Exists(destPrimary);
        bool hiddenExists = Directory.Exists(destHidden);
        if (primaryExists && hiddenExists)
            throw new InvalidOperationException(HostStrings.Format("save.duplicate", saveFolderName));

        string targetDir = hiddenExists ? destHidden : destPrimary;
        SaveRestoreTransaction.Install(targetDir, stagedDir =>
        {
            if (Directory.Exists(targetDir))
                SaveRestoreTransaction.CopyDirectory(targetDir, stagedDir, [saveFolderName, "SaveGameInfo"]);
            else
                Directory.CreateDirectory(stagedDir);

            File.Copy(Path.Combine(rollingDir, saveFolderName), Path.Combine(stagedDir, saveFolderName));
            File.Copy(Path.Combine(rollingDir, "SaveGameInfo"), Path.Combine(stagedDir, "SaveGameInfo"));
            SaveRestoreTransaction.ValidateSaveFiles(stagedDir, saveFolderName);
        });
        SaveService.InvalidateMetadataCache(targetDir);
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.SavesDir, "EMERGENCY_SAVE"));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.HiddenSavesDir, "EMERGENCY_SAVE"));
    }
}

internal static class SaveRestoreTransaction
{
    private const string WorkDirectoryName = ".restore-work";
    private const string StagePrefix = "restore-stage-";
    private const string BackupPrefix = "restore-bak-";

    public static void ValidateSaveFiles(string directory, string folderName)
    {
        foreach (string name in new[] { folderName, "SaveGameInfo" })
        {
            var file = new FileInfo(Path.Combine(directory, name));
            if (!file.Exists || file.Length == 0)
                throw new InvalidDataException(HostStrings.Format("save.invalidFile", file.FullName));
        }
    }

    // Callers hold the game-process lock throughout the transaction and recovery.
    public static void Install(string targetDir, Action<string> stage)
    {
        string folderName = Path.GetFileName(targetDir);
        string workDir = Path.Combine(Path.GetDirectoryName(targetDir)!, WorkDirectoryName);
        if (string.Equals(targetDir, workDir, StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException(HostStrings.Format("save.invalidFolder", folderName));

        string id = Guid.NewGuid().ToString("N");
        string stageDir = Path.Combine(workDir, StagePrefix + id);
        string backupParent = Path.Combine(workDir, BackupPrefix + id);
        string backupDir = Path.Combine(backupParent, folderName);
        Directory.CreateDirectory(workDir);

        try
        {
            stage(stageDir);
            bool hadLiveSlot = Directory.Exists(targetDir);
            if (hadLiveSlot)
            {
                Directory.CreateDirectory(backupParent);
                Directory.Move(targetDir, backupDir);
            }

            try
            {
                Directory.Move(stageDir, targetDir);
            }
            catch
            {
                if (hadLiveSlot)
                    Directory.Move(backupDir, targetDir);
                throw;
            }

            TryDeleteDirectory(backupParent);
        }
        finally
        {
            TryDeleteDirectory(stageDir);
        }
    }

    public static void RecoverInterrupted()
    {
        foreach (string root in new[] { PathsConfig.SavesDir, PathsConfig.HiddenSavesDir })
        {
            string workDir = Path.Combine(root, WorkDirectoryName);
            if (!Directory.Exists(workDir))
                continue;

            foreach (string backupParent in Directory.GetDirectories(workDir, BackupPrefix + "*"))
            {
                foreach (string backupDir in Directory.GetDirectories(backupParent))
                {
                    string targetDir = PathsConfig.ResolveSafeChild(root, Path.GetFileName(backupDir));
                    if (!Directory.Exists(targetDir))
                        Directory.Move(backupDir, targetDir);
                }
                TryDeleteDirectory(backupParent);
            }

            foreach (string stageDir in Directory.GetDirectories(workDir, StagePrefix + "*"))
                TryDeleteDirectory(stageDir);
        }
    }

    public static void CopyDirectory(string source, string destination, string[]? excludedNames = null)
    {
        Directory.CreateDirectory(destination);
        foreach (string file in Directory.EnumerateFiles(source))
        {
            string name = Path.GetFileName(file);
            if (excludedNames?.Contains(name, StringComparer.OrdinalIgnoreCase) != true)
                File.Copy(file, Path.Combine(destination, name));
        }
        foreach (string child in Directory.EnumerateDirectories(source))
            CopyDirectory(child, Path.Combine(destination, Path.GetFileName(child)));
    }

    private static void TryDeleteDirectory(string path)
    {
        try
        {
            if (Directory.Exists(path))
                Directory.Delete(path, recursive: true);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            PathsConfig.AppendLauncherLog($"Could not clean up save restore path '{path}': {ex.Message}");
        }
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
