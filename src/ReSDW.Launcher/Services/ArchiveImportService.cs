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
    ModProfile
}

public sealed class ArchiveImportResult
{
    public DetectedArchiveKind DetectedKind { get; init; }
    public bool AutoRerouted { get; init; }
    public int ItemCount { get; init; }
    public int SkippedCount { get; init; }
    public int ConfigPreservedCount { get; init; }
    public string Detail { get; init; } = string.Empty;
    public ModProfileImportResult? ProfileImportResult { get; init; }
}

/// <summary>
/// Inspects archive contents (.zip / .7z) before installation to prevent misplacing plugins/saves/SMAPI
/// into the wrong directory, and enables smart auto-routing for both explicit and external-share imports.
/// </summary>
public static class ArchiveImportService
{
    public static DetectedArchiveKind DetectArchiveKind(string archiveFilePath)
    {
        // Fast path 0: direct Mod Profile .json share file
        try
        {
            var fi = new FileInfo(archiveFilePath);
            if (fi.Exists && fi.Length <= 2 * 1024 * 1024)
            {
                string raw = File.ReadAllText(archiveFilePath);
                if (ModProfileService.IsProfileShareJsonContent(raw))
                    return DetectedArchiveKind.ModProfile;
            }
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

            return ClassifyEntryPaths(names);
        }
        catch
        {
            // Fallback for .7z or non-standard archives: inspect via staging extraction
            string probeDir = Path.Combine(PathsConfig.StagingDir, $"probe-{Guid.NewGuid():N}");
            Directory.CreateDirectory(probeDir);
            try
            {
                if (NativeCoreInterop.TryExtractArchive(archiveFilePath, probeDir, out _, out _))
                {
                    var relPaths = Directory.EnumerateFiles(probeDir, "*", SearchOption.AllDirectories)
                        .Select(f => Path.GetRelativePath(probeDir, f).Replace('\\', '/'))
                        .ToList();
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

        return DetectedArchiveKind.Unknown;
    }

    public static string GetKindDisplayName(DetectedArchiveKind kind) => kind switch
    {
        DetectedArchiveKind.Mod => "游戏模组",
        DetectedArchiveKind.Save => "游戏存档",
        DetectedArchiveKind.ModFix => "兼容补丁",
        DetectedArchiveKind.SmapiCore => "SMAPI 核心",
        DetectedArchiveKind.ModProfile => "模组方案",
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

    public static ArchiveImportResult ImportSmart(string archiveFilePath, string? expectedKindStr)
    {
        var expected = ParseExpectedKind(expectedKindStr);
        var detected = DetectArchiveKind(archiveFilePath);

        if (detected == DetectedArchiveKind.Unknown)
        {
            string hint = expected != DetectedArchiveKind.Unknown
                ? $"未在压缩包内找到有效的{GetKindDisplayName(expected)}文件"
                : "无法识别压缩包内容（未检测到模组、存档、补丁或 SMAPI 核心）";
            throw new InvalidOperationException(hint);
        }

        bool rerouted = expected != DetectedArchiveKind.Unknown && expected != detected;

        switch (detected)
        {
            case DetectedArchiveKind.Save:
            {
                var (imported, skipped) = SaveService.ImportSaveZip(archiveFilePath, overwriteExisting: false);
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = imported,
                    SkippedCount = skipped
                };
            }
            case DetectedArchiveKind.ModFix:
            {
                int n = ModFixService.InstallFixArchive(archiveFilePath);
                return new ArchiveImportResult
                {
                    DetectedKind = detected,
                    AutoRerouted = rerouted,
                    ItemCount = n
                };
            }
            case DetectedArchiveKind.SmapiCore:
            {
                string ver = SmapiCoreManager.InstallSmapiCoreArchive(archiveFilePath);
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
            case DetectedArchiveKind.Mod:
            default:
            {
                var summary = ModService.InstallModArchiveDetailed(archiveFilePath);
                ModProfileService.SyncActiveProfileAfterManualToggle();
                return new ArchiveImportResult
                {
                    DetectedKind = DetectedArchiveKind.Mod,
                    AutoRerouted = rerouted,
                    ItemCount = summary.InstalledCount,
                    ConfigPreservedCount = summary.ConfigPreservedCount
                };
            }
        }
    }
}
