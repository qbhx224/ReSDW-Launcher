using System.Collections.Concurrent;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class TranslationMatchCandidate
{
    [JsonProperty("uniqueId")] public string UniqueId { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("displayName")] public string DisplayName { get; set; } = string.Empty;
    [JsonProperty("folderPath")] public string FolderPath { get; set; } = string.Empty;
    [JsonProperty("score")] public double Score { get; set; }
    [JsonProperty("keyScore")] public double KeyScore { get; set; }
    [JsonProperty("nameScore")] public double NameScore { get; set; }
    [JsonProperty("reason")] public string Reason { get; set; } = string.Empty;
}

public sealed class TranslationApplyResult
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("targetUniqueId")] public string TargetUniqueId { get; set; } = string.Empty;
    [JsonProperty("targetName")] public string TargetName { get; set; } = string.Empty;
    [JsonProperty("fileCount")] public int FileCount { get; set; }
}

public sealed class PendingTranslationPromptDto
{
    [JsonProperty("pendingId")] public string PendingId { get; set; } = string.Empty;
    [JsonProperty("sourceName")] public string SourceName { get; set; } = string.Empty;
    [JsonProperty("fileCount")] public int FileCount { get; set; }
    [JsonProperty("candidates")] public List<TranslationMatchCandidate> Candidates { get; set; } = new();
}

public sealed class StagedTranslationPackage : IDisposable
{
    public string StagingRoot { get; init; } = string.Empty;
    public string OverlayRoot { get; init; } = string.Empty;
    public string SourceName { get; init; } = string.Empty;
    public string? DeclaredUniqueId { get; init; }
    public string? RawFolderNameHint { get; init; }
    public List<string> NameHints { get; init; } = new();
    public List<string> RelativeFiles { get; init; } = new();
    public HashSet<string> I18nKeys { get; init; } = new(StringComparer.OrdinalIgnoreCase);

    public void Dispose()
    {
        try
        {
            if (!string.IsNullOrWhiteSpace(StagingRoot) && Directory.Exists(StagingRoot))
                Directory.Delete(StagingRoot, recursive: true);
        }
        catch { }
    }
}

/// <summary>
/// Manages user-imported Mod translation overlays directly inside each Mod's directory:
/// detects pure i18n / incomplete manifest translation archives and single .json files,
/// matches installed mods via UniqueID, i18n JSON key overlap, and fuzzy naming,
/// records applied relative file paths in <see cref="InlineMetaFileName"/> inside the Mod folder,
/// and preserves those files automatically across in-place Mod upgrades.
/// </summary>
public static class ModTranslationService
{
    public const string InlineMetaFileName = ".resdw-i18n.json";

    private static readonly ConcurrentDictionary<string, StagedTranslationPackage> PendingPackages = new(StringComparer.Ordinal);
    private static readonly object DirectOverlayLock = new();
    private static (string UniqueId, string? TargetSubdir)? _pendingDirectOverlayTarget;

    private static readonly HashSet<string> BlockedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".dll", ".exe", ".pdb", ".so", ".dylib", ".apk"
    };

    private static readonly HashSet<string> AssetOverlayExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".png", ".tmx", ".tbin", ".wav", ".ogg", ".mp3", ".fnt", ".fx", ".mgfxo", ".ttf", ".otf"
    };

    private static readonly HashSet<string> SidecarDocExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".txt", ".md", ".url", ".pdf", ".rtf"
    };

    private static readonly HashSet<string> ModInternalDirNames = new(StringComparer.OrdinalIgnoreCase)
    {
        "i18n", "assets", "Portraits", "code", "data", "Maps", "Tilesheets",
        "Characters", "Strings", "LooseSprites", "Content", "Textures",
        "Audio", "Sound", "Sounds", "Fonts", "Menus", "Effects", "Shaders"
    };

    private static readonly HashSet<string> BlockedFileNames = new(StringComparer.OrdinalIgnoreCase)
    {
        "manifest.json", "config.json", ".ds_store", "thumbs.db", "resdw-backup.json", InlineMetaFileName
    };

    private static readonly Regex LanguageFileRegex = new(
        @"^(default|zh|zh-cn|zh_cn|zh-tw|zh_tw|zh-hk|en|ja|ko|fr|de|es|pt|pt-br|ru|tr|hu|it|pl|uk|th|vi)\.json$",
        RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private static readonly Regex ChineseI18nFileRegex = new(
        @"^zh([-_](cn|tw|hk))?\.json$",
        RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private static readonly Regex NexusSuffixRegex = new(
        @"-\d{1,7}-\d+[-.\d]*-\d{9,}$",
        RegexOptions.Compiled);

    private static readonly Regex VersionTokenRegex = new(
        @"(^|[\s._\-])v?\d+(\.\d+)+([\s._\-]|$)",
        RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private static readonly Regex NoiseWordsRegex = new(
        @"(?i)\b(chinese|simplified|traditional|chs|cht|zh-cn|zh_cn|zh|cn|translation|translate|locale|i18n|patch|pack|unofficial|updated|fix|mod)\b|汉化包|汉化版|简中|繁中|中文汉化|中文翻译|中文|汉化|翻译|补丁",
        RegexOptions.Compiled);

    private sealed class InlineTranslationMeta
    {
        [JsonProperty("sourceName")] public string SourceName { get; set; } = string.Empty;
        [JsonProperty("appliedAtUtc")] public DateTime AppliedAtUtc { get; set; }
        [JsonProperty("files")] public List<string> Files { get; set; } = new();
    }

    public static bool HasInlineTranslation(string? modFolderPath)
    {
        if (string.IsNullOrWhiteSpace(modFolderPath) || !Directory.Exists(modFolderPath))
            return false;
        try
        {
            var meta = TryReadInlineMeta(modFolderPath);
            if (meta?.Files == null || meta.Files.Count == 0)
                return false;
            return meta.Files.Any(rel =>
                !IsBlockedRelativePath(rel)
                && File.Exists(PathsConfig.ResolveSafeChild(modFolderPath, rel)));
        }
        catch
        {
            return false;
        }
    }

    /// <summary>
    /// Preserves user-imported translation files recorded in <see cref="InlineMetaFileName"/>
    /// when upgrading an installed Mod in-place (mirrors <c>config.json</c> preservation),
    /// and falls back to preserving untracked <c>i18n/zh*.json</c> files when the upgraded
    /// Mod version does not ship them.
    /// Returns the number of restored translation files.
    /// </summary>
    public static int PreserveTranslationAcrossUpgrade(string backupModDir, string targetModDir)
    {
        if (string.IsNullOrWhiteSpace(backupModDir) || string.IsNullOrWhiteSpace(targetModDir)
            || !Directory.Exists(backupModDir) || !Directory.Exists(targetModDir))
            return 0;

        int restoredPortraits = PortraitureService.PreservePortraitsAcrossUpgrade(backupModDir, targetModDir);

        try
        {
            var restored = new List<string>();
            var restoredSet = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var meta = TryReadInlineMeta(backupModDir);
            if (meta?.Files != null && meta.Files.Count > 0)
            {
                foreach (string rawRel in meta.Files.Distinct(StringComparer.OrdinalIgnoreCase))
                {
                    string rel = rawRel.Replace('\\', '/').TrimStart('/');
                    if (IsBlockedRelativePath(rel))
                        continue;
                    string srcFile = PathsConfig.ResolveSafeChild(backupModDir, rel);
                    if (!File.Exists(srcFile))
                        continue;
                    string destFile = PathsConfig.ResolveSafeChild(targetModDir, rel);
                    string? parent = Path.GetDirectoryName(destFile);
                    if (!string.IsNullOrEmpty(parent))
                        Directory.CreateDirectory(parent);
                    File.Copy(srcFile, destFile, overwrite: true);
                    restored.Add(rel);
                    restoredSet.Add(rel);
                }

                if (restored.Count > 0)
                {
                    WriteInlineMeta(targetModDir, new InlineTranslationMeta
                    {
                        SourceName = meta.SourceName,
                        AppliedAtUtc = meta.AppliedAtUtc,
                        Files = restored.OrderBy(f => f, StringComparer.OrdinalIgnoreCase).ToList()
                    });
                }
            }

            int fallbackRestored = PreserveUntrackedChineseI18nFiles(backupModDir, targetModDir, restoredSet);
            return restored.Count + fallbackRestored + restoredPortraits;
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Preserve inline translation across upgrade failed: {ex.Message}");
            return restoredPortraits;
        }
    }

    private static int PreserveUntrackedChineseI18nFiles(
        string backupModDir,
        string targetModDir,
        HashSet<string> alreadyRestored)
    {
        string? backupI18nDir = FindSubdirectoryIgnoreCase(backupModDir, "i18n");
        if (backupI18nDir == null)
            return 0;

        string? existingTargetI18nDir = FindSubdirectoryIgnoreCase(targetModDir, "i18n");
        string targetI18nDir = existingTargetI18nDir ?? Path.Combine(targetModDir, "i18n");
        var existingTargetFiles = existingTargetI18nDir != null
            ? new HashSet<string>(
                Directory.EnumerateFiles(existingTargetI18nDir).Select(Path.GetFileName).Where(n => !string.IsNullOrEmpty(n))!,
                StringComparer.OrdinalIgnoreCase)
            : new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        int copied = 0;
        foreach (string srcFile in Directory.EnumerateFiles(backupI18nDir))
        {
            string fileName = Path.GetFileName(srcFile);
            if (string.IsNullOrEmpty(fileName) || !ChineseI18nFileRegex.IsMatch(fileName))
                continue;

            string rel = $"i18n/{fileName}";
            if (alreadyRestored.Contains(rel) || existingTargetFiles.Contains(fileName))
                continue;

            Directory.CreateDirectory(targetI18nDir);
            string destFile = Path.Combine(targetI18nDir, fileName);
            File.Copy(srcFile, destFile, overwrite: false);
            existingTargetFiles.Add(fileName);
            copied++;
        }

        return copied;
    }

    private static string? FindSubdirectoryIgnoreCase(string parentDir, string dirName)
    {
        string exact = Path.Combine(parentDir, dirName);
        if (Directory.Exists(exact))
            return exact;
        try
        {
            return Directory.EnumerateDirectories(parentDir)
                .FirstOrDefault(d => Path.GetFileName(d).Equals(dirName, StringComparison.OrdinalIgnoreCase));
        }
        catch
        {
            return null;
        }
    }

    private static InlineTranslationMeta? TryReadInlineMeta(string modFolderPath)
    {
        try
        {
            string metaPath = Path.Combine(modFolderPath, InlineMetaFileName);
            if (!File.Exists(metaPath))
                return null;
            return JsonConvert.DeserializeObject<InlineTranslationMeta>(File.ReadAllText(metaPath));
        }
        catch
        {
            return null;
        }
    }

    private static void WriteInlineMeta(string modFolderPath, InlineTranslationMeta meta)
    {
        string metaPath = Path.Combine(modFolderPath, InlineMetaFileName);
        AtomicFile.WriteAllText(metaPath, JsonConvert.SerializeObject(meta, Formatting.Indented));
    }

    /// <summary>
    /// Fast check for whether a single standalone file (non-archive) is a translation JSON file.
    /// </summary>
    public static void SetPendingDirectOverlayTarget(string uniqueId, string? targetSubdir)
    {
        lock (DirectOverlayLock)
        {
            _pendingDirectOverlayTarget = string.IsNullOrWhiteSpace(uniqueId)
                ? null
                : (uniqueId.Trim(), string.IsNullOrWhiteSpace(targetSubdir) ? null : targetSubdir.Trim().Replace('\\', '/').Trim('/'));
        }
    }

    public static (string UniqueId, string? TargetSubdir)? PeekPendingDirectOverlayTarget()
    {
        lock (DirectOverlayLock)
            return _pendingDirectOverlayTarget;
    }

    public static void ClearPendingDirectOverlayTarget()
    {
        lock (DirectOverlayLock)
            _pendingDirectOverlayTarget = null;
    }

    /// <summary>
    /// Lists candidate resource subdirectories inside an installed Mod folder (e.g. "", "assets", "Portraits", "assets/Portraits")
    /// so the user can choose where to extract HD portraits or image overlay packs.
    /// </summary>
    public static List<string> ListModAssetSubdirs(string? modFolderPath)
    {
        var result = new List<string> { string.Empty };
        if (string.IsNullOrWhiteSpace(modFolderPath) || !Directory.Exists(modFolderPath))
            return result;

        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { string.Empty };
        void AddIfExists(string rel)
        {
            string norm = rel.Replace('\\', '/').Trim('/');
            if (string.IsNullOrEmpty(norm) || !seen.Add(norm))
                return;
            string full = PathsConfig.ResolveSafeChild(modFolderPath, norm);
            if (Directory.Exists(full))
                result.Add(norm);
        }

        // Prioritize common resource directories first
        foreach (string preferred in new[] { "assets", "Portraits", "assets/Portraits", "assets/Tilesheets", "i18n" })
            AddIfExists(preferred);

        try
        {
            foreach (string dir in Directory.EnumerateDirectories(modFolderPath).OrderBy(d => d, StringComparer.OrdinalIgnoreCase))
            {
                string name = Path.GetFileName(dir);
                if (string.IsNullOrWhiteSpace(name) || name.StartsWith('.'))
                    continue;
                AddIfExists(name);
                if (name.Equals("assets", StringComparison.OrdinalIgnoreCase)
                    || name.Equals("Portraits", StringComparison.OrdinalIgnoreCase))
                {
                    foreach (string sub in Directory.EnumerateDirectories(dir).OrderBy(d => d, StringComparer.OrdinalIgnoreCase))
                    {
                        string subName = Path.GetFileName(sub);
                        if (!string.IsNullOrWhiteSpace(subName) && !subName.StartsWith('.'))
                            AddIfExists($"{name}/{subName}");
                        if (result.Count >= 14) break;
                    }
                }
                if (result.Count >= 14) break;
            }
        }
        catch { }

        return result;
    }

    public static bool IsStandaloneAssetOverlayFile(string filePath, string? displayFileName = null)
    {
        string name = string.IsNullOrWhiteSpace(displayFileName) ? Path.GetFileName(filePath) : displayFileName;
        if (string.IsNullOrWhiteSpace(name))
            return false;
        return name.EndsWith(".png", StringComparison.OrdinalIgnoreCase) && File.Exists(filePath);
    }

    public static bool IsStandaloneTranslationJsonFile(string filePath, string? displayFileName = null)
    {
        try
        {
            var fi = new FileInfo(filePath);
            if (!fi.Exists || fi.Length == 0 || fi.Length > 4 * 1024 * 1024)
                return false;

            string checkName = string.IsNullOrWhiteSpace(displayFileName) ? fi.Name : Path.GetFileName(displayFileName);
            if (checkName.Equals("manifest.json", StringComparison.OrdinalIgnoreCase)
                || checkName.Equals("config.json", StringComparison.OrdinalIgnoreCase))
                return false;

            // Quick sniff: must look like JSON object (skip binary archives)
            Span<byte> head = stackalloc byte[32];
            int n;
            using (var fs = File.OpenRead(filePath))
                n = fs.Read(head);
            if (n == 0) return false;
            int idx = 0;
            if (n >= 3 && head[0] == 0xEF && head[1] == 0xBB && head[2] == 0xBF) idx = 3;
            while (idx < n && (head[idx] is (byte)' ' or (byte)'\t' or (byte)'\r' or (byte)'\n')) idx++;
            if (idx >= n || (head[idx] != (byte)'{' && head[idx] != (byte)'/'))
                return false;

            string raw = File.ReadAllText(filePath);
            if (ModProfileService.IsProfileShareJsonContent(raw))
                return false;

            var obj = PluginConfigService.TryParseJsonFile(filePath);
            if (obj == null || !obj.Properties().Any())
                return false;

            // Exclude SMAPI manifest.json accidentally renamed
            if (obj.Property("UniqueID", StringComparison.OrdinalIgnoreCase) != null
                && obj.Property("Version", StringComparison.OrdinalIgnoreCase) != null)
                return false;

            return true;
        }
        catch
        {
            return false;
        }
    }

    /// <summary>
    /// Inspects an archive entry list (and optional manifest JSON) to detect whether it is a Mod translation overlay
    /// (either a pure i18n overlay without manifest.json, or an incomplete manifest.json overlay missing its EntryDll).
    /// </summary>
    public static bool IsTranslationOverlayEntryList(
        List<string> relativePaths,
        Func<string, string?>? readEntryText = null)
    {
        if (relativePaths.Count == 0)
            return false;

        var normalized = relativePaths
            .Select(p => p.Replace('\\', '/').TrimStart('/'))
            .Where(p => !string.IsNullOrWhiteSpace(p) && !p.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase))
            .ToList();
        if (normalized.Count == 0)
            return false;

        bool hasSmapiDll = normalized.Any(p => Path.GetFileName(p).Equals("StardewModdingAPI.dll", StringComparison.OrdinalIgnoreCase));
        bool hasSaveInfo = normalized.Any(p => Path.GetFileName(p).Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase));
        if (hasSmapiDll || hasSaveInfo)
            return false;

        bool hasI18nJson = normalized.Any(IsLikelyTranslationJsonPath);
        bool hasAssetOverlay = normalized.Any(p =>
            AssetOverlayExtensions.Contains(Path.GetExtension(Path.GetFileName(p))));
        if (!hasI18nJson && !hasAssetOverlay)
            return false;

        var manifestPaths = normalized
            .Where(p => Path.GetFileName(p).Equals("manifest.json", StringComparison.OrdinalIgnoreCase))
            .ToList();

        // Case A: pure i18n or image/portrait asset overlay archive (no manifest.json, no DLLs, no legacy XNB files)
        if (manifestPaths.Count == 0)
        {
            bool hasDll = normalized.Any(p => p.EndsWith(".dll", StringComparison.OrdinalIgnoreCase));
            bool hasXnb = normalized.Any(p => p.EndsWith(".xnb", StringComparison.OrdinalIgnoreCase));
            return !hasDll && !hasXnb;
        }

        // Case B: single manifest.json declaring EntryDll, but the DLL is missing from the archive
        // (classic Nexus/tieba overwrite translation pack that would wipe out the original DLL if installed as a full mod!)
        if (hasI18nJson && manifestPaths.Count == 1 && readEntryText != null)
        {
            string? manifestRaw = readEntryText(manifestPaths[0]);
            if (!string.IsNullOrWhiteSpace(manifestRaw))
            {
                try
                {
                    var obj = ParseJsonObjectLenient(manifestRaw);
                    string? entryDll = obj?.Property("EntryDll", StringComparison.OrdinalIgnoreCase)?.Value?.ToString()?.Trim();
                    if (!string.IsNullOrWhiteSpace(entryDll))
                    {
                        bool hasEntryDll = normalized.Any(p =>
                            Path.GetFileName(p).Equals(entryDll, StringComparison.OrdinalIgnoreCase));
                        if (!hasEntryDll)
                            return true;
                    }
                }
                catch { }
            }
        }

        return false;
    }

    /// <summary>
    /// Stages a translation package (or multi-mod translation bundle, e.g. SVE containing both
    /// <c>[CP] Stardew Valley Expanded/i18n/zh.json</c> and <c>Stardew Valley Expanded Code/i18n/zh.json</c>),
    /// returning one <see cref="StagedTranslationPackage"/> per target Mod.
    /// </summary>
    public static List<StagedTranslationPackage> StageTranslationPackages(
        string filePath,
        string? displayFileName = null,
        Action<int, int>? onExtractProgress = null)
    {
        if (IsStandaloneAssetOverlayFile(filePath, displayFileName)
            || IsStandaloneTranslationJsonFile(filePath, displayFileName))
        {
            return [StageTranslationPackage(filePath, displayFileName, onExtractProgress)];
        }

        PathsConfig.EnsureCoreDirectories(force: true);
        string sourceName = string.IsNullOrWhiteSpace(displayFileName) ? Path.GetFileName(filePath) : displayFileName;
        string stagingRoot = Path.Combine(PathsConfig.StagingDir, $"i18n-stage-{Guid.NewGuid():N}");
        string rawDir = Path.Combine(stagingRoot, "raw");
        Directory.CreateDirectory(rawDir);

        var createdSubPackages = new List<StagedTranslationPackage>();
        try
        {
            var outerHints = new List<string>();
            if (!string.IsNullOrWhiteSpace(sourceName))
                outerHints.Add(Path.GetFileNameWithoutExtension(sourceName));

            ArchiveExtractor.ExtractSafe(
                filePath,
                rawDir,
                skipEntry: rel => rel.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase),
                onProgress: onExtractProgress);

            string contentRoot = PeelWrapperDirectories(rawDir, outerHints);

            // Detect multi-mod translation bundle:
            // no direct non-doc files, no root manifest.json, >=2 subdirs, none of them a standard mod-internal folder,
            // and >=2 subdirs look like standalone mod translation/overlay roots.
            var directNonDocFiles = Directory.GetFiles(contentRoot)
                .Where(f => !IsSidecarDocFile(f) && !BlockedFileNames.Contains(Path.GetFileName(f)))
                .ToArray();
            var childDirs = Directory.GetDirectories(contentRoot)
                .Where(d => !Path.GetFileName(d).Equals("__MACOSX", StringComparison.OrdinalIgnoreCase))
                .OrderBy(d => d, StringComparer.OrdinalIgnoreCase)
                .ToArray();

            bool looksLikeMultiModBundle =
                directNonDocFiles.Length == 0
                && !File.Exists(Path.Combine(contentRoot, "manifest.json"))
                && childDirs.Length >= 2
                && !childDirs.Any(d => ModInternalDirNames.Contains(Path.GetFileName(d)));

            if (looksLikeMultiModBundle)
            {
                var qualifyingDirs = childDirs.Where(LooksLikeModOverlaySubdir).ToList();
                if (qualifyingDirs.Count >= 2)
                {
                    foreach (string subDir in qualifyingDirs)
                    {
                        string subName = Path.GetFileName(subDir);
                        string subStageRoot = Path.Combine(PathsConfig.StagingDir, $"i18n-stage-{Guid.NewGuid():N}");
                        try
                        {
                            var subHints = new List<string> { subName };
                            string peeledSub = PeelWrapperDirectories(subDir, subHints);
                            var subPkg = StageContentRoot(
                                peeledSub,
                                subStageRoot,
                                sourceName: $"{subName} ({sourceName})",
                                rawFolderNameHint: subName,
                                nameHints: subHints);
                            createdSubPackages.Add(subPkg);
                        }
                        catch
                        {
                            try { if (Directory.Exists(subStageRoot)) Directory.Delete(subStageRoot, recursive: true); } catch { }
                            throw;
                        }
                    }

                    // All sub-packages copied into their own staging roots; remove outer extract dir.
                    try { if (Directory.Exists(stagingRoot)) Directory.Delete(stagingRoot, recursive: true); } catch { }
                    return createdSubPackages;
                }
            }

            // Single-mod package path
            var single = StageContentRoot(contentRoot, stagingRoot, sourceName, rawFolderNameHint: null, outerHints);
            return [single];
        }
        catch
        {
            foreach (var sub in createdSubPackages)
                sub.Dispose();
            try { if (Directory.Exists(stagingRoot)) Directory.Delete(stagingRoot, recursive: true); } catch { }
            throw;
        }
    }

    /// <summary>
    /// Stages a translation package (archive or single .json file), validates all JSON files,
    /// normalizes the overlay tree, and extracts matching clues (UniqueID, i18n keys, name hints).
    /// </summary>
    public static StagedTranslationPackage StageTranslationPackage(
        string filePath,
        string? displayFileName = null,
        Action<int, int>? onExtractProgress = null)
    {
        PathsConfig.EnsureCoreDirectories(force: true);
        string sourceName = string.IsNullOrWhiteSpace(displayFileName) ? Path.GetFileName(filePath) : displayFileName;
        string stagingRoot = Path.Combine(PathsConfig.StagingDir, $"i18n-stage-{Guid.NewGuid():N}");
        string rawDir = Path.Combine(stagingRoot, "raw");
        string overlayDir = Path.Combine(stagingRoot, "overlay");
        Directory.CreateDirectory(rawDir);
        Directory.CreateDirectory(overlayDir);

        try
        {
            var nameHints = new List<string>();
            if (!string.IsNullOrWhiteSpace(sourceName))
                nameHints.Add(Path.GetFileNameWithoutExtension(sourceName));

            if (IsStandaloneAssetOverlayFile(filePath, displayFileName))
            {
                string safeName = Path.GetFileName(sourceName);
                string dest = PathsConfig.ResolveSafeChild(overlayDir, safeName);
                File.Copy(filePath, dest, overwrite: true);
                return new StagedTranslationPackage
                {
                    StagingRoot = stagingRoot,
                    OverlayRoot = overlayDir,
                    SourceName = sourceName,
                    DeclaredUniqueId = null,
                    NameHints = nameHints,
                    RelativeFiles = [safeName],
                    I18nKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
                };
            }

            if (IsStandaloneTranslationJsonFile(filePath, displayFileName))
            {
                var parsed = ParseJsonObjectLenient(File.ReadAllText(filePath))
                    ?? throw new InvalidOperationException(HostStrings.Format("translation.invalid", sourceName));

                string targetName = LanguageFileRegex.IsMatch(Path.GetFileName(sourceName))
                    ? Path.GetFileName(sourceName)
                    : "zh.json";
                string rel = $"i18n/{targetName}";
                string dest = PathsConfig.ResolveSafeChild(overlayDir, rel);
                Directory.CreateDirectory(Path.GetDirectoryName(dest)!);
                File.Copy(filePath, dest, overwrite: true);

                var keys = ExtractKeysFromObject(parsed);
                return new StagedTranslationPackage
                {
                    StagingRoot = stagingRoot,
                    OverlayRoot = overlayDir,
                    SourceName = sourceName,
                    DeclaredUniqueId = null,
                    NameHints = nameHints,
                    RelativeFiles = [rel],
                    I18nKeys = keys
                };
            }

            // Archive path (.zip / .7z / .rar)
            ArchiveExtractor.ExtractSafe(
                filePath,
                rawDir,
                skipEntry: rel => rel.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase),
                onProgress: onExtractProgress);

            string contentRoot = PeelWrapperDirectories(rawDir, nameHints);
            return StageContentRoot(contentRoot, stagingRoot, sourceName, rawFolderNameHint: null, nameHints);
        }
        catch
        {
            try { if (Directory.Exists(stagingRoot)) Directory.Delete(stagingRoot, recursive: true); } catch { }
            throw;
        }
    }

    private static string PeelWrapperDirectories(string startDir, List<string> nameHints)
    {
        string contentRoot = startDir;
        for (int depth = 0; depth < 3; depth++)
        {
            var nonDocFiles = Directory.GetFiles(contentRoot)
                .Where(f => !IsSidecarDocFile(f) && !BlockedFileNames.Contains(Path.GetFileName(f)))
                .ToArray();
            var dirs = Directory.GetDirectories(contentRoot)
                .Where(d => !Path.GetFileName(d).Equals("__MACOSX", StringComparison.OrdinalIgnoreCase))
                .ToArray();
            if (nonDocFiles.Length == 0 && dirs.Length == 1)
            {
                string dirName = Path.GetFileName(dirs[0]);
                if (dirName.Equals("i18n", StringComparison.OrdinalIgnoreCase)
                    || dirName.Equals("assets", StringComparison.OrdinalIgnoreCase)
                    || dirName.Equals("Portraits", StringComparison.OrdinalIgnoreCase))
                    break;
                nameHints.Add(dirName);
                contentRoot = dirs[0];
            }
            else
            {
                break;
            }
        }
        return contentRoot;
    }

    private static bool LooksLikeModOverlaySubdir(string dirPath)
    {
        try
        {
            if (Directory.Exists(Path.Combine(dirPath, "i18n"))
                || Directory.Exists(Path.Combine(dirPath, "assets"))
                || Directory.Exists(Path.Combine(dirPath, "Portraits"))
                || File.Exists(Path.Combine(dirPath, "manifest.json")))
                return true;

            foreach (string f in Directory.EnumerateFiles(dirPath, "*", SearchOption.AllDirectories))
            {
                string rel = Path.GetRelativePath(dirPath, f).Replace('\\', '/');
                if (IsBlockedRelativePath(rel) || IsSidecarDocFile(f))
                    continue;
                if (IsLikelyTranslationJsonPath(rel)
                    || AssetOverlayExtensions.Contains(Path.GetExtension(f)))
                    return true;
            }
        }
        catch { }
        return false;
    }

    private static StagedTranslationPackage StageContentRoot(
        string contentRoot,
        string stagingRoot,
        string sourceName,
        string? rawFolderNameHint,
        List<string> nameHints)
    {
        string overlayDir = Path.Combine(stagingRoot, "overlay");
        Directory.CreateDirectory(overlayDir);

        string? declaredUniqueId = null;

        // Read optional manifest.json UniqueID (without copying manifest.json into overlay)
        string manifestPath = Path.Combine(contentRoot, "manifest.json");
        if (File.Exists(manifestPath))
        {
            var mObj = PluginConfigService.TryParseJsonFile(manifestPath);
            declaredUniqueId = mObj?.Property("UniqueID", StringComparison.OrdinalIgnoreCase)?.Value?.ToString()?.Trim();
            string? mName = mObj?.Property("Name", StringComparison.OrdinalIgnoreCase)?.Value?.ToString()?.Trim();
            if (!string.IsNullOrWhiteSpace(mName))
                nameHints.Add(mName);
        }

        var relFiles = new List<string>();
        var i18nKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (string srcFile in Directory.EnumerateFiles(contentRoot, "*", SearchOption.AllDirectories))
        {
            string rel = Path.GetRelativePath(contentRoot, srcFile).Replace('\\', '/');
            if (IsBlockedRelativePath(rel))
                continue;
            if (!rel.Contains('/') && IsSidecarDocFile(srcFile))
                continue;

            // If a bare language file like "zh.json" sits directly at root, map it into "i18n/zh.json"
            string targetRel = (!rel.Contains('/') && LanguageFileRegex.IsMatch(rel))
                ? $"i18n/{rel}"
                : rel;

            if (targetRel.EndsWith(".json", StringComparison.OrdinalIgnoreCase))
            {
                string rawText = File.ReadAllText(srcFile);
                var token = ParseJsonTokenLenient(rawText)
                    ?? throw new InvalidOperationException(HostStrings.Format("translation.corrupt", rel));
                if (IsLikelyTranslationJsonPath(targetRel) && token is JObject jObj)
                {
                    foreach (string k in ExtractKeysFromObject(jObj))
                        i18nKeys.Add(k);
                }
            }

            string dest = PathsConfig.ResolveSafeChild(overlayDir, targetRel);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent))
                Directory.CreateDirectory(parent);
            File.Copy(srcFile, dest, overwrite: true);
            relFiles.Add(targetRel);
        }

        if (relFiles.Count == 0)
            throw new InvalidOperationException(HostStrings.Get("translation.noFiles"));

        return new StagedTranslationPackage
        {
            StagingRoot = stagingRoot,
            OverlayRoot = overlayDir,
            SourceName = sourceName,
            DeclaredUniqueId = string.IsNullOrWhiteSpace(declaredUniqueId) ? null : declaredUniqueId,
            RawFolderNameHint = string.IsNullOrWhiteSpace(rawFolderNameHint) ? null : rawFolderNameHint,
            NameHints = nameHints,
            RelativeFiles = relFiles,
            I18nKeys = i18nKeys
        };
    }

    public static (List<TranslationMatchCandidate> Candidates, bool IsHighConfidence) MatchInstalledMods(
        StagedTranslationPackage pkg,
        List<ModItemDto> installedMods)
    {
        var validMods = installedMods
            .Where(m => !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId) && Directory.Exists(m.FolderPath))
            .GroupBy(m => m.UniqueId, StringComparer.OrdinalIgnoreCase)
            .Select(g => g.OrderByDescending(x => x.Enabled).First())
            .ToList();

        if (validMods.Count == 0)
            return (new List<TranslationMatchCandidate>(), false);

        // 1. Exact UniqueID match from manifest.json (if declared)
        if (!string.IsNullOrWhiteSpace(pkg.DeclaredUniqueId))
        {
            var exact = validMods.FirstOrDefault(m =>
                m.UniqueId.Equals(pkg.DeclaredUniqueId, StringComparison.OrdinalIgnoreCase));
            if (exact != null)
            {
                return (new List<TranslationMatchCandidate>
                {
                    new()
                    {
                        UniqueId = exact.UniqueId,
                        Name = exact.Name,
                        DisplayName = string.IsNullOrWhiteSpace(exact.Alias) ? exact.Name : exact.Alias,
                        FolderPath = exact.FolderPath,
                        Score = 1.0,
                        KeyScore = 1.0,
                        NameScore = 1.0,
                        Reason = HostStrings.Get("translation.exact")
                    }
                }, true);
            }

            // Declared a specific UniqueID that is NOT installed -> do not silently guess another mod
            return (new List<TranslationMatchCandidate>(), false);
        }

        var normalizedHints = pkg.NameHints
            .Select(NormalizeNameToken)
            .Where(s => s.Length >= 2)
            .Distinct(StringComparer.Ordinal)
            .ToList();

        var candidates = new List<TranslationMatchCandidate>(validMods.Count);
        foreach (var mod in validMods)
        {
            double keyScore = 0.0;
            if (pkg.I18nKeys.Count >= 3)
            {
                var modKeys = ReadModI18nKeys(mod.FolderPath);
                if (modKeys.Count >= 3)
                {
                    int inter = 0;
                    foreach (string k in pkg.I18nKeys)
                    {
                        if (modKeys.Contains(k)) inter++;
                    }
                    if (inter >= 3)
                    {
                        double minCount = Math.Min(pkg.I18nKeys.Count, modKeys.Count);
                        double unionCount = pkg.I18nKeys.Count + modKeys.Count - inter;
                        double overlap = inter / minCount;
                        double jaccard = inter / unionCount;
                        keyScore = 0.65 * overlap + 0.35 * jaccard;
                    }
                }
            }

            double pathScore = ComputePathOverlapScore(pkg.RelativeFiles, mod.FolderPath, out int matchedPaths);
            double nameScore = ComputeBestNameScore(normalizedHints, mod);
            double contentScore = Math.Max(keyScore, pathScore);
            double combined = contentScore > 0
                ? Math.Min(1.0, contentScore * 0.85 + nameScore * 0.15)
                : nameScore * 0.80;

            string reason = keyScore >= 0.65
                ? HostStrings.Format("translation.keys", (int)Math.Round(keyScore * 100))
                : pathScore >= 0.50
                    ? HostStrings.Format("translation.keys", (int)Math.Round(pathScore * 100))
                    : (nameScore >= 0.60 ? HostStrings.Format("translation.similarity", (int)Math.Round(nameScore * 100)) : HostStrings.Get("translation.installed"));

            candidates.Add(new TranslationMatchCandidate
            {
                UniqueId = mod.UniqueId,
                Name = mod.Name,
                DisplayName = string.IsNullOrWhiteSpace(mod.Alias) ? mod.Name : mod.Alias,
                FolderPath = mod.FolderPath,
                Score = Math.Round(combined, 4),
                KeyScore = Math.Round(contentScore, 4),
                NameScore = Math.Round(nameScore, 4),
                Reason = reason
            });
        }

        candidates.Sort((a, b) =>
        {
            int c = b.Score.CompareTo(a.Score);
            return c != 0 ? c : string.Compare(a.DisplayName, b.DisplayName, StringComparison.OrdinalIgnoreCase);
        });

        var top1 = candidates[0];
        double gap = candidates.Count > 1 ? top1.Score - candidates[1].Score : 1.0;

        bool uniqueExactFolderMatch = !string.IsNullOrWhiteSpace(pkg.RawFolderNameHint)
            && validMods.Count(m => Path.GetFileName(m.FolderPath).Equals(pkg.RawFolderNameHint, StringComparison.OrdinalIgnoreCase)) == 1
            && Path.GetFileName(top1.FolderPath).Equals(pkg.RawFolderNameHint, StringComparison.OrdinalIgnoreCase);

        bool highConfidence =
            (top1.KeyScore >= 0.65 && gap >= 0.20)
            || (top1.KeyScore == 0 && top1.NameScore >= 0.85 && gap >= 0.20)
            || uniqueExactFolderMatch;

        return (candidates, highConfidence);
    }

    private static bool IsSidecarDocFile(string filePath) =>
        SidecarDocExtensions.Contains(Path.GetExtension(filePath));

    private static double ComputePathOverlapScore(List<string> relativeFiles, string modFolderPath, out int matchedCount)
    {
        matchedCount = 0;
        if (relativeFiles.Count == 0 || string.IsNullOrWhiteSpace(modFolderPath))
            return 0.0;

        int comparable = 0;
        foreach (string rel in relativeFiles)
        {
            if (IsLikelyTranslationJsonPath(rel))
                continue;
            comparable++;
            try
            {
                string candidate = PathsConfig.ResolveSafeChild(modFolderPath, rel);
                if (File.Exists(candidate))
                    matchedCount++;
            }
            catch { }
        }

        if (comparable == 0 || matchedCount == 0)
            return 0.0;

        return (double)matchedCount / comparable;
    }

    public static TranslationApplyResult ApplyStagedTranslation(StagedTranslationPackage pkg, ModItemDto targetMod, string? targetSubdir = null)
    {
        if (string.IsNullOrWhiteSpace(targetMod.UniqueId) || !Directory.Exists(targetMod.FolderPath))
            throw new InvalidOperationException(HostStrings.Get("translation.missing"));

        try
        {
            string? effectiveSubdir = string.IsNullOrWhiteSpace(targetSubdir)
                ? null
                : targetSubdir.Trim().Replace('\\', '/').Trim('/');

            string destBaseDir = string.IsNullOrEmpty(effectiveSubdir)
                ? targetMod.FolderPath
                : PathsConfig.ResolveSafeChild(targetMod.FolderPath, effectiveSubdir);

            var trackedFiles = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            // Retain previously tracked translation/overlay files that still exist in the live Mod folder
            var existingMeta = TryReadInlineMeta(targetMod.FolderPath);
            if (existingMeta?.Files != null)
            {
                foreach (string prevRel in existingMeta.Files)
                {
                    string norm = prevRel.Replace('\\', '/').TrimStart('/');
                    if (!IsBlockedRelativePath(norm)
                        && File.Exists(PathsConfig.ResolveSafeChild(targetMod.FolderPath, norm)))
                    {
                        trackedFiles.Add(norm);
                    }
                }
            }

            int applied = 0;
            foreach (string srcFile in Directory.EnumerateFiles(pkg.OverlayRoot, "*", SearchOption.AllDirectories))
            {
                string rel = Path.GetRelativePath(pkg.OverlayRoot, srcFile).Replace('\\', '/');
                if (IsBlockedRelativePath(rel))
                    continue;
                string destFile = PathsConfig.ResolveSafeChild(destBaseDir, rel);
                string? parent = Path.GetDirectoryName(destFile);
                if (!string.IsNullOrEmpty(parent))
                    Directory.CreateDirectory(parent);
                File.Copy(srcFile, destFile, overwrite: true);
                string trackedRel = Path.GetRelativePath(targetMod.FolderPath, destFile).Replace('\\', '/');
                trackedFiles.Add(trackedRel);
                applied++;
            }

            if (applied == 0)
                throw new InvalidOperationException(HostStrings.Get("translation.unwritable"));

            WriteInlineMeta(targetMod.FolderPath, new InlineTranslationMeta
            {
                SourceName = pkg.SourceName,
                AppliedAtUtc = DateTime.UtcNow,
                Files = trackedFiles.OrderBy(f => f, StringComparer.OrdinalIgnoreCase).ToList()
            });

            string displayName = string.IsNullOrWhiteSpace(targetMod.Alias) ? targetMod.Name : targetMod.Alias;

            return new TranslationApplyResult
            {
                Ok = true,
                TargetUniqueId = targetMod.UniqueId,
                TargetName = displayName,
                FileCount = applied
            };
        }
        finally
        {
            pkg.Dispose();
        }
    }

    public static string RegisterPendingTranslation(StagedTranslationPackage pkg)
    {
        // Keep pending pool bounded to avoid leaking temp folders if user abandons prompts
        if (PendingPackages.Count >= 8)
        {
            foreach (var oldKey in PendingPackages.Keys.Take(PendingPackages.Count - 4))
            {
                if (PendingPackages.TryRemove(oldKey, out var oldPkg))
                    oldPkg.Dispose();
            }
        }

        string id = $"tr_{Guid.NewGuid():N}";
        PendingPackages[id] = pkg;
        return id;
    }

    public static TranslationApplyResult ApplyPendingTranslation(string pendingId, string targetUniqueId)
    {
        if (string.IsNullOrWhiteSpace(pendingId) || !PendingPackages.TryRemove(pendingId, out var pkg))
            throw new InvalidOperationException(HostStrings.Get("translation.expired"));

        try
        {
            var scan = ModService.ScanInstalledMods(ensureDirectories: true);
            var target = scan.Mods
                .Where(m => !m.Broken && m.UniqueId.Equals(targetUniqueId, StringComparison.OrdinalIgnoreCase))
                .OrderByDescending(m => m.Enabled)
                .FirstOrDefault()
                ?? throw new InvalidOperationException(HostStrings.Get("translation.removed"));

            return ApplyStagedTranslation(pkg, target);
        }
        catch
        {
            pkg.Dispose();
            throw;
        }
    }

    public static bool CancelPendingTranslation(string pendingId)
    {
        if (string.IsNullOrWhiteSpace(pendingId))
            return false;
        if (PendingPackages.TryRemove(pendingId, out var pkg))
        {
            pkg.Dispose();
            return true;
        }
        return false;
    }

    private static bool IsLikelyTranslationJsonPath(string relPath)
    {
        string norm = relPath.Replace('\\', '/').TrimStart('/');
        if (!norm.EndsWith(".json", StringComparison.OrdinalIgnoreCase))
            return false;
        string fileName = Path.GetFileName(norm);
        if (BlockedFileNames.Contains(fileName))
            return false;
        if (norm.Contains("/i18n/", StringComparison.OrdinalIgnoreCase)
            || norm.StartsWith("i18n/", StringComparison.OrdinalIgnoreCase))
            return true;
        return !norm.Contains('/') && LanguageFileRegex.IsMatch(fileName);
    }

    private static bool IsBlockedRelativePath(string relPath)
    {
        string norm = relPath.Replace('\\', '/').TrimStart('/');
        if (string.IsNullOrWhiteSpace(norm))
            return true;
        if (norm.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase))
            return true;
        string fileName = Path.GetFileName(norm);
        if (BlockedFileNames.Contains(fileName))
            return true;
        string ext = Path.GetExtension(fileName);
        return BlockedExtensions.Contains(ext);
    }

    private static HashSet<string> ReadModI18nKeys(string modFolderPath)
    {
        var keys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            string i18nDir = Path.Combine(modFolderPath, "i18n");
            if (!Directory.Exists(i18nDir))
                return keys;

            foreach (string candidate in new[] { "default.json", "zh.json", "zh-CN.json", "en.json" })
            {
                string full = Path.Combine(i18nDir, candidate);
                if (!File.Exists(full)) continue;
                var obj = PluginConfigService.TryParseJsonFile(full);
                if (obj != null)
                {
                    foreach (string k in ExtractKeysFromObject(obj))
                        keys.Add(k);
                    if (keys.Count >= 3)
                        return keys;
                }
            }

            // Fallback: first .json inside i18n/
            string? anyJson = Directory.EnumerateFiles(i18nDir, "*.json").FirstOrDefault();
            if (anyJson != null)
            {
                var obj = PluginConfigService.TryParseJsonFile(anyJson);
                if (obj != null)
                {
                    foreach (string k in ExtractKeysFromObject(obj))
                        keys.Add(k);
                }
            }
        }
        catch { }
        return keys;
    }

    private static HashSet<string> ExtractKeysFromObject(JObject obj)
    {
        var keys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var prop in obj.Properties())
        {
            if (!string.IsNullOrWhiteSpace(prop.Name))
                keys.Add(prop.Name.Trim());
        }
        return keys;
    }

    private static JToken? ParseJsonTokenLenient(string raw)
    {
        try
        {
            var settings = new JsonLoadSettings
            {
                CommentHandling = CommentHandling.Ignore,
                LineInfoHandling = LineInfoHandling.Ignore
            };
            return JToken.Parse(raw, settings);
        }
        catch
        {
            return null;
        }
    }

    private static JObject? ParseJsonObjectLenient(string raw) =>
        ParseJsonTokenLenient(raw) as JObject;

    private static string NormalizeNameToken(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
            return string.Empty;
        string s = NexusSuffixRegex.Replace(raw.Trim(), "");
        s = VersionTokenRegex.Replace(s, " ");
        s = NoiseWordsRegex.Replace(s, " ");
        var chars = s.Where(char.IsLetterOrDigit).Select(char.ToLowerInvariant).ToArray();
        return new string(chars);
    }

    private static double ComputeBestNameScore(List<string> hints, ModItemDto mod)
    {
        if (hints.Count == 0)
            return 0.0;

        var targets = new List<string>(4);
        string folderNorm = NormalizeNameToken(Path.GetFileName(mod.FolderPath));
        string nameNorm = NormalizeNameToken(mod.Name);
        string uidNorm = NormalizeNameToken(mod.UniqueId);
        string uidTail = mod.UniqueId.Contains('.')
            ? NormalizeNameToken(mod.UniqueId[(mod.UniqueId.LastIndexOf('.') + 1)..])
            : string.Empty;
        string aliasNorm = NormalizeNameToken(mod.Alias);

        if (folderNorm.Length >= 2) targets.Add(folderNorm);
        if (nameNorm.Length >= 2) targets.Add(nameNorm);
        if (uidNorm.Length >= 2) targets.Add(uidNorm);
        if (uidTail.Length >= 2) targets.Add(uidTail);
        if (aliasNorm.Length >= 2) targets.Add(aliasNorm);

        double best = 0.0;
        foreach (string hint in hints)
        {
            foreach (string target in targets)
            {
                if (hint == target)
                    return 1.0;

                double sim;
                if (target.Contains(hint, StringComparison.Ordinal) || hint.Contains(target, StringComparison.Ordinal))
                {
                    int minLen = Math.Min(hint.Length, target.Length);
                    int maxLen = Math.Max(hint.Length, target.Length);
                    sim = 0.72 + 0.25 * ((double)minLen / maxLen);
                }
                else
                {
                    int dist = LevenshteinDistance(hint, target);
                    int maxLen = Math.Max(hint.Length, target.Length);
                    sim = maxLen > 0 ? Math.Max(0.0, 1.0 - (double)dist / maxLen) : 0.0;
                }
                if (sim > best) best = sim;
            }
        }
        return best;
    }

    private static int LevenshteinDistance(string a, string b)
    {
        int n = a.Length;
        int m = b.Length;
        if (n == 0) return m;
        if (m == 0) return n;

        int[] prev = new int[m + 1];
        int[] curr = new int[m + 1];
        for (int j = 0; j <= m; j++) prev[j] = j;

        for (int i = 1; i <= n; i++)
        {
            curr[0] = i;
            for (int j = 1; j <= m; j++)
            {
                int cost = a[i - 1] == b[j - 1] ? 0 : 1;
                curr[j] = Math.Min(Math.Min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
            }
            (prev, curr) = (curr, prev);
        }
        return prev[m];
    }
}
