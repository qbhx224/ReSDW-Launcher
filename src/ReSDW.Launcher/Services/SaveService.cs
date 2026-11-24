using System.IO.Compression;
using System.Xml.Linq;
using Newtonsoft.Json;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

public sealed class SaveItemDto
{
    [JsonProperty("folderName")] public string FolderName { get; set; } = string.Empty;
    [JsonProperty("farmName")] public string FarmName { get; set; } = string.Empty;
    [JsonProperty("playerName")] public string PlayerName { get; set; } = string.Empty;
    [JsonProperty("money")] public long Money { get; set; }
    [JsonProperty("season")] public string Season { get; set; } = "spring";
    [JsonProperty("day")] public int Day { get; set; } = 1;
    [JsonProperty("year")] public int Year { get; set; } = 1;
    [JsonProperty("lastModified")] public string LastModified { get; set; } = string.Empty;
    [JsonProperty("sizeBytes")] public long SizeBytes { get; set; }
    [JsonProperty("quickSave")] public QuickSaveSnapshotDto? QuickSave { get; set; }
    [JsonProperty("hasMorningBackup")] public bool HasMorningBackup { get; set; }
    [JsonProperty("morningBackupTime")] public string MorningBackupTime { get; set; } = string.Empty;
}

public sealed class BackupMetadataDto
{
    [JsonProperty("type")] public string Type { get; set; } = "save"; // save | mod
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("uniqueId")] public string UniqueId { get; set; } = string.Empty;
    [JsonProperty("folderName")] public string FolderName { get; set; } = string.Empty;
    [JsonProperty("gameVersion")] public string GameVersion { get; set; } = string.Empty;
    [JsonProperty("createdAt")] public string CreatedAt { get; set; } = string.Empty;
}

public sealed class BackupListItemDto
{
    [JsonProperty("fileName")] public string FileName { get; set; } = string.Empty;
    [JsonProperty("type")] public string Type { get; set; } = "save";
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("folderName")] public string FolderName { get; set; } = string.Empty;
    [JsonProperty("gameVersion")] public string GameVersion { get; set; } = string.Empty;
    [JsonProperty("createdAt")] public string CreatedAt { get; set; } = string.Empty;
    [JsonProperty("sizeBytes")] public long SizeBytes { get; set; }
    [JsonProperty("verified")] public bool Verified { get; set; }
}

public static class SaveService
{
    public static List<SaveItemDto> ListSaves()
    {
        PathsConfig.EnsureCoreDirectories();
        var results = new List<SaveItemDto>();
        if (!Directory.Exists(PathsConfig.SavesDir)) return results;

        foreach (string dir in Directory.EnumerateDirectories(PathsConfig.SavesDir))
        {
            string infoFile = Path.Combine(dir, "SaveGameInfo");
            if (!File.Exists(infoFile)) continue;

            var dto = new SaveItemDto
            {
                FolderName = Path.GetFileName(dir),
                LastModified = Directory.GetLastWriteTime(dir).ToString("yyyy-MM-dd HH:mm"),
                SizeBytes = AtomicFile.ComputeDirectorySize(dir)
            };

            try
            {
                var doc = XDocument.Load(infoFile);
                dto.PlayerName = doc.Root?.Element("name")?.Value ?? dto.FolderName;
                dto.FarmName = doc.Root?.Element("farmName")?.Value ?? dto.FolderName;
                long.TryParse(doc.Root?.Element("money")?.Value, out long money);
                dto.Money = money;
                dto.Season = doc.Root?.Element("seasonForSaveGame")?.Value ?? "spring";
                int.TryParse(doc.Root?.Element("dayOfMonthForSaveGame")?.Value, out int day);
                int.TryParse(doc.Root?.Element("yearForSaveGame")?.Value, out int year);
                dto.Day = day > 0 ? day : 1;
                dto.Year = year > 0 ? year : 1;
            }
            catch
            {
                dto.FarmName = dto.FolderName;
            }

            if (PluginConfigService.IsSaveBackupPluginInstalled())
            {
                dto.QuickSave = PluginConfigService.ReadQuickSaveSnapshot(dto.FolderName);
                var (hasMorning, morningTime) = PluginConfigService.CheckMorningRollingBackup(dto.FolderName);
                dto.HasMorningBackup = hasMorning;
                dto.MorningBackupTime = morningTime;
            }

            results.Add(dto);
        }

        return results.OrderByDescending(x => x.LastModified).ToList();
    }

    public static string BackupSave(string folderName)
    {
        string saveDir = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, folderName);
        if (!Directory.Exists(saveDir))
            throw new DirectoryNotFoundException($"存档目录不存在: {folderName}");

        string farmName = folderName;
        string infoFile = Path.Combine(saveDir, "SaveGameInfo");
        if (File.Exists(infoFile))
        {
            try
            {
                farmName = XDocument.Load(infoFile).Root?.Element("farmName")?.Value ?? folderName;
            }
            catch { }
        }

        Directory.CreateDirectory(PathsConfig.BackupsDir);
        string zipName = $"save_{folderName}_{DateTime.Now:yyyyMMdd_HHmmss}.zip";
        string zipPath = Path.Combine(PathsConfig.BackupsDir, zipName);

        using var archive = ZipFile.Open(zipPath, ZipArchiveMode.Create);
        var meta = new BackupMetadataDto
        {
            Type = "save",
            Name = farmName,
            FolderName = folderName,
            GameVersion = StardewApkTool.CurrentVersionString,
            CreatedAt = DateTime.UtcNow.ToString("O")
        };
        var metaEntry = archive.CreateEntry("resdw-backup.json", CompressionLevel.Optimal);
        using (var sw = new StreamWriter(metaEntry.Open()))
            sw.Write(JsonConvert.SerializeObject(meta, Formatting.Indented));

        foreach (string file in Directory.EnumerateFiles(saveDir, "*", SearchOption.AllDirectories))
        {
            string rel = Path.GetRelativePath(saveDir, file).Replace('\\', '/');
            archive.CreateEntryFromFile(file, $"{folderName}/{rel}", CompressionLevel.Optimal);
        }

        return zipName;
    }

    /// <summary>
    /// Exports a clean PC/Mobile-compatible save archive (containing {folderName}/...)
    /// into app cache for secure FileProvider sharing.
    /// </summary>
    public static (string zipPath, string fileName) ExportSaveForShare(string folderName)
    {
        string saveDir = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, folderName);
        if (!Directory.Exists(saveDir))
            throw new DirectoryNotFoundException($"存档目录不存在: {folderName}");

        string farmName = folderName;
        int year = 0, day = 0;
        string season = string.Empty;
        string infoFile = Path.Combine(saveDir, "SaveGameInfo");
        if (File.Exists(infoFile))
        {
            try
            {
                var doc = XDocument.Load(infoFile);
                farmName = doc.Root?.Element("farmName")?.Value ?? folderName;
                int.TryParse(doc.Root?.Element("yearForSaveGame")?.Value, out year);
                int.TryParse(doc.Root?.Element("dayOfMonthForSaveGame")?.Value, out day);
                season = doc.Root?.Element("seasonForSaveGame")?.Value ?? string.Empty;
            }
            catch { }
        }

        string safeFarm = SanitizeFileName(farmName);
        string dateSuffix = year > 0 && day > 0 && !string.IsNullOrEmpty(season)
            ? $"_Y{year}_{season}{day}"
            : $"_{DateTime.Now:yyyyMMdd_HHmm}";
        string fileName = $"{safeFarm}{dateSuffix}.zip";

        string exportDir = Path.Combine(Android.App.Application.Context.CacheDir!.AbsolutePath, "share_exports");
        Directory.CreateDirectory(exportDir);

        // Prune stale export zips older than 1 hour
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
            foreach (string file in Directory.EnumerateFiles(saveDir, "*", SearchOption.AllDirectories))
            {
                string rel = Path.GetRelativePath(saveDir, file).Replace('\\', '/');
                archive.CreateEntryFromFile(file, $"{folderName}/{rel}", CompressionLevel.Optimal);
            }
        }

        return (zipPath, fileName);
    }

    private static string SanitizeFileName(string raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "StardewSave";
        var invalid = Path.GetInvalidFileNameChars();
        var cleaned = new string(raw.Trim().Select(c => invalid.Contains(c) || c == '/' || c == '\\' ? '_' : c).ToArray());
        return string.IsNullOrWhiteSpace(cleaned) ? "StardewSave" : cleaned;
    }

    public static BackupMetadataDto? ReadBackupMetadata(string zipPath)
    {
        try
        {
            using var zip = ZipFile.OpenRead(zipPath);
            var entry = zip.GetEntry("resdw-backup.json");
            if (entry == null) return null;
            using var sr = new StreamReader(entry.Open());
            return JsonConvert.DeserializeObject<BackupMetadataDto>(sr.ReadToEnd());
        }
        catch
        {
            return null;
        }
    }

    public static List<BackupListItemDto> ListBackups()
    {
        PathsConfig.EnsureCoreDirectories();
        var list = new List<BackupListItemDto>();
        if (!Directory.Exists(PathsConfig.BackupsDir)) return list;

        foreach (string file in Directory.EnumerateFiles(PathsConfig.BackupsDir, "*.zip"))
        {
            var fi = new FileInfo(file);
            var meta = ReadBackupMetadata(file);
            string inferredType = meta?.Type
                ?? (fi.Name.StartsWith("mod_", StringComparison.OrdinalIgnoreCase) ? "mod" : "save");
            list.Add(new BackupListItemDto
            {
                FileName = fi.Name,
                Type = inferredType,
                Name = meta?.Name ?? Path.GetFileNameWithoutExtension(fi.Name),
                FolderName = meta?.FolderName ?? string.Empty,
                GameVersion = meta?.GameVersion ?? string.Empty,
                CreatedAt = meta?.CreatedAt ?? fi.LastWriteTimeUtc.ToString("O"),
                SizeBytes = fi.Length,
                Verified = meta != null
            });
        }

        return list.OrderByDescending(x => x.CreatedAt).ToList();
    }

    public static int RestoreSaveBackup(string backupFileName)
    {
        string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, backupFileName);
        if (!File.Exists(zipPath))
            throw new FileNotFoundException($"找不到备份文件: {backupFileName}");

        var meta = ReadBackupMetadata(zipPath);
        if (meta != null && !string.Equals(meta.Type, "save", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException($"该备份类型为 '{meta.Type}'，不能作为存档恢复");

        // Explicit restore allows overwriting target save cleanly via staging + backup rollback
        return ImportSaveZipInternal(zipPath, overwriteExisting: true).imported;
    }

    /// <summary>
    /// Safe non-overwriting save import: never clobbers existing player save files.
    /// </summary>
    public static (int imported, int skipped) ImportSaveZip(string zipPath, bool overwriteExisting = false)
    {
        return ImportSaveZipInternal(zipPath, overwriteExisting);
    }

    private static (int imported, int skipped) ImportSaveZipInternal(string zipPath, bool overwriteExisting)
    {
        PathsConfig.EnsureCoreDirectories();
        int imported = 0;
        int skipped = 0;

        using var zip = ZipFile.OpenRead(zipPath);
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (rel.Equals("resdw-backup.json", StringComparison.OrdinalIgnoreCase)) continue;
            if (rel.StartsWith("Saves/", StringComparison.OrdinalIgnoreCase))
                rel = rel.Substring("Saves/".Length);
            if (string.IsNullOrWhiteSpace(rel)) continue;

            string dest = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, rel);
            if (!overwriteExisting && File.Exists(dest))
            {
                if (entry.Name.Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase))
                    skipped++;
                continue;
            }

            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
            entry.ExtractToFile(dest, overwrite: overwriteExisting);
            if (entry.Name.Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase))
                imported++;
        }

        // Remove stale EMERGENCY_SAVE to avoid crash loop on imported/restored saves
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.SavesDir, "EMERGENCY_SAVE"));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.HiddenSavesDir, "EMERGENCY_SAVE"));
        return (imported, skipped);
    }

    public static void DeleteSave(string folderName)
    {
        if (string.IsNullOrWhiteSpace(folderName))
            throw new ArgumentException("无效的存档名称");
        string saveDir = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, folderName);
        if (!Directory.Exists(saveDir))
            throw new DirectoryNotFoundException($"存档目录不存在: {folderName}");
        if (!File.Exists(Path.Combine(saveDir, "SaveGameInfo")))
            throw new InvalidOperationException($"拒绝删除不含 SaveGameInfo 的目录: {folderName}");

        Directory.Delete(saveDir, recursive: true);
    }

    public static void DeleteBackup(string backupFileName)
    {
        if (string.IsNullOrWhiteSpace(backupFileName))
            throw new ArgumentException("无效的备份文件名");
        string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, backupFileName);
        if (!File.Exists(zipPath))
            throw new FileNotFoundException($"找不到备份文件: {backupFileName}");
        File.Delete(zipPath);
    }
}
