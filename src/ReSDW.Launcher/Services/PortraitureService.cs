using System.Text.RegularExpressions;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

/// <summary>
/// First-party manager for Platonymous.Portraiture HD portrait packs under
/// <c>Mods/Portraiture/Portraits/&lt;PackName&gt;/</c>.
/// Keeps portrait packs independent of Mod translation overlays, supports listing/deleting packs,
/// prevents single PNGs from landing in the unreadable Portraits/ root, and preserves packs across
/// Portraiture upgrades.
/// </summary>
public static class PortraitureService
{
    public const string PortraitureUniqueId = "Platonymous.Portraiture";
    public const string PortraitureNexusUrl = "https://www.nexusmods.com/stardewvalley/mods/999?tab=files";

    private static readonly object PendingLock = new();
    private static string? _pendingPackName;
    private static DateTime _pendingExpiresAtUtc = DateTime.MinValue;

    public sealed record PortraitPackInfo(string Name, int ImageCount);

    public sealed record PortraitImportResult(bool InstalledAsMod, int ItemCount, string Detail, int ConfigPreservedCount = 0, int TranslationReappliedCount = 0);

    public static void SetPendingPortraitPackName(string? packName)
    {
        lock (PendingLock)
        {
            _pendingPackName = string.IsNullOrWhiteSpace(packName) ? null : SanitizePackName(packName);
            _pendingExpiresAtUtc = DateTime.UtcNow.AddMinutes(10);
        }
    }

    public static string? PeekPendingPortraitPackName()
    {
        lock (PendingLock)
        {
            if (DateTime.UtcNow > _pendingExpiresAtUtc)
            {
                _pendingPackName = null;
                return null;
            }
            return _pendingPackName;
        }
    }

    public static void ClearPendingPortraitPackName()
    {
        lock (PendingLock)
        {
            _pendingPackName = null;
            _pendingExpiresAtUtc = DateTime.MinValue;
        }
    }

    public static ModItemDto? FindPortraitureMod()
    {
        var scan = ModService.ScanInstalledMods(ensureDirectories: true);
        return scan.Mods
            .Where(m => !m.Broken && m.UniqueId.Equals(PortraitureUniqueId, StringComparison.OrdinalIgnoreCase))
            .OrderByDescending(m => m.Enabled)
            .FirstOrDefault();
    }

    public static object GetStatus()
    {
        var mod = FindPortraitureMod();
        if (mod == null || !Directory.Exists(mod.FolderPath))
        {
            return new
            {
                installed = false,
                enabled = false,
                packs = Array.Empty<object>()
            };
        }

        string portraitsRoot = Path.Combine(mod.FolderPath, "Portraits");
        var packs = new List<object>();
        if (Directory.Exists(portraitsRoot))
        {
            foreach (string dir in Directory.EnumerateDirectories(portraitsRoot)
                .OrderBy(d => Path.GetFileName(d), StringComparer.OrdinalIgnoreCase))
            {
                string name = Path.GetFileName(dir);
                if (string.IsNullOrWhiteSpace(name) || name.StartsWith('.')) continue;
                int count = 0;
                try
                {
                    count = Directory.EnumerateFiles(dir, "*.png", SearchOption.AllDirectories).Count();
                }
                catch { }
                packs.Add(new { name, imageCount = count });
            }
        }

        return new
        {
            installed = true,
            enabled = mod.Enabled,
            folderPath = mod.FolderPath,
            packs
        };
    }

    public static void DeletePack(string packName)
    {
        var mod = FindPortraitureMod()
            ?? throw new InvalidOperationException(HostStrings.Get("portrait.notInstalled"));
        string clean = (packName ?? "").Trim();
        if (string.IsNullOrEmpty(clean) || clean.Contains('/') || clean.Contains('\\') || clean == "." || clean == "..")
            throw new ArgumentException(HostStrings.Get("portrait.invalidPack"));

        string portraitsRoot = Path.Combine(mod.FolderPath, "Portraits");
        string targetDir = PathsConfig.ResolveSafeChild(portraitsRoot, clean);
        if (Directory.Exists(targetDir))
        {
            Directory.Delete(targetDir, recursive: true);
            PathsConfig.AppendLauncherLog($"Deleted Portraiture pack '{clean}'");
        }
    }

    /// <summary>
    /// Imports an archive or loose PNG file into Portraiture's <c>Portraits/&lt;PackName&gt;/</c>.
    /// If the archive contains a <c>manifest.json</c> (CP / Portraiture content pack), transparently
    /// installs it as a standard SMAPI Mod instead.
    /// </summary>
    public static PortraitImportResult ImportPortraitPackage(
        string archiveOrPngPath,
        string? displayFileName,
        string? preferredPackName,
        Action<string, int, int, int>? onProgress = null)
    {
        string sourceName = string.IsNullOrWhiteSpace(displayFileName)
            ? Path.GetFileName(archiveOrPngPath)
            : displayFileName.Trim();

        // Standard CP / Portraiture content packs (with manifest.json) install directly into Mods/.
        if (!sourceName.EndsWith(".png", StringComparison.OrdinalIgnoreCase)
            && ArchiveImportService.DetectArchiveKind(archiveOrPngPath, sourceName) == DetectedArchiveKind.Mod)
        {
            var modImport = ModService.InstallModArchiveDetailed(archiveOrPngPath, onProgress);
            ModProfileService.SyncActiveProfileAfterManualToggle();
            return new PortraitImportResult(
                InstalledAsMod: true,
                ItemCount: modImport.InstalledCount,
                Detail: sourceName,
                ConfigPreservedCount: modImport.ConfigPreservedCount,
                TranslationReappliedCount: modImport.TranslationReappliedCount);
        }

        var portraiture = FindPortraitureMod()
            ?? throw new InvalidOperationException(HostStrings.Get("portrait.notInstalled"));
        string portraitsRoot = Path.Combine(portraiture.FolderPath, "Portraits");
        Directory.CreateDirectory(portraitsRoot);

        // Case A: Single loose PNG (e.g. user multi-selected PNGs via SAF).
        if (sourceName.EndsWith(".png", StringComparison.OrdinalIgnoreCase))
        {
            string packName = !string.IsNullOrWhiteSpace(preferredPackName)
                ? SanitizePackName(preferredPackName)
                : "CustomPortraits";
            string destDir = PathsConfig.ResolveSafeChild(portraitsRoot, packName);
            Directory.CreateDirectory(destDir);
            string safeFile = Path.GetFileName(sourceName);
            string destFile = PathsConfig.ResolveSafeChild(destDir, safeFile);
            File.Copy(archiveOrPngPath, destFile, overwrite: true);
            PathsConfig.AppendLauncherLog($"Imported portrait PNG '{safeFile}' into Portraiture/Portraits/{packName}/");
            return new PortraitImportResult(
                InstalledAsMod: false,
                ItemCount: 1,
                Detail: HostStrings.Format("portrait.imported", packName, 1));
        }

        // Case B: Archive (.zip / .7z / .rar) containing HD portrait PNGs.
        string stagingRoot = Path.Combine(PathsConfig.StagingDir, $"portrait-{Guid.NewGuid():N}");
        string rawDir = Path.Combine(stagingRoot, "raw");
        Directory.CreateDirectory(rawDir);
        try
        {
            onProgress?.Invoke(HostStrings.Get("import.extracting"), 30, 0, 0);
            ArchiveExtractor.ExtractSafe(archiveOrPngPath, rawDir, skipEntry: null, onProgress: (done, total) =>
            {
                int pct = total > 0 ? 30 + (int)Math.Round(Math.Min(1.0, (double)done / total) * 55.0) : 55;
                onProgress?.Invoke(HostStrings.Get("import.extracting"), pct, done, total);
            });

            string contentRoot = PeelWrapperDirectory(rawDir, out string? peeledFolderName);

            // Collect all PNGs under contentRoot
            var allPngs = Directory.EnumerateFiles(contentRoot, "*.png", SearchOption.AllDirectories)
                .Where(f => !IsMacOsJunk(Path.GetRelativePath(contentRoot, f)))
                .ToList();
            if (allPngs.Count == 0)
                throw new InvalidOperationException(HostStrings.Get("portrait.noImages"));

            // If archive holds a Portraits/ folder with pack subdirectories, unwrap Portraits/
            var directSubDirs = Directory.EnumerateDirectories(contentRoot)
                .Where(d => !IsMacOsJunk(Path.GetFileName(d)))
                .ToList();
            if (directSubDirs.Count == 1
                && Path.GetFileName(directSubDirs[0]).Equals("Portraits", StringComparison.OrdinalIgnoreCase)
                && !Directory.EnumerateFiles(contentRoot, "*.png", SearchOption.TopDirectoryOnly).Any())
            {
                contentRoot = directSubDirs[0];
                peeledFolderName = null;
                directSubDirs = Directory.EnumerateDirectories(contentRoot)
                    .Where(d => !IsMacOsJunk(Path.GetFileName(d)))
                    .ToList();
            }

            // Detect multi-pack archive: multiple subdirectories each with PNGs and no root-level PNGs
            bool hasRootPngs = Directory.EnumerateFiles(contentRoot, "*.png", SearchOption.TopDirectoryOnly).Any();
            var packDirsWithPngs = directSubDirs
                .Where(d => Directory.EnumerateFiles(d, "*.png", SearchOption.AllDirectories).Any())
                .ToList();

            var installedPackNames = new List<string>();
            int totalCopied = 0;

            if (!hasRootPngs && packDirsWithPngs.Count > 1)
            {
                foreach (string srcPackDir in packDirsWithPngs)
                {
                    string packName = SanitizePackName(Path.GetFileName(srcPackDir));
                    int copied = CopyPngTree(srcPackDir, PathsConfig.ResolveSafeChild(portraitsRoot, packName));
                    if (copied > 0)
                    {
                        installedPackNames.Add(packName);
                        totalCopied += copied;
                    }
                }
            }
            else
            {
                string srcRoot = (!hasRootPngs && packDirsWithPngs.Count == 1) ? packDirsWithPngs[0] : contentRoot;
                string inferredName = (!hasRootPngs && packDirsWithPngs.Count == 1)
                    ? Path.GetFileName(packDirsWithPngs[0])
                    : (!string.IsNullOrWhiteSpace(peeledFolderName)
                        ? peeledFolderName
                        : Path.GetFileNameWithoutExtension(sourceName));
                string packName = !string.IsNullOrWhiteSpace(preferredPackName)
                    ? SanitizePackName(preferredPackName)
                    : SanitizePackName(inferredName);

                totalCopied = CopyPngTree(srcRoot, PathsConfig.ResolveSafeChild(portraitsRoot, packName));
                if (totalCopied > 0)
                    installedPackNames.Add(packName);
            }

            if (totalCopied == 0)
                throw new InvalidOperationException(HostStrings.Get("portrait.noImages"));

            string label = string.Join(", ", installedPackNames);
            PathsConfig.AppendLauncherLog($"Imported Portraiture pack(s) [{label}] ({totalCopied} PNGs)");
            return new PortraitImportResult(
                InstalledAsMod: false,
                ItemCount: totalCopied,
                Detail: HostStrings.Format("portrait.imported", label, totalCopied));
        }
        finally
        {
            try { if (Directory.Exists(stagingRoot)) Directory.Delete(stagingRoot, recursive: true); } catch { }
        }
    }

    /// <summary>
    /// Preserves all user portrait pack subdirectories under <c>Portraits/</c> when upgrading
    /// <c>Platonymous.Portraiture</c> in-place.
    /// </summary>
    public static int PreservePortraitsAcrossUpgrade(string backupModDir, string targetModDir)
    {
        try
        {
            string srcPortraits = Path.Combine(backupModDir, "Portraits");
            if (!Directory.Exists(srcPortraits)) return 0;

            string dstPortraits = Path.Combine(targetModDir, "Portraits");
            Directory.CreateDirectory(dstPortraits);

            int restored = 0;
            foreach (string srcPackDir in Directory.EnumerateDirectories(srcPortraits))
            {
                string packName = Path.GetFileName(srcPackDir);
                if (string.IsNullOrWhiteSpace(packName) || packName.StartsWith('.')) continue;
                string dstPackDir = PathsConfig.ResolveSafeChild(dstPortraits, packName);
                foreach (string srcFile in Directory.EnumerateFiles(srcPackDir, "*", SearchOption.AllDirectories))
                {
                    string rel = Path.GetRelativePath(srcPackDir, srcFile).Replace('\\', '/');
                    if (IsMacOsJunk(rel)) continue;
                    string dstFile = PathsConfig.ResolveSafeChild(dstPackDir, rel);
                    string? parent = Path.GetDirectoryName(dstFile);
                    if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                    File.Copy(srcFile, dstFile, overwrite: true);
                    restored++;
                }
            }
            return restored;
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"PreservePortraitsAcrossUpgrade warning: {ex.Message}");
            return 0;
        }
    }

    private static string PeelWrapperDirectory(string dir, out string? lastPeeledName)
    {
        lastPeeledName = null;
        string current = dir;
        for (int depth = 0; depth < 3; depth++)
        {
            var pngFiles = Directory.EnumerateFiles(current, "*.png", SearchOption.TopDirectoryOnly).ToList();
            if (pngFiles.Count > 0) break;

            var subDirs = Directory.EnumerateDirectories(current)
                .Where(d => !IsMacOsJunk(Path.GetFileName(d)))
                .ToList();
            if (subDirs.Count != 1) break;

            string child = subDirs[0];
            string childName = Path.GetFileName(child);
            if (childName.Equals("Portraits", StringComparison.OrdinalIgnoreCase))
                break;

            lastPeeledName = childName;
            current = child;
        }
        return current;
    }

    private static int CopyPngTree(string srcDir, string dstDir)
    {
        Directory.CreateDirectory(dstDir);
        int count = 0;
        foreach (string srcFile in Directory.EnumerateFiles(srcDir, "*.png", SearchOption.AllDirectories))
        {
            string rel = Path.GetRelativePath(srcDir, srcFile).Replace('\\', '/');
            if (IsMacOsJunk(rel)) continue;
            string dstFile = PathsConfig.ResolveSafeChild(dstDir, rel);
            string? parent = Path.GetDirectoryName(dstFile);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
            File.Copy(srcFile, dstFile, overwrite: true);
            count++;
        }
        return count;
    }

    private static bool IsMacOsJunk(string rel)
    {
        string norm = rel.Replace('\\', '/');
        return norm.StartsWith("__MACOSX/", StringComparison.OrdinalIgnoreCase)
            || norm.Equals("__MACOSX", StringComparison.OrdinalIgnoreCase)
            || Path.GetFileName(norm).StartsWith("._", StringComparison.Ordinal);
    }

    internal static string SanitizePackName(string? raw)
    {
        string s = (raw ?? "").Trim();
        // Strip common Nexus trailing stamp like "-12345-1-0-1709536980"
        s = Regex.Replace(s, @"-\d{2,6}-\d+-\d+(?:-\d+)*$", "").Trim();
        foreach (char invalid in Path.GetInvalidFileNameChars())
            s = s.Replace(invalid, '_');
        s = s.Replace('/', '_').Replace('\\', '_').Trim('.', ' ');
        if (string.IsNullOrWhiteSpace(s))
            s = "CustomPortraits";
        return s.Length > 48 ? s[..48].Trim() : s;
    }
}
