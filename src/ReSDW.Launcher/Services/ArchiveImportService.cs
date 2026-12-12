using System.IO.Compression;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

public enum DetectedArchiveKind
{
    Unknown,
    Mod,
    Save,
    ModFix,
    SmapiCore,
    ModProfile,
    ModTranslation,
    LegacyXnbMod
}

public sealed class LegacyXnbModException : InvalidOperationException
{
    public string SourceName { get; }

    public LegacyXnbModException(string sourceName, string message) : base(message)
    {
        SourceName = sourceName;
    }
}

public sealed class ArchiveImportResult
{
    public DetectedArchiveKind DetectedKind { get; init; }
    public bool AutoRerouted { get; init; }
    public int ItemCount { get; init; }
    public int SkippedCount { get; init; }
    public int ConfigPreservedCount { get; init; }
    public int TranslationReappliedCount { get; init; }
    public string Detail { get; init; } = string.Empty;
    public ModProfileImportResult? ProfileImportResult { get; init; }
    public PendingTranslationPromptDto? PendingTranslation { get; init; }
}

/// <summary>
/// Inspects archive contents (.zip / .7z) before installation to prevent misplacing plugins/saves/SMAPI
/// into the wrong directory, and enables smart auto-routing for both explicit and external-share imports.
/// </summary>
public static class ArchiveImportService
{
    public const string LegacyXnbRejectMessage =
        "不支持旧版 XNB 替换类 Mod：星露谷 1.4 及以上版本已改用 Content Patcher（CP）内容包，XNB 替换文件无法在 SMAPI 模组目录生效，请改用对应的 CP 版 Mod。";

    public static bool IsStandaloneXnbFile(string filePath, string? displayFileName = null)
    {
        if (!string.IsNullOrWhiteSpace(displayFileName)
            && displayFileName.Trim().EndsWith(".xnb", StringComparison.OrdinalIgnoreCase))
            return true;

        if (!string.IsNullOrWhiteSpace(filePath)
            && filePath.Trim().EndsWith(".xnb", StringComparison.OrdinalIgnoreCase))
            return true;

        try
        {
            var fi = new FileInfo(filePath);
            if (!fi.Exists || fi.Length < 4)
                return false;

            using var fs = File.OpenRead(filePath);
            Span<byte> header = stackalloc byte[4];
            int read = fs.Read(header);
            // XNA/MonoGame XNB binary header: ASCII "XNB" + platform char ('w'/'m'/'x'/'a'/'i')
            if (read >= 4 && header[0] == (byte)'X' && header[1] == (byte)'N' && header[2] == (byte)'B'
                && header[3] >= 0x20 && header[3] <= 0x7E)
                return true;
        }
        catch { }

        return false;
    }

    public static DetectedArchiveKind DetectArchiveKind(string archiveFilePath, string? displayFileName = null)
    {
        // Fast path -1: standalone legacy .xnb replacement file
        if (IsStandaloneXnbFile(archiveFilePath, displayFileName))
            return DetectedArchiveKind.LegacyXnbMod;

        // Fast path 0: direct Mod Profile .json share file or standalone translation .json file
        try
        {
            var fi = new FileInfo(archiveFilePath);
            if (fi.Exists && fi.Length <= 2 * 1024 * 1024)
            {
                string raw = File.ReadAllText(archiveFilePath);
                if (ModProfileService.IsProfileShareJsonContent(raw))
                    return DetectedArchiveKind.ModProfile;
            }
            if (ModTranslationService.IsStandaloneTranslationJsonFile(archiveFilePath, displayFileName))
                return DetectedArchiveKind.ModTranslation;
        }
        catch { }

        // Fast path: inspect ZIP entry list in memory without extracting
        try
        {
            using var zip = ZipFile.OpenRead(archiveFilePath);
            var names = zip.Entries
                .Where(e => !string.IsNullOrEmpty(e.Name))
                .Select(e => e.FullName.Replace('\\', '/').TrimStart('/'))
                .ToList();

            // Check resdw-backup.json metadata hint first if present
            var metaEntry = zip.GetEntry("resdw-backup.json");
            if (metaEntry != null)
            {
                try
                {
                    using var sr = new StreamReader(metaEntry.Open());
                    var obj = JObject.Parse(sr.ReadToEnd());
                    string? type = obj["type"]?.ToString()?.Trim().ToLowerInvariant();
                    if (type == "save") return DetectedArchiveKind.Save;
                    if (type == "mod") return DetectedArchiveKind.Mod;
                }
                catch { }
            }

            // Check if ZIP contains a resdw-mod-profile json file
            foreach (var entry in zip.Entries.Where(e => e.Name.EndsWith(".json", StringComparison.OrdinalIgnoreCase) && e.Length <= 512 * 1024))
            {
                try
                {
                    using var sr = new StreamReader(entry.Open());
                    if (ModProfileService.IsProfileShareJsonContent(sr.ReadToEnd()))
                        return DetectedArchiveKind.ModProfile;
                }
                catch { }
            }

            if (ModTranslationService.IsTranslationOverlayEntryList(names, rel =>
            {
                var e = zip.Entries.FirstOrDefault(x => x.FullName.Replace('\\', '/').TrimStart('/').Equals(rel, StringComparison.OrdinalIgnoreCase));
                if (e == null || e.Length > 512 * 1024) return null;
                try { using var sr = new StreamReader(e.Open()); return sr.ReadToEnd(); } catch { return null; }
            }))
                return DetectedArchiveKind.ModTranslation;

            return ClassifyEntryPaths(names);
        }
        catch
        {
            // Fast path 2: inspect RAR (RAR4 / RAR5) entries in memory without extracting
            if (ArchiveExtractor.TryInspectRarEntries(
                archiveFilePath,
                out var rarPaths,
                out string? rarBackupType,
                out string? rarProfileJson,
                ModProfileService.IsProfileShareJsonContent))
            {
                if (rarBackupType == "save") return DetectedArchiveKind.Save;
                if (rarBackupType == "mod") return DetectedArchiveKind.Mod;
                if (!string.IsNullOrWhiteSpace(rarProfileJson)) return DetectedArchiveKind.ModProfile;
                if (ModTranslationService.IsTranslationOverlayEntryList(rarPaths))
                    return DetectedArchiveKind.ModTranslation;
                return ClassifyEntryPaths(rarPaths);
            }

            // Fallback for .7z or non-standard archives: inspect via staging extraction
            string probeDir = Path.Combine(PathsConfig.StagingDir, $"probe-{Guid.NewGuid():N}");
            Directory.CreateDirectory(probeDir);
            try
            {
                if (ArchiveExtractor.ExtractSafe(archiveFilePath, probeDir) > 0)
                {
                    var relPaths = Directory.EnumerateFiles(probeDir, "*", SearchOption.AllDirectories)
                        .Select(f => Path.GetRelativePath(probeDir, f).Replace('\\', '/'))
                        .ToList();
                    if (ModTranslationService.IsTranslationOverlayEntryList(relPaths, rel =>
                    {
                        string full = PathsConfig.ResolveSafeChild(probeDir, rel);
                        return File.Exists(full) ? File.ReadAllText(full) : null;
                    }))
                        return DetectedArchiveKind.ModTranslation;
                    return ClassifyEntryPaths(relPaths);
                }
            }
            catch { }
            finally
            {
                try { if (Directory.Exists(probeDir)) Directory.Delete(probeDir, recursive: true); } catch { }
            }
            return DetectedArchiveKind.Unknown;
        }
    }

    private static DetectedArchiveKind ClassifyEntryPaths(List<string> paths)
    {
        if (paths.Count == 0) return DetectedArchiveKind.Unknown;

        bool hasSmapiDll = paths.Any(p =>
            Path.GetFileName(p).Equals("StardewModdingAPI.dll", StringComparison.OrdinalIgnoreCase));
        if (hasSmapiDll)
            return DetectedArchiveKind.SmapiCore;

        bool hasSaveInfo = paths.Any(p =>
            Path.GetFileName(p).Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase));
        if (hasSaveInfo)
            return DetectedArchiveKind.Save;

        bool hasManifest = paths.Any(p =>
            Path.GetFileName(p).Equals("manifest.json", StringComparison.OrdinalIgnoreCase));
        if (hasManifest)
            return DetectedArchiveKind.Mod;

        bool hasPluginInfo = paths.Any(p =>
            Path.GetFileName(p).Equals("info.json", StringComparison.OrdinalIgnoreCase));
        bool hasSharedLib = paths.Any(p =>
            Path.GetFileName(p).Equals("SDWModFixes.Shared.dll", StringComparison.OrdinalIgnoreCase));
        bool hasDll = paths.Any(p =>
            p.EndsWith(".dll", StringComparison.OrdinalIgnoreCase));

        if (hasSharedLib || (hasPluginInfo && hasDll) || hasDll)
            return DetectedArchiveKind.ModFix;

        bool hasXnb = paths.Any(p =>
            p.EndsWith(".xnb", StringComparison.OrdinalIgnoreCase));
        if (hasXnb)
            return DetectedArchiveKind.LegacyXnbMod;

        return DetectedArchiveKind.Unknown;
    }

    public static string GetKindDisplayName(DetectedArchiveKind kind) => kind switch
    {
        DetectedArchiveKind.Mod => "游戏模组",
        DetectedArchiveKind.Save => "游戏存档",
        DetectedArchiveKind.ModFix => "兼容补丁",
        DetectedArchiveKind.SmapiCore => "SMAPI 核心",
        DetectedArchiveKind.ModProfile => "模组方案",
        DetectedArchiveKind.ModTranslation => "模组汉化包",
        DetectedArchiveKind.LegacyXnbMod => "旧版 XNB 替换包",
        _ => "未知类型"
    };

    public static DetectedArchiveKind ParseExpectedKind(string? kind) => (kind ?? "").Trim().ToLowerInvariant() switch
    {
        "mod" => DetectedArchiveKind.Mod,
        "save" => DetectedArchiveKind.Save,
        "modfix" => DetectedArchiveKind.ModFix,
        "smapi" => DetectedArchiveKind.SmapiCore,
        "profile" => DetectedArchiveKind.ModProfile,
        _ => DetectedArchiveKind.Unknown // "auto"
    };

    public static ArchiveImportResult ImportSmart(
        string archiveFilePath,
        string? expectedKindStr,
        Action<string, int, int, int>? onProgress = null,
        string? displayFileName = null)
    {
        var expected = ParseExpectedKind(expectedKindStr);
        onProgress?.Invoke("正在识别压缩包类型…", 26, 0, 0);
        var detected = DetectArchiveKind(archiveFilePath, displayFileName);

        if (detected == DetectedArchiveKind.LegacyXnbMod)
        {
            string source = string.IsNullOrWhiteSpace(displayFileName)
                ? Path.GetFileName(archiveFilePath)
                : displayFileName;
            throw new LegacyXnbModException(source, LegacyXnbRejectMessage);
        }

        if (detected == DetectedArchiveKind.Unknown)
        {
            string hint = expected != DetectedArchiveKind.Unknown
                ? $"未在压缩包内找到有效的{GetKindDisplayName(expected)}文件"
                : "无法识别压缩包内容（未检测到模组、汉化包、存档、补丁或 SMAPI 核心）";
            throw new InvalidOperationException(hint);
        }

        bool rerouted = expected != DetectedArchiveKind.Unknown
            && expected != detected
            && !(expected == DetectedArchiveKind.Mod && detected == DetectedArchiveKind.ModTranslation);

        switch (detected)
        {
            case DetectedArchiveKind.Save:
            {
                var (imported, skipped, invalidSaves) = SaveService.ImportSaveZipDetailed(archiveFilePath, overwriteExisting: false, onProgress);
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = imported,
                    SkippedCount = skipped,
                    Detail = invalidSaves.Count > 0
                        ? $"已跳过缺少主文件的存档：{string.Join("、", invalidSaves)}"
                        : string.Empty
                };
            }
            case DetectedArchiveKind.ModFix:
            {
                int n = ModFixService.InstallFixArchive(archiveFilePath, onProgress);
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = n
                };
            }
            case DetectedArchiveKind.SmapiCore:
            {
                onProgress?.Invoke("正在解压并安装 SMAPI 核心…", 45, 0, 0);
                string ver = SmapiCoreManager.InstallSmapiCoreArchive(archiveFilePath, msg => onProgress?.Invoke(msg, 75, 0, 0));
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = 1,
                    Detail = ver
                };
            }
            case DetectedArchiveKind.ModProfile:
            {
                onProgress?.Invoke("正在解析并导入模组方案…", 45, 0, 0);
                var imp = ModProfileService.ImportProfileFromFile(archiveFilePath);
                string summary;
                if (imp.InstalledBundledModCount > 0)
                {
                    string cfgNote = imp.ConfigPreservedCount > 0 ? $"，保留原配置 {imp.ConfigPreservedCount} 个" : "";
                    summary = imp.MissingCount > 0
                        ? $"「{imp.Profile.Name}」（已安装 {imp.InstalledBundledModCount} 个模组{cfgNote}，另缺 {imp.MissingCount} 个）"
                        : $"「{imp.Profile.Name}」（已自动装齐 {imp.InstalledBundledModCount} 个模组{cfgNote}）";
                }
                else
                {
                    summary = imp.MissingCount > 0
                        ? $"「{imp.Profile.Name}」（本机已有 {imp.MatchedCount} 个，缺 {imp.MissingCount} 个未装）"
                        : $"「{imp.Profile.Name}」（本机已装齐 {imp.MatchedCount} 个模组）";
                }
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = 1,
                    ConfigPreservedCount = imp.ConfigPreservedCount,
                    Detail = summary,
                    ProfileImportResult = imp
                };
            }
            case DetectedArchiveKind.ModTranslation:
            {
                onProgress?.Invoke("正在解析并校验汉化文件…", 40, 0, 0);
                var staged = ModTranslationService.StageTranslationPackage(
                    archiveFilePath,
                    displayFileName,
                    (done, total) =>
                    {
                        int pct = total > 0 ? 35 + (int)Math.Round(done * 40.0 / total) : 55;
                        onProgress?.Invoke("正在解压汉化包…", Math.Clamp(pct, 35, 75), done, total);
                    });

                onProgress?.Invoke("正在匹配已安装的模组…", 82, 0, 0);
                var installedMods = ModService.ScanInstalledMods(ensureDirectories: true).Mods;
                var (candidates, isHighConfidence) = ModTranslationService.MatchInstalledMods(staged, installedMods);

                if (candidates.Count == 0)
                {
                    staged.Dispose();
                    throw new InvalidOperationException("请先安装对应的 Mod 本体，再导入汉化包。");
                }

                if (isHighConfidence)
                {
                    var top = candidates[0];
                    var targetMod = installedMods
                        .Where(m => !m.Broken && m.UniqueId.Equals(top.UniqueId, StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(m => m.Enabled)
                        .First();
                    onProgress?.Invoke($"正在为「{top.DisplayName}」应用汉化…", 92, 0, 0);
                    var applied = ModTranslationService.ApplyStagedTranslation(staged, targetMod);
                    return new ArchiveImportResult
                    {
                        DetectedKind = DetectedArchiveKind.ModTranslation,
                        AutoRerouted = false,
                        ItemCount = 1,
                        Detail = $"「{applied.TargetName}」"
                    };
                }

                string pendingId = ModTranslationService.RegisterPendingTranslation(staged);
                return new ArchiveImportResult
                {
                    DetectedKind = DetectedArchiveKind.ModTranslation,
                    AutoRerouted = false,
                    ItemCount = 0,
                    PendingTranslation = new PendingTranslationPromptDto
                    {
                        PendingId = pendingId,
                        SourceName = staged.SourceName,
                        FileCount = staged.RelativeFiles.Count,
                        Candidates = candidates
                    }
                };
            }
            case DetectedArchiveKind.Mod:
            default:
            {
                var summary = ModService.InstallModArchiveDetailed(archiveFilePath, onProgress);
                onProgress?.Invoke("正在同步当前模组方案…", 96, 0, 0);
                ModProfileService.SyncActiveProfileAfterManualToggle();
                return new ArchiveImportResult
                {
                    DetectedKind = DetectedArchiveKind.Mod,
                    AutoRerouted = rerouted,
                    ItemCount = summary.InstalledCount,
                    ConfigPreservedCount = summary.ConfigPreservedCount,
                    TranslationReappliedCount = summary.TranslationReappliedCount
                };
            }
        }
    }
}
