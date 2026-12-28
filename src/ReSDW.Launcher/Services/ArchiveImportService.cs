using System.IO.Compression;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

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
    ModPortrait,
    ModOverlay,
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
    public List<PendingTranslationPromptDto> PendingTranslations { get; init; } = new();
    public List<string> AppliedTranslations { get; init; } = new();
}

/// <summary>
/// Inspects archive contents (.zip / .7z) before installation to prevent misplacing plugins/saves/SMAPI
/// into the wrong directory, and enables smart auto-routing for both explicit and external-share imports.
/// </summary>
public static class ArchiveImportService
{
    public static string LegacyXnbRejectMessage =>
        HostStrings.Get("import.legacyXnb");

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
            if (ModTranslationService.IsStandaloneTranslationJsonFile(archiveFilePath, displayFileName)
                || ModTranslationService.IsStandaloneAssetOverlayFile(archiveFilePath, displayFileName))
                return DetectedArchiveKind.ModTranslation;
        }
        catch { }

        // Fast path: inspect ZIP entry list in memory without extracting
        try
        {
            using var zip = ZipFile.OpenRead(archiveFilePath);
            if (zip.GetEntry("resdw-profile.json") != null || zip.GetEntry("Extras/resdw-extras.json") != null)
                return DetectedArchiveKind.ModProfile;
            var names = zip.Entries
                .Where(e => !string.IsNullOrEmpty(e.Name) && !e.FullName.Replace('\\', '/').StartsWith("Extras/", StringComparison.OrdinalIgnoreCase))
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

            if (IsPortraitPackEntryList(names))
                return DetectedArchiveKind.ModPortrait;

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
                if (rarPaths.Any(path => path.Equals("resdw-profile.json", StringComparison.OrdinalIgnoreCase) ||
                    path.Equals("Extras/resdw-extras.json", StringComparison.OrdinalIgnoreCase)))
                    return DetectedArchiveKind.ModProfile;
                if (rarBackupType == "save") return DetectedArchiveKind.Save;
                if (rarBackupType == "mod") return DetectedArchiveKind.Mod;
                if (!string.IsNullOrWhiteSpace(rarProfileJson)) return DetectedArchiveKind.ModProfile;
                if (IsPortraitPackEntryList(rarPaths))
                    return DetectedArchiveKind.ModPortrait;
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
                    if (IsPortraitPackEntryList(relPaths))
                        return DetectedArchiveKind.ModPortrait;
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

    private static readonly HashSet<string> StandardPortraitNpcNames = new(StringComparer.OrdinalIgnoreCase)
    {
        "Abigail", "Alex", "Caroline", "Clint", "Demetrius", "Dwarf", "Elliott", "Emily",
        "Evelyn", "George", "Gus", "Haley", "Harvey", "Jas", "Jodi", "Kent", "Krobus",
        "Leah", "Leo", "Lewis", "Linus", "Marnie", "Maru", "Pam", "Penny", "Pierre",
        "Robin", "Sam", "Sandy", "Sebastian", "Shane", "Vincent", "Willy", "Wizard"
    };

    /// <summary>
    /// Detects standalone Portraiture HD portrait packs (no manifest.json/.dll/i18n, pure PNG portraits
    /// under Portraits/ or matching standard Stardew Valley NPC portrait filenames).
    /// </summary>
    public static bool IsPortraitPackEntryList(IReadOnlyCollection<string> paths)
    {
        if (paths.Count == 0) return false;

        int pngCount = 0;
        int portraitPathPngCount = 0;
        int npcNamedPngCount = 0;

        foreach (string raw in paths)
        {
            string norm = raw.Replace('\\', '/').Trim('/');
            if (string.IsNullOrEmpty(norm)) continue;
            string fileName = Path.GetFileName(norm);
            if (fileName.StartsWith('.') || norm.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase))
                continue;

            // Any SMAPI mod, plugin, save, XNB, or i18n JSON disqualifies standalone portrait pack.
            if (fileName.Equals("manifest.json", StringComparison.OrdinalIgnoreCase)
                || fileName.Equals("info.json", StringComparison.OrdinalIgnoreCase)
                || fileName.Equals("SaveGameInfo", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".dll", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".xnb", StringComparison.OrdinalIgnoreCase))
                return false;

            if (norm.Contains("/i18n/", StringComparison.OrdinalIgnoreCase)
                || norm.StartsWith("i18n/", StringComparison.OrdinalIgnoreCase)
                || norm.Contains("/Tilesheets/", StringComparison.OrdinalIgnoreCase)
                || norm.Contains("/Maps/", StringComparison.OrdinalIgnoreCase)
                || norm.Contains("/LooseSprites/", StringComparison.OrdinalIgnoreCase))
                return false;

            if (fileName.EndsWith(".png", StringComparison.OrdinalIgnoreCase))
            {
                pngCount++;
                if (norm.StartsWith("Portraits/", StringComparison.OrdinalIgnoreCase)
                    || norm.Contains("/Portraits/", StringComparison.OrdinalIgnoreCase))
                {
                    portraitPathPngCount++;
                }

                string stem = Path.GetFileNameWithoutExtension(fileName);
                int sep = stem.IndexOf('_');
                string baseNpc = sep > 0 ? stem[..sep] : stem;
                if (StandardPortraitNpcNames.Contains(baseNpc))
                    npcNamedPngCount++;
            }
            else if (fileName.EndsWith(".tmx", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".tbin", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".wav", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".ogg", StringComparison.OrdinalIgnoreCase)
                || fileName.EndsWith(".json", StringComparison.OrdinalIgnoreCase))
            {
                // Ignore harmless metadata/doc files; real game assets/json indicate a general overlay/translation.
                if (!fileName.Equals("portrait.json", StringComparison.OrdinalIgnoreCase))
                    return false;
            }
        }

        if (pngCount == 0) return false;
        return portraitPathPngCount > 0 || npcNamedPngCount >= 2;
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
        DetectedArchiveKind.Mod => HostStrings.Get("import.mod"),
        DetectedArchiveKind.Save => HostStrings.Get("import.save"),
        DetectedArchiveKind.ModFix => HostStrings.Get("import.patch"),
        DetectedArchiveKind.SmapiCore => HostStrings.Get("import.core"),
        DetectedArchiveKind.ModProfile => HostStrings.Get("import.profile"),
        DetectedArchiveKind.ModTranslation => HostStrings.Get("import.translation"),
        DetectedArchiveKind.ModPortrait => HostStrings.Get("import.portrait"),
        DetectedArchiveKind.ModOverlay => HostStrings.Get("import.overlay"),
        DetectedArchiveKind.LegacyXnbMod => HostStrings.Get("import.xnb"),
        _ => HostStrings.Get("import.unknown")
    };

    public static DetectedArchiveKind ParseExpectedKind(string? kind) => (kind ?? "").Trim().ToLowerInvariant() switch
    {
        "mod" => DetectedArchiveKind.Mod,
        "save" => DetectedArchiveKind.Save,
        "modfix" => DetectedArchiveKind.ModFix,
        "smapi" => DetectedArchiveKind.SmapiCore,
        "profile" => DetectedArchiveKind.ModProfile,
        "mod_translation" => DetectedArchiveKind.ModTranslation,
        "mod_portrait" => DetectedArchiveKind.ModPortrait,
        "mod_overlay" => DetectedArchiveKind.ModOverlay,
        _ => DetectedArchiveKind.Unknown // "auto"
    };

    public static ArchiveImportResult ImportSmart(
        string archiveFilePath,
        string? expectedKindStr,
        Action<string, int, int, int>? onProgress = null,
        string? displayFileName = null)
    {
        var expected = ParseExpectedKind(expectedKindStr);
        if (string.Equals(expectedKindStr, "mod_portrait", StringComparison.OrdinalIgnoreCase))
        {
            string? packName = PortraitureService.PeekPendingPortraitPackName();
            var portraitRes = PortraitureService.ImportPortraitPackage(archiveFilePath, displayFileName, packName, onProgress);
            return new ArchiveImportResult
            {
                DetectedKind = portraitRes.InstalledAsMod ? DetectedArchiveKind.Mod : DetectedArchiveKind.ModPortrait,
                AutoRerouted = false,
                ItemCount = portraitRes.ItemCount,
                ConfigPreservedCount = portraitRes.ConfigPreservedCount,
                TranslationReappliedCount = portraitRes.TranslationReappliedCount,
                Detail = portraitRes.Detail
            };
        }

        if (string.Equals(expectedKindStr, "mod_overlay", StringComparison.OrdinalIgnoreCase))
        {
            var directTarget = ModTranslationService.PeekPendingDirectOverlayTarget()
                ?? throw new InvalidOperationException(HostStrings.Get("translation.expired"));
            var scan = ModService.ScanInstalledMods(ensureDirectories: true);
            var targetMod = scan.Mods
                .Where(m => !m.Broken && m.UniqueId.Equals(directTarget.UniqueId, StringComparison.OrdinalIgnoreCase))
                .OrderByDescending(m => m.Enabled)
                .FirstOrDefault()
                ?? throw new InvalidOperationException(HostStrings.Get("translation.removed"));

            var staged = ModTranslationService.StageTranslationPackage(
                archiveFilePath,
                displayFileName,
                onExtractProgress: (done, total) =>
                {
                    int pct = total > 0 ? 28 + (int)Math.Round(Math.Min(1.0, (double)done / total) * 65.0) : 55;
                    onProgress?.Invoke(HostStrings.Get("import.translation"), pct, done, total);
                });
            var applied = ModTranslationService.ApplyStagedTranslation(staged, targetMod, directTarget.TargetSubdir);
            return new ArchiveImportResult
            {
                DetectedKind = DetectedArchiveKind.ModOverlay,
                AutoRerouted = false,
                ItemCount = applied.FileCount,
                Detail = applied.TargetName
            };
        }

        onProgress?.Invoke(HostStrings.Get("import.detecting"), 26, 0, 0);
        var detected = string.Equals(expectedKindStr, "mod_translation", StringComparison.OrdinalIgnoreCase)
            ? DetectedArchiveKind.ModTranslation
            : DetectArchiveKind(archiveFilePath, displayFileName);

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
                ? HostStrings.Format("import.missing", GetKindDisplayName(expected))
                : HostStrings.Get("import.unrecognized");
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
                        ? HostStrings.Format("import.skipped", string.Join(HostStrings.Get("import.separator"), invalidSaves))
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
                onProgress?.Invoke(HostStrings.Get("import.coreProgress"), 45, 0, 0);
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
                onProgress?.Invoke(HostStrings.Get("import.profileProgress"), 45, 0, 0);
                var imp = ModProfileService.ImportProfileFromFile(archiveFilePath, onProgress);
                string summary;
                if (imp.InstalledBundledModCount > 0)
                {
                    string cfgNote = imp.ConfigPreservedCount > 0 ? HostStrings.Format("import.configs", imp.ConfigPreservedCount) : "";
                    summary = imp.MissingCount > 0
                        ? HostStrings.Format("import.partial", imp.Profile.Name, imp.InstalledBundledModCount, cfgNote, imp.MissingCount)
                        : HostStrings.Format("import.complete", imp.Profile.Name, imp.InstalledBundledModCount, cfgNote);
                }
                else
                {
                    summary = imp.MissingCount > 0
                        ? HostStrings.Format("import.matched", imp.Profile.Name, imp.MatchedCount, imp.MissingCount)
                        : HostStrings.Format("import.existing", imp.Profile.Name, imp.MatchedCount);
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
            case DetectedArchiveKind.ModPortrait:
            {
                var portraitRes = PortraitureService.ImportPortraitPackage(archiveFilePath, displayFileName, null, onProgress);
                return new ArchiveImportResult
                {
                    DetectedKind = portraitRes.InstalledAsMod ? DetectedArchiveKind.Mod : DetectedArchiveKind.ModPortrait,
                    AutoRerouted = rerouted,
                    ItemCount = portraitRes.ItemCount,
                    ConfigPreservedCount = portraitRes.ConfigPreservedCount,
                    TranslationReappliedCount = portraitRes.TranslationReappliedCount,
                    Detail = portraitRes.Detail
                };
            }
            case DetectedArchiveKind.ModTranslation:
            {
                onProgress?.Invoke(HostStrings.Get("import.validating"), 40, 0, 0);
                var stagedList = ModTranslationService.StageTranslationPackages(
                    archiveFilePath,
                    displayFileName,
                    (done, total) =>
                    {
                        int pct = total > 0 ? 35 + (int)Math.Round(done * 40.0 / total) : 55;
                        onProgress?.Invoke(HostStrings.Get("import.extracting"), Math.Clamp(pct, 35, 75), done, total);
                    });

                onProgress?.Invoke(HostStrings.Get("import.matching"), 82, 0, 0);
                var installedMods = ModService.ScanInstalledMods(ensureDirectories: true).Mods;
                var appliedNames = new List<string>();
                var pendingList = new List<PendingTranslationPromptDto>();

                try
                {
                    for (int idx = 0; idx < stagedList.Count; idx++)
                    {
                        var staged = stagedList[idx];
                        var (candidates, isHighConfidence) = ModTranslationService.MatchInstalledMods(staged, installedMods);
                        if (candidates.Count == 0)
                        {
                            staged.Dispose();
                            continue;
                        }

                        if (isHighConfidence)
                        {
                            var top = candidates[0];
                            var targetMod = installedMods
                                .Where(m => !m.Broken && m.UniqueId.Equals(top.UniqueId, StringComparison.OrdinalIgnoreCase))
                                .OrderByDescending(m => m.Enabled)
                                .First();
                            int pct = stagedList.Count > 1
                                ? 84 + (int)Math.Round(((idx + 1.0) / stagedList.Count) * 14.0)
                                : 92;
                            onProgress?.Invoke(HostStrings.Format("import.applying", top.DisplayName), pct, 0, 0);
                            var applied = ModTranslationService.ApplyStagedTranslation(staged, targetMod);
                            appliedNames.Add($"「{applied.TargetName}」");
                        }
                        else
                        {
                            string pendingId = ModTranslationService.RegisterPendingTranslation(staged);
                            pendingList.Add(new PendingTranslationPromptDto
                            {
                                PendingId = pendingId,
                                SourceName = staged.SourceName,
                                FileCount = staged.RelativeFiles.Count,
                                Candidates = candidates
                            });
                        }
                    }
                }
                catch
                {
                    foreach (var remaining in stagedList)
                        remaining.Dispose();
                    throw;
                }

                if (appliedNames.Count == 0 && pendingList.Count == 0)
                    throw new InvalidOperationException(HostStrings.Get("import.installFirst"));

                return new ArchiveImportResult
                {
                    DetectedKind = DetectedArchiveKind.ModTranslation,
                    AutoRerouted = false,
                    ItemCount = appliedNames.Count,
                    Detail = appliedNames.Count > 0
                        ? string.Join(HostStrings.Get("import.separator"), appliedNames)
                        : string.Empty,
                    AppliedTranslations = appliedNames,
                    PendingTranslation = pendingList.FirstOrDefault(),
                    PendingTranslations = pendingList
                };
            }
            case DetectedArchiveKind.Mod:
            default:
            {
                var summary = ModService.InstallModArchiveDetailed(archiveFilePath, onProgress);
                onProgress?.Invoke(HostStrings.Get("import.sync"), 96, 0, 0);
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
