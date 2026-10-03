using System.IO.Compression;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

public sealed class ModItemDto
{
    [JsonProperty("uniqueId")] public string UniqueId { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("author")] public string Author { get; set; } = "Unknown";
    [JsonProperty("version")] public string Version { get; set; } = "0.0.0";
    [JsonProperty("description")] public string Description { get; set; } = string.Empty;
    [JsonProperty("folderPath")] public string FolderPath { get; set; } = string.Empty;
    [JsonProperty("enabled")] public bool Enabled { get; set; }
    [JsonProperty("hasConfig")] public bool HasConfig { get; set; }
    [JsonProperty("isContentPack")] public bool IsContentPack { get; set; }
    [JsonProperty("requiredDependencies")] public List<string> RequiredDependencies { get; set; } = new();
    [JsonProperty("missingDependencies")] public List<string> MissingDependencies { get; set; } = new();
    [JsonProperty("disabledDependencies")] public List<string> DisabledDependencies { get; set; } = new();
    [JsonProperty("isDuplicate")] public bool IsDuplicate { get; set; }
    [JsonProperty("broken")] public bool Broken { get; set; }
    [JsonProperty("brokenReason")] public string? BrokenReason { get; set; }
    [JsonProperty("updateKeys")] public List<string> UpdateKeys { get; set; } = new();
    [JsonProperty("url")] public string Url { get; set; } = string.Empty;
}

public sealed class ModScanResponseDto
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("mods")] public List<ModItemDto> Mods { get; set; } = new();
    [JsonProperty("duplicateIds")] public List<string> DuplicateIds { get; set; } = new();
    [JsonProperty("error")] public string? Error { get; set; }
}

public sealed class ConfigFieldDto
{
    [JsonProperty("key")] public string Key { get; set; } = string.Empty;
    [JsonProperty("type")] public string Type { get; set; } = "string"; // bool | number | string | json
    [JsonProperty("value")] public object? Value { get; set; }
}

public sealed class StructuredConfigDto
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("content")] public string Content { get; set; } = "{}";
    [JsonProperty("fields")] public List<ConfigFieldDto> Fields { get; set; } = new();
}

public static class ModService
{
    public static ModScanResponseDto ScanMods()
    {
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

            list.Sort((a, b) =>
            {
                int brokenCmp = b.Broken.CompareTo(a.Broken);
                if (brokenCmp != 0) return brokenCmp;
                int cmp = b.Enabled.CompareTo(a.Enabled);
                return cmp != 0 ? cmp : string.Compare(a.Name, b.Name, StringComparison.OrdinalIgnoreCase);
            });

            return new ModScanResponseDto { Ok = true, Mods = list, DuplicateIds = dups };
        }

        // Enrich Rust scan result with DisabledDependencies
        var rustDisabledIds = new HashSet<string>(
            parsed.Mods.Where(x => !x.Enabled && !x.Broken).Select(x => x.UniqueId),
            StringComparer.OrdinalIgnoreCase);
        foreach (var m in parsed.Mods.Where(x => x.Enabled))
        {
            m.DisabledDependencies = m.MissingDependencies.Where(dep => rustDisabledIds.Contains(dep)).ToList();
        }
        return parsed;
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

    private static ModItemDto ParseManifest(string dir, string manifestPath, bool enabled)
    {
        string folderName = Path.GetFileName(dir);
        try
        {
            var settings = new JsonLoadSettings { CommentHandling = CommentHandling.Ignore };
            var obj = JObject.Parse(File.ReadAllText(manifestPath), settings);
            string uniqueId = obj["UniqueID"]?.ToString() ?? obj["uniqueID"]?.ToString() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(uniqueId))
                throw new InvalidDataException("manifest.json 缺少 UniqueID 字段");

            var reqDeps = new List<string>();
            bool isContentPack = obj["ContentPackFor"] != null;
            string? cpId = obj["ContentPackFor"]?["UniqueID"]?.ToString();
            if (!string.IsNullOrWhiteSpace(cpId)) reqDeps.Add(cpId);

            if (obj["Dependencies"] is JArray deps)
            {
                foreach (var d in deps.OfType<JObject>())
                {
                    bool required = d["IsRequired"]?.Value<bool>() ?? true;
                    string? depId = d["UniqueID"]?.ToString();
                    if (required && !string.IsNullOrWhiteSpace(depId)) reqDeps.Add(depId);
                }
            }

            string version = "0.0.0";
            var verToken = obj["Version"];
            if (verToken?.Type == JTokenType.String)
                version = verToken.ToString();
            else if (verToken is JObject vo)
                version = $"{vo["MajorVersion"] ?? 0}.{vo["MinorVersion"] ?? 0}.{vo["PatchVersion"] ?? 0}";

            var updateKeys = new List<string>();
            if (obj["UpdateKeys"] is JArray ukArr)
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
                Name = obj["Name"]?.ToString() ?? folderName,
                Author = obj["Author"]?.ToString() ?? "Unknown",
                Version = version,
                Description = obj["Description"]?.ToString() ?? string.Empty,
                FolderPath = dir,
                Enabled = enabled,
                HasConfig = File.Exists(Path.Combine(dir, "config.json")),
                IsContentPack = isContentPack,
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
                Author = "未知",
                Version = "损坏",
                Description = $"manifest.json 解析失败：{ex.Message}",
                FolderPath = dir,
                Enabled = enabled,
                HasConfig = File.Exists(Path.Combine(dir, "config.json")),
                Broken = true,
                BrokenReason = ex.Message
            };
        }
    }

    private static string ResolveModUrl(List<string> updateKeys)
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

    public static void ToggleMod(string folderPath, bool enable)
    {
        EnsureInsideAllowedRoots(folderPath);
        if (!Directory.Exists(folderPath))
            throw new DirectoryNotFoundException("找不到目标模组目录");

        string targetRoot = enable ? PathsConfig.ModsDir : PathsConfig.DisabledModsDir;
        Directory.CreateDirectory(targetRoot);
        string baseName = Path.GetFileName(folderPath);
        string dest = Path.Combine(targetRoot, baseName);
        int suffix = 1;
        while (Directory.Exists(dest))
        {
            dest = Path.Combine(targetRoot, $"{baseName}_{suffix++}");
        }

        MoveDirectorySafe(folderPath, dest);
        PruneEmptyParent(Path.GetDirectoryName(folderPath));
    }

    public static bool EnableModByUniqueId(string uniqueId)
    {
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
        int deleted = 0;
        foreach (string rawPath in folderPaths.Distinct(StringComparer.Ordinal))
        {
            string full = Path.GetFullPath(rawPath);
            EnsureInsideAllowedRoots(full);
            if (!Directory.Exists(full)) continue;
            if (!File.Exists(Path.Combine(full, "manifest.json")))
                throw new InvalidOperationException($"拒绝删除不含 manifest.json 的目录: {full}");

            VerifyNoSymlinks(full);
            string? parent = Path.GetDirectoryName(full);
            Directory.Delete(full, recursive: true);
            PruneEmptyParent(parent);
            deleted++;
        }
        return deleted;
    }

    /// <summary>
    /// Atomic multi-mod archive installer using same-partition .staging directory for instant atomic moves.
    /// </summary>
    public static int InstallModArchive(string archiveFilePath)
    {
        PathsConfig.EnsureCoreDirectories();
        string stageDir = Path.Combine(PathsConfig.StagingDir, $"mod-stage-{Guid.NewGuid():N}");
        Directory.CreateDirectory(stageDir);

        try
        {
            if (!NativeCoreInterop.TryExtractArchive(archiveFilePath, stageDir, out _, out _))
            {
                using var zip = ZipFile.OpenRead(archiveFilePath);
                foreach (var entry in zip.Entries)
                {
                    if (string.IsNullOrEmpty(entry.Name)) continue;
                    string dest = PathsConfig.ResolveSafeChild(stageDir, entry.FullName);
                    string? parent = Path.GetDirectoryName(dest);
                    if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                    entry.ExtractToFile(dest, overwrite: true);
                }
            }

            var stagedMods = new List<ModItemDto>();
            ScanRoot(stageDir, enabled: true, stagedMods);
            var validMods = stagedMods.Where(m => !m.Broken).ToList();
            if (validMods.Count == 0)
            {
                string reason = stagedMods.FirstOrDefault()?.BrokenReason ?? "未找到任何有效 manifest.json";
                throw new InvalidOperationException($"无法安装模组压缩包：{reason}");
            }

            var existingById = ScanMods().Mods
                .Where(m => m.Enabled && !m.Broken)
                .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
                .ToDictionary(g => g.Key, g => g.First().FolderPath, StringComparer.OrdinalIgnoreCase);

            int installed = 0;
            foreach (var mod in validMods)
            {
                string targetDir;
                string? backupDir = null;
                if (existingById.TryGetValue(mod.UniqueId, out string? existingPath) && Directory.Exists(existingPath))
                {
                    targetDir = existingPath;
                    backupDir = existingPath + $".backup-{Guid.NewGuid():N}";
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

                try
                {
                    // Same-partition staging makes MoveDirectorySafe O(1) atomic rename
                    MoveDirectorySafe(mod.FolderPath, targetDir);
                    if (backupDir != null && Directory.Exists(backupDir))
                        Directory.Delete(backupDir, recursive: true);
                    installed++;
                }
                catch
                {
                    if (Directory.Exists(targetDir)) Directory.Delete(targetDir, recursive: true);
                    if (backupDir != null && Directory.Exists(backupDir))
                        Directory.Move(backupDir, targetDir);
                    throw;
                }
            }

            return installed;
        }
        finally
        {
            try { if (Directory.Exists(stageDir)) Directory.Delete(stageDir, recursive: true); } catch { }
        }
    }

    public static string BackupMod(string folderPath)
    {
        EnsureInsideAllowedRoots(folderPath);
        if (!Directory.Exists(folderPath))
            throw new DirectoryNotFoundException("找不到要备份的模组目录");

        string folderName = Path.GetFileName(folderPath);
        string manifestPath = Path.Combine(folderPath, "manifest.json");
        var info = File.Exists(manifestPath) ? ParseManifest(folderPath, manifestPath, true) : null;
        string uniqueId = info?.UniqueId ?? folderName;
        string safeName = SanitizeFolderName(info?.Name ?? folderName);

        Directory.CreateDirectory(PathsConfig.BackupsDir);
        string zipName = $"mod_{safeName}_{DateTime.Now:yyyyMMdd_HHmmss}.zip";
        string zipPath = Path.Combine(PathsConfig.BackupsDir, zipName);

        using var archive = ZipFile.Open(zipPath, ZipArchiveMode.Create);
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
        using (var sw = new StreamWriter(metaEntry.Open()))
            sw.Write(JsonConvert.SerializeObject(meta, Formatting.Indented));

        foreach (string file in Directory.EnumerateFiles(folderPath, "*", SearchOption.AllDirectories))
        {
            string rel = Path.GetRelativePath(folderPath, file).Replace('\\', '/');
            archive.CreateEntryFromFile(file, $"{folderName}/{rel}", CompressionLevel.Optimal);
        }

        return zipName;
    }

    public static int RestoreModBackup(string backupFileName)
    {
        string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, backupFileName);
        if (!File.Exists(zipPath))
            throw new FileNotFoundException($"找不到备份文件: {backupFileName}");

        var meta = SaveService.ReadBackupMetadata(zipPath);
        if (meta != null && !string.Equals(meta.Type, "mod", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException($"该备份类型为 '{meta.Type}'，不能作为模组恢复");

        return InstallModArchive(zipPath);
    }

    public static string ReadModConfig(string folderPath)
    {
        EnsureInsideAllowedRoots(folderPath);
        string cfg = Path.Combine(folderPath, "config.json");
        if (!File.Exists(cfg)) throw new FileNotFoundException("该模组暂无 config.json");
        return File.ReadAllText(cfg);
    }

    public static StructuredConfigDto ReadModConfigStructured(string folderPath)
    {
        string raw = ReadModConfig(folderPath);
        var fields = new List<ConfigFieldDto>();
        try
        {
            var token = JToken.Parse(raw);
            if (token is JObject obj)
            {
                foreach (var prop in obj.Properties())
                {
                    string type;
                    object? val;
                    switch (prop.Value.Type)
                    {
                        case JTokenType.Boolean:
                            type = "bool";
                            val = prop.Value.Value<bool>();
                            break;
                        case JTokenType.Integer:
                            type = "number";
                            val = prop.Value.Value<long>();
                            break;
                        case JTokenType.Float:
                            type = "number";
                            val = prop.Value.Value<double>();
                            break;
                        case JTokenType.String:
                            type = "string";
                            val = prop.Value.Value<string>();
                            break;
                        default:
                            type = "json";
                            val = prop.Value.ToString(Formatting.None);
                            break;
                    }
                    fields.Add(new ConfigFieldDto { Key = prop.Name, Type = type, Value = val });
                }
            }
        }
        catch
        {
            // Fall back to raw JSON editing only
        }

        return new StructuredConfigDto { Ok = true, Content = raw, Fields = fields };
    }

    public static void WriteModConfig(string folderPath, string jsonContent)
    {
        EnsureInsideAllowedRoots(folderPath);
        JToken.Parse(jsonContent); // Validate JSON before committing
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
            throw new UnauthorizedAccessException($"拒绝访问越权目录: {full}");
        }
    }

    private static void VerifyNoSymlinks(string dirPath)
    {
        var info = new DirectoryInfo(dirPath);
        if (info.Attributes.HasFlag(FileAttributes.ReparsePoint))
            throw new UnauthorizedAccessException("拒绝删除符号链接目录");

        foreach (string entry in Directory.EnumerateFileSystemEntries(dirPath, "*", SearchOption.AllDirectories))
        {
            if (File.GetAttributes(entry).HasFlag(FileAttributes.ReparsePoint))
                throw new UnauthorizedAccessException($"检测到符号链接，已中止删除: {entry}");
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

    private static void MoveDirectorySafe(string src, string dst)
    {
        try
        {
            Directory.Move(src, dst);
        }
        catch (IOException)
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
