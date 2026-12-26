using System.Collections.Concurrent;
using System.IO.Compression;
using System.Xml.Linq;
using Newtonsoft.Json;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed record SaveItemDto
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
    private sealed record CachedSave(DateTime DirectoryTime, DateTime InfoTime, long InfoLength, SaveItemDto Metadata);
    private static readonly ConcurrentDictionary<string, CachedSave> MetadataCache = new();

    internal static void InvalidateMetadataCache(string saveDir) => MetadataCache.TryRemove(saveDir, out _);

    public static string ResolveExistingSaveDir(string folderName)
    {
        string primary = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, folderName);
        if (Directory.Exists(primary)) return primary;
        string hidden = PathsConfig.ResolveSafeChild(PathsConfig.HiddenSavesDir, folderName);
        if (Directory.Exists(hidden)) return hidden;
        throw new DirectoryNotFoundException(HostStrings.Format("save.noFolder", folderName));
    }

    public static List<SaveItemDto> ListSaves()
    {
        PathsConfig.EnsureCoreDirectories();
        var backupDirs = PluginConfigService.TryGetSaveBackupDirs();
        var results = new List<SaveItemDto>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (string root in new[] { PathsConfig.SavesDir, PathsConfig.HiddenSavesDir })
        {
            if (!Directory.Exists(root)) continue;
            foreach (string dir in Directory.EnumerateDirectories(root))
            {
                string folderName = Path.GetFileName(dir);
                if (!seen.Add(folderName)) continue;
                var info = new FileInfo(Path.Combine(dir, "SaveGameInfo"));
                if (!info.Exists) continue;
                var dto = ReadSaveMetadata(dir, folderName, info);

                if (backupDirs is { } backup)
                {
                    dto.QuickSave = PluginConfigService.ReadQuickSaveSnapshot(backup.QuickSavesDir, dto.FolderName);
                    var (hasMorning, morningTime) = PluginConfigService.CheckMorningRollingBackup(backup.RollingBackupsDir, dto.FolderName);
                    dto.HasMorningBackup = hasMorning;
                    dto.MorningBackupTime = morningTime;
                }

                results.Add(dto);
            }
        }

        return results.OrderByDescending(x => x.LastModified).ToList();
    }

    private static SaveItemDto ReadSaveMetadata(string dir, string folderName, FileInfo info)
    {
        var dirTime = Directory.GetLastWriteTimeUtc(dir);
        var infoTime = info.LastWriteTimeUtc;
        long infoLength = info.Length;
        if (MetadataCache.TryGetValue(dir, out var cached) && cached.DirectoryTime == dirTime &&
            cached.InfoTime == infoTime && cached.InfoLength == infoLength)
            return cached.Metadata with { };

        var dto = new SaveItemDto
        {
            FolderName = folderName,
            LastModified = dirTime.ToLocalTime().ToString("yyyy-MM-dd HH:mm"),
            SizeBytes = AtomicFile.ComputeDirectorySize(dir)
        };
        try
        {
            var doc = XDocument.Load(info.FullName);
            dto.PlayerName = doc.Root?.Element("name")?.Value ?? dto.FolderName;
            dto.FarmName = doc.Root?.Element("farmName")?.Value ?? dto.FolderName;
            long.TryParse(doc.Root?.Element("money")?.Value, out long money);
            dto.Money = money;
            dto.Season = NormalizeSeason(
                doc.Root?.Element("seasonForSaveGame")?.Value,
                doc.Root?.Element("dateStringForSaveGame")?.Value);
            int.TryParse(doc.Root?.Element("dayOfMonthForSaveGame")?.Value, out int day);
            int.TryParse(doc.Root?.Element("yearForSaveGame")?.Value, out int year);
            dto.Day = day > 0 ? day : 1;
            dto.Year = year > 0 ? year : 1;
            MetadataCache[dir] = new CachedSave(dirTime, infoTime, infoLength, dto with { });
        }
        catch
        {
            dto.FarmName = dto.FolderName;
        }
        return dto;
    }

    public static string BackupSave(string folderName)
    {
        string saveDir = ResolveExistingSaveDir(folderName);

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
        string tempZipPath = Path.Combine(PathsConfig.BackupsDir, $".{zipName}.{Guid.NewGuid():N}.tmp");

        try
        {
            using (var archive = ZipFile.Open(tempZipPath, ZipArchiveMode.Create))
            {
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
            }

            VerifyBackupZip(tempZipPath, saveFolderName: folderName);
            File.Move(tempZipPath, zipPath, overwrite: true);
            return zipName;
        }
        catch
        {
            AtomicFile.TryDeleteFile(tempZipPath);
            throw;
        }
    }

    internal static void VerifyBackupZip(string zipPath, string? saveFolderName = null)
    {
        using var zip = ZipFile.OpenRead(zipPath);
        var meta = zip.GetEntry("resdw-backup.json");
        if (meta is null || meta.Length == 0)
            throw new InvalidDataException(HostStrings.Get("save.metadata"));

        if (!string.IsNullOrWhiteSpace(saveFolderName))
        {
            var infoEntry = zip.GetEntry($"{saveFolderName}/SaveGameInfo");
            var mainEntry = zip.GetEntry($"{saveFolderName}/{saveFolderName}");
            if (infoEntry is null || infoEntry.Length == 0 || mainEntry is null || mainEntry.Length == 0)
                throw new InvalidDataException(HostStrings.Format("save.incomplete", saveFolderName));
        }
    }

    /// <summary>
    /// Exports a clean PC/Mobile-compatible save archive (containing {folderName}/...)
    /// into app cache for secure FileProvider sharing.
    /// </summary>
    public static (string zipPath, string fileName) ExportSaveForShare(string folderName)
    {
        string saveDir = ResolveExistingSaveDir(folderName);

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
                season = NormalizeSeason(
                    doc.Root?.Element("seasonForSaveGame")?.Value,
                    doc.Root?.Element("dateStringForSaveGame")?.Value);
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

    /// <summary>
    /// Stardew Valley SaveGameInfo stores seasonForSaveGame as an integer (0=spring, 1=summer, 2=fall, 3=winter),
    /// while some mod/save formats use string names ("spring", "summer", "fall", "winter").
    /// </summary>
    private static string NormalizeSeason(string? raw, string? dateStringFallback = null)
    {
        if (!string.IsNullOrWhiteSpace(raw))
        {
            return raw.Trim().ToLowerInvariant() switch
            {
                "0" or "spring" => "spring",
                "1" or "summer" => "summer",
                "2" or "fall" or "autumn" => "fall",
                "3" or "winter" => "winter",
                _ => "spring"
            };
        }
        if (!string.IsNullOrWhiteSpace(dateStringFallback))
        {
            string d = dateStringFallback.ToLowerInvariant();
            if (d.Contains("summer") || d.Contains("夏")) return "summer";
            if (d.Contains("fall") || d.Contains("autumn") || d.Contains("秋")) return "fall";
            if (d.Contains("winter") || d.Contains("冬")) return "winter";
        }
        return "spring";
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
            throw new FileNotFoundException(HostStrings.Format("save.backupMissing", backupFileName));

        var meta = ReadBackupMetadata(zipPath);
        if (meta != null && !string.Equals(meta.Type, "save", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException(HostStrings.Format("save.wrongType", meta.Type));

        // Explicit restore allows overwriting target save cleanly via staging + backup rollback
        return ImportSaveZipInternal(zipPath, overwriteExisting: true).imported;
    }

    /// <summary>
    /// Safe non-overwriting save import: never clobbers existing player save files.
    /// </summary>
    public static (int imported, int skipped) ImportSaveZip(
        string zipPath,
        bool overwriteExisting = false,
        Action<string, int, int, int>? onProgress = null)
    {
        var (imported, skipped, _) = ImportSaveZipInternal(zipPath, overwriteExisting, onProgress);
        return (imported, skipped);
    }

    public static (int imported, int skipped, List<string> invalidSaves) ImportSaveZipDetailed(
        string zipPath,
        bool overwriteExisting = false,
        Action<string, int, int, int>? onProgress = null)
    {
        return ImportSaveZipInternal(zipPath, overwriteExisting, onProgress);
    }

    private static (int imported, int skipped, List<string> invalidSaves) ImportSaveZipInternal(
        string zipPath,
        bool overwriteExisting,
        Action<string, int, int, int>? onProgress = null)
    {
        PathsConfig.EnsureCoreDirectories(force: true);
        string stageDir = Path.Combine(PathsConfig.StagingDir, $"save-stage-{Guid.NewGuid():N}");
        Directory.CreateDirectory(stageDir);

        try
        {
            // Support .zip, .7z, and .rar archives cleanly via staging extraction
            onProgress?.Invoke(HostStrings.Get("save.extracting"), 30, 0, 0);
            ArchiveExtractor.ExtractSafe(
                zipPath,
                stageDir,
                rel => rel.Equals("resdw-backup.json", StringComparison.OrdinalIgnoreCase),
                onProgress: (done, total) =>
                {
                    int pct = total > 0 ? 30 + (int)Math.Round(done * 58.0 / total) : 55;
                    string msg = total > 0
                        ? HostStrings.Format("save.progress", done, total)
                        : HostStrings.Format("save.extracted", done);
                    onProgress?.Invoke(msg, Math.Clamp(pct, 30, 88), done, total);
                });
            onProgress?.Invoke(HostStrings.Get("save.writing"), 92, 0, 0);

            // Recursively locate every actual save folder (containing SaveGameInfo),
            // stripping any number of outer wrapper directories (e.g. "好友存档/FarmA_123/SaveGameInfo")
            var saveDirs = new List<string>();
            FindSaveDirectoriesRecursive(stageDir, saveDirs);

            using var restoreLock = SmapiCoreManager.LockSaveRestore();
            SaveRestoreTransaction.RecoverInterrupted();

            int imported = 0;
            int skipped = 0;
            var invalidSaves = new List<string>();
            var importedFolders = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            foreach (string srcDir in saveDirs)
            {
                string folderName = ResolveSaveFolderName(srcDir, stageDir);
                if (string.IsNullOrWhiteSpace(folderName)) continue;

                var infoFile = new FileInfo(Path.Combine(srcDir, "SaveGameInfo"));
                var mainFile = new FileInfo(Path.Combine(srcDir, folderName));
                if (!infoFile.Exists || infoFile.Length == 0 || !mainFile.Exists || mainFile.Length == 0)
                {
                    invalidSaves.Add(folderName);
                    PathsConfig.AppendLauncherLog($"Skipped incomplete save '{folderName}': missing SaveGameInfo or main save file.");
                    continue;
                }

                string destPrimary = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, folderName);
                string destHidden = PathsConfig.ResolveSafeChild(PathsConfig.HiddenSavesDir, folderName);
                bool primaryExists = Directory.Exists(destPrimary);
                bool hiddenExists = Directory.Exists(destHidden);
                bool alreadyExists = primaryExists || hiddenExists;

                if (!overwriteExisting && alreadyExists)
                {
                    skipped++;
                    continue;
                }

                if (primaryExists && hiddenExists)
                    throw new InvalidOperationException(HostStrings.Format("save.duplicate", folderName));

                string targetDir = hiddenExists && !primaryExists
                    ? destHidden
                    : destPrimary;

                SaveRestoreTransaction.Install(targetDir, stagedDir =>
                {
                    MoveOrCopyDirectory(srcDir, stagedDir);
                    SaveRestoreTransaction.ValidateSaveFiles(stagedDir, folderName);
                });
                MetadataCache.TryRemove(targetDir, out _);
                imported++;
                importedFolders.Add(folderName);
            }

            if (imported == 0 && skipped == 0 && invalidSaves.Count > 0)
                throw new InvalidDataException(HostStrings.Format("save.cannotImport", string.Join(HostStrings.Get("import.separator"), invalidSaves)));

            if (importedFolders.Count > 0)
                ModProfileService.MarkSavesAsKnown(importedFolders);

            // Remove stale EMERGENCY_SAVE to avoid crash loop on imported/restored saves
            AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.SavesDir, "EMERGENCY_SAVE"));
            AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.HiddenSavesDir, "EMERGENCY_SAVE"));
            return (imported, skipped, invalidSaves);
        }
        finally
        {
            try { if (Directory.Exists(stageDir)) Directory.Delete(stageDir, recursive: true); } catch { }
        }
    }

    private static void FindSaveDirectoriesRecursive(string rootDir, List<string> output)
    {
        if (!Directory.Exists(rootDir)) return;
        string infoFile = Path.Combine(rootDir, "SaveGameInfo");
        if (File.Exists(infoFile))
        {
            output.Add(rootDir);
            return;
        }
        foreach (string child in Directory.EnumerateDirectories(rootDir))
        {
            string name = Path.GetFileName(child);
            if (name.StartsWith('.') || name.Equals("__MACOSX", StringComparison.OrdinalIgnoreCase))
                continue;
            FindSaveDirectoriesRecursive(child, output);
        }
    }

    private static string ResolveSaveFolderName(string srcDir, string stageRoot)
    {
        string srcFull = Path.GetFullPath(srcDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        string stageFull = Path.GetFullPath(stageRoot).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);

        string? dirCandidate = null;
        if (!string.Equals(srcFull, stageFull, StringComparison.OrdinalIgnoreCase))
        {
            string candidate = Path.GetFileName(srcFull);
            if (!string.IsNullOrWhiteSpace(candidate) &&
                !candidate.Equals("Saves", StringComparison.OrdinalIgnoreCase))
            {
                dirCandidate = candidate;
                if (File.Exists(Path.Combine(srcDir, candidate)))
                    return candidate;
            }
        }

        // Fallback when SaveGameInfo was zipped flat OR wrapped in a renamed/timestamped backup folder
        // (e.g. "FarmName_123456789_Manual_20261219_212154/FarmName_123456789"):
        // locate the largest companion main save file matching "*_<digits>".
        string? bestMainFile = null;
        long bestMainLength = -1;
        foreach (string file in Directory.EnumerateFiles(srcDir))
        {
            string fn = Path.GetFileName(file);
            if (fn.Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase) ||
                fn.Equals("resdw-backup.json", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith("_old", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith(".json", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith(".txt", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith(".log", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith(".bak", StringComparison.OrdinalIgnoreCase) ||
                fn.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                continue;
            if (fn.Contains('_') && char.IsDigit(fn[^1]))
            {
                long len = new FileInfo(file).Length;
                if (len > bestMainLength)
                {
                    bestMainLength = len;
                    bestMainFile = fn;
                }
            }
        }
        if (!string.IsNullOrEmpty(bestMainFile))
            return bestMainFile;

        if (!string.IsNullOrEmpty(dirCandidate))
            return dirCandidate;

        // Last resort: infer from SaveGameInfo XML
        try
        {
            var doc = XDocument.Load(Path.Combine(srcDir, "SaveGameInfo"));
            string farm = SanitizeFileName(doc.Root?.Element("farmName")?.Value ?? "ImportedFarm");
            string uid = doc.Root?.Element("uniqueIDForThisGame")?.Value ?? DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();
            return $"{farm}_{uid}";
        }
        catch
        {
            return $"ImportedSave_{DateTime.Now:yyyyMMddHHmmss}";
        }
    }

    private static void MoveOrCopyDirectory(string src, string dst)
    {
        string? parent = Path.GetDirectoryName(dst);
        if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
        try
        {
            Directory.Move(src, dst);
        }
        catch (IOException)
        {
            Directory.CreateDirectory(dst);
            foreach (string file in Directory.EnumerateFiles(src, "*", SearchOption.AllDirectories))
            {
                string rel = Path.GetRelativePath(src, file);
                string targetFile = Path.Combine(dst, rel);
                string? targetParent = Path.GetDirectoryName(targetFile);
                if (!string.IsNullOrEmpty(targetParent)) Directory.CreateDirectory(targetParent);
                File.Copy(file, targetFile, overwrite: true);
            }
        }
    }

    public static void DeleteSave(string folderName)
    {
        if (string.IsNullOrWhiteSpace(folderName))
            throw new ArgumentException(HostStrings.Get("save.invalidName"));
        string saveDir = ResolveExistingSaveDir(folderName);
        if (!File.Exists(Path.Combine(saveDir, "SaveGameInfo")))
            throw new InvalidOperationException(HostStrings.Format("save.unsafeDelete", folderName));

        Directory.Delete(saveDir, recursive: true);
        ModProfileService.RemoveSaveTracking(folderName);
    }

    public static void DeleteBackup(string backupFileName)
    {
        if (string.IsNullOrWhiteSpace(backupFileName))
            throw new ArgumentException(HostStrings.Get("save.invalidBackup"));
        string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, backupFileName);
        if (!File.Exists(zipPath))
            throw new FileNotFoundException(HostStrings.Format("save.backupMissing", backupFileName));
        File.Delete(zipPath);
    }
}
