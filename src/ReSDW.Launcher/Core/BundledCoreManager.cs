using System.IO.Compression;
using System.Reflection;
using Android.App;
using Mono.Cecil;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Manages the offline bundled self-compiled SMAPI-Android 4.5.2 core (assets/smapi-core.zip)
/// and SDWModFixes hot-pluggable compatibility plugins (assets/mod-fixes.zip),
/// and installs AppDomain.AssemblyResolve for smapi-internal/, Stardew Assemblies/, and ModFixes/.
/// </summary>
public static class BundledCoreManager
{
    private static bool _resolverInstalled;

    public static bool IsInstalled => File.Exists(PathsConfig.SmapiDllPath);

    public static string ReadBundledAssetText(string assetName)
    {
        try
        {
            using var stream = Application.Context.Assets!.Open(assetName);
            using var reader = new StreamReader(stream);
            return reader.ReadToEnd().Trim();
        }
        catch
        {
            return string.Empty;
        }
    }

    public static string ReadBundledFingerprint() => ReadBundledAssetText("smapi-core.sha256");

    public static string GetInstalledSmapiVersion()
    {
        if (!IsInstalled) return string.Empty;
        try
        {
            using var asm = AssemblyDefinition.ReadAssembly(PathsConfig.SmapiDllPath);
            var early = asm.MainModule.Types.FirstOrDefault(t => t.FullName == "StardewModdingAPI.EarlyConstants");
            var field = early?.Fields.FirstOrDefault(f => f.Name == "RawApiVersionForAndroid" || f.Name == "RawApiVersion");
            if (field?.Constant is string ver && !string.IsNullOrWhiteSpace(ver))
                return ver;
            return asm.Name.Version?.ToString() ?? string.Empty;
        }
        catch
        {
            return string.Empty;
        }
    }

    public static void EnsureInstalled(Action<string>? onProgress = null)
    {
        EnsureSmapiCoreInstalled(onProgress);
        EnsureModFixesInstalled(onProgress);
    }

    private static void EnsureSmapiCoreInstalled(Action<string>? onProgress)
    {
        Directory.CreateDirectory(PathsConfig.AssembliesDir);
        string expected = ReadBundledFingerprint();
        string current = File.Exists(PathsConfig.BundledCoreVersionPath)
            ? File.ReadAllText(PathsConfig.BundledCoreVersionPath).Trim()
            : string.Empty;

        if (IsInstalled && !string.IsNullOrEmpty(expected) &&
            string.Equals(expected, current, StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        onProgress?.Invoke("正在解压自编译 SMAPI-Android 4.5.2 核心...");
        // Clean stale assemblies that could shadow the new core or conflict with host 16KB SkiaSharp 3.119.2
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "SkiaSharp.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SkiaSharp.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SMAPI.Toolkit.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SMAPI.Toolkit.CoreInterfaces.dll"));

        using var assetStream = Application.Context.Assets!.Open("smapi-core.zip");
        using var ms = new MemoryStream();
        assetStream.CopyTo(ms);
        ms.Position = 0;

        using var zip = new ZipArchive(ms, ZipArchiveMode.Read);
        // Auto-strip a single top-level wrapper folder (e.g. "SMAPI-Android-4.5.2.0/") when synced verbatim
        string? wrapperPrefix = DetectSingleWrapperPrefix(zip, "StardewModdingAPI.dll");

        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            if (entry.Name.Equals("SkiaSharp.dll", StringComparison.OrdinalIgnoreCase)) continue;

            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (wrapperPrefix != null && rel.StartsWith(wrapperPrefix, StringComparison.OrdinalIgnoreCase))
                rel = rel[wrapperPrefix.Length..];
            if (string.IsNullOrEmpty(rel)) continue;

            string dest = PathsConfig.ResolveSafeChild(PathsConfig.AssembliesDir, rel);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
            entry.ExtractToFile(dest, overwrite: true);
        }

        if (!IsInstalled)
            throw new FileNotFoundException("smapi-core.zip 解压后未发现 StardewModdingAPI.dll");

        if (!string.IsNullOrEmpty(expected))
            AtomicFile.WriteAllText(PathsConfig.BundledCoreVersionPath, expected);

        PathsConfig.AppendLauncherLog($"Bundled SMAPI-Android core installed (fingerprint={expected[..Math.Min(12, expected.Length)]})");
    }

    private static string? DetectSingleWrapperPrefix(ZipArchive zip, string anchorFileName)
    {
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (rel.Equals(anchorFileName, StringComparison.OrdinalIgnoreCase))
                return null;
            if (rel.EndsWith("/" + anchorFileName, StringComparison.OrdinalIgnoreCase))
            {
                int idx = rel.LastIndexOf('/');
                return rel[..(idx + 1)];
            }
        }
        return null;
    }

    private static void TryDeleteFile(string path)
    {
        try
        {
            if (File.Exists(path)) File.Delete(path);
        }
        catch { }
    }

    private sealed class ModFixesInstallState
    {
        public string BundledSeededSha256 { get; set; } = string.Empty;
        public List<string> SeededPluginIds { get; set; } = new();
    }

    public static void EnsureModFixesInstalled(Action<string>? onProgress = null, bool force = false)
    {
        Directory.CreateDirectory(PathsConfig.ModFixesDir);
        string expected = ReadBundledAssetText("mod-fixes.sha256");
        if (string.IsNullOrEmpty(expected))
            return; // Optional asset not bundled

        var state = LoadModFixesInstallState();

        // Already processed this exact bundled archive: respect user deletions / manual edits completely.
        if (!force && string.Equals(expected, state.BundledSeededSha256, StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        bool isFirstSeed = force || string.IsNullOrEmpty(state.BundledSeededSha256);
        var seededBefore = new HashSet<string>(state.SeededPluginIds, StringComparer.OrdinalIgnoreCase);

        onProgress?.Invoke("正在同步内置 SDWModFixes 兼容插件...");
        using var assetStream = Application.Context.Assets!.Open("mod-fixes.zip");
        using var ms = new MemoryStream();
        assetStream.CopyTo(ms);
        ms.Position = 0;

        using var zip = new ZipArchive(ms, ZipArchiveMode.Read);

        // Pre-read bundled info.json versions per top-level plugin folder so we never downgrade
        // a newer plugin installed from Gitee/GitHub, ZIP import, or third-party file manager.
        var bundledVersions = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var e in zip.Entries)
        {
            if (!e.Name.Equals("info.json", StringComparison.OrdinalIgnoreCase)) continue;
            string? folder = GetTopLevelFolder(e.FullName);
            if (string.IsNullOrEmpty(folder)) continue;
            try
            {
                using var sr = new StreamReader(e.Open());
                var obj = JObject.Parse(sr.ReadToEnd());
                string ver = obj["version"]?.ToString()?.Trim() ?? "";
                if (!string.IsNullOrEmpty(ver)) bundledVersions[folder] = ver;
            }
            catch { }
        }

        // Decide per plugin folder whether to extract:
        // - force / firstSeed: extract everything
        // - APK update:
        //   * If plugin was seeded before and user deleted its DLL -> skip (do not resurrect!)
        //   * If plugin exists on disk with a newer version (e.g. online/ZIP update) -> skip (do not downgrade!)
        //   * If plugin exists with same or older version -> update binaries & info.json (never overwrite user config/presets)
        //   * If brand-new plugin never seeded before -> install it
        var allowedFolders = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var allBundledFolders = zip.Entries
            .Select(e => GetTopLevelFolder(e.FullName))
            .Where(f => !string.IsNullOrEmpty(f))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();

        foreach (string folder in allBundledFolders!)
        {
            if (isFirstSeed)
            {
                allowedFolders.Add(folder);
                seededBefore.Add(folder);
                continue;
            }

            string diskDir = Path.Combine(PathsConfig.ModFixesDir, folder);
            bool existsOnDisk = Directory.Exists(diskDir) &&
                Directory.EnumerateFiles(diskDir, "*.dll*", SearchOption.TopDirectoryOnly).Any();

            if (!existsOnDisk)
            {
                if (seededBefore.Contains(folder))
                {
                    // User intentionally deleted this plugin previously; respect deletion.
                    continue;
                }
                // Newly added plugin in this APK update.
                allowedFolders.Add(folder);
                seededBefore.Add(folder);
                continue;
            }

            // Plugin exists on disk: compare semantic versions from info.json so we never downgrade online/ZIP installs.
            string diskVer = ReadInstalledInfoVersion(Path.Combine(diskDir, "info.json"));
            string bundledVer = bundledVersions.TryGetValue(folder, out var bv) ? bv : "";
            if (!string.IsNullOrEmpty(diskVer) && !string.IsNullOrEmpty(bundledVer) &&
                CompareSemVer(diskVer, bundledVer) > 0)
            {
                PathsConfig.AppendLauncherLog($"Skipped bundled {folder} ({bundledVer}) because installed version ({diskVer}) is newer");
                continue;
            }

            allowedFolders.Add(folder);
            seededBefore.Add(folder);
        }

        int count = 0;
        int skippedPerm = 0;
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string fileName = entry.Name;
            string normRel = entry.FullName.Replace('\\', '/').TrimStart('/');
            bool isPresetTemplate = normRel.Contains("/presets/", StringComparison.OrdinalIgnoreCase) &&
                fileName.EndsWith(".json", StringComparison.OrdinalIgnoreCase);

            if (!fileName.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
                !fileName.Equals("info.json", StringComparison.OrdinalIgnoreCase) &&
                !isPresetTemplate)
            {
                continue;
            }

            string? folder = GetTopLevelFolder(entry.FullName);
            if (!string.IsNullOrEmpty(folder) && !allowedFolders.Contains(folder))
                continue;

            // Root shared library (SDWModFixes.Shared.dll): skip if no plugins are being installed/kept on disk
            if (string.IsNullOrEmpty(folder) && !isFirstSeed && allowedFolders.Count == 0 &&
                !Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*.dll*", SearchOption.AllDirectories).Any())
            {
                continue;
            }

            string dest = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, entry.FullName);
            // Plugin-bundled preset templates are seeded only if missing so user preset edits are never overwritten
            if (isPresetTemplate && File.Exists(dest))
                continue;

            if (dest.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
                !Path.GetFileName(dest).Equals("SDWModFixes.Shared.dll", StringComparison.OrdinalIgnoreCase) &&
                File.Exists(dest + ".disabled") && !File.Exists(dest))
            {
                dest += ".disabled";
            }

            if (ExtractEntrySafely(entry, dest))
                count++;
            else
                skippedPerm++;
        }

        // Clean up retired plugin superseded by DisableSaveBackup (SmartSaveBackup) in v2
        string retiredQuickSaveDir = Path.Combine(PathsConfig.ModFixesDir, "ModQuickSaveOptionPage");
        try
        {
            if (Directory.Exists(retiredQuickSaveDir))
                Directory.Delete(retiredQuickSaveDir, recursive: true);
        }
        catch { }

        // Remove legacy in-folder marker if present so ModFixes/ stays purely plugin files
        TryDeleteFile(Path.Combine(PathsConfig.ModFixesDir, "mod-fixes.version"));

        state.BundledSeededSha256 = expected;
        state.SeededPluginIds = seededBefore.OrderBy(x => x, StringComparer.OrdinalIgnoreCase).ToList();
        SaveModFixesInstallState(state);

        PathsConfig.AppendLauncherLog(
            $"Bundled SDWModFixes synced (written={count}, skippedPerm={skippedPerm}, fingerprint={expected[..Math.Min(12, expected.Length)]})");
    }

    private static bool ExtractEntrySafely(ZipArchiveEntry entry, string dest)
    {
        try
        {
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);

            // On Android 14-17 FUSE, direct O_TRUNC overwrite fails (EACCES) if an existing file was
            // placed by ADB/Shizuku/third-party file manager (different UID). Delete first, then create fresh.
            if (File.Exists(dest))
            {
                try { File.Delete(dest); }
                catch { }
            }

            using var src = entry.Open();
            using var dst = new FileStream(dest, FileMode.Create, FileAccess.Write, FileShare.None);
            src.CopyTo(dst);
            return true;
        }
        catch (Exception ex) when (ex is UnauthorizedAccessException || ex is IOException)
        {
            PathsConfig.AppendLauncherLog($"Skipped extracting {dest} due to file permission/lock: {ex.Message}");
            return false;
        }
    }

    public static void RecordPluginRemoved(string pluginFolderName)
    {
        if (string.IsNullOrWhiteSpace(pluginFolderName)) return;
        var state = LoadModFixesInstallState();
        if (!state.SeededPluginIds.Contains(pluginFolderName, StringComparer.OrdinalIgnoreCase))
        {
            state.SeededPluginIds.Add(pluginFolderName);
            state.SeededPluginIds = state.SeededPluginIds.OrderBy(x => x, StringComparer.OrdinalIgnoreCase).ToList();
            SaveModFixesInstallState(state);
        }
    }

    private static ModFixesInstallState LoadModFixesInstallState()
    {
        try
        {
            if (File.Exists(PathsConfig.ModFixesInstallStatePath))
            {
                var parsed = JsonConvert.DeserializeObject<ModFixesInstallState>(
                    File.ReadAllText(PathsConfig.ModFixesInstallStatePath));
                if (parsed != null) return parsed;
            }
            // One-time migration from legacy ModFixes/mod-fixes.version if present
            string legacyPath = Path.Combine(PathsConfig.ModFixesDir, "mod-fixes.version");
            if (File.Exists(legacyPath))
            {
                return new ModFixesInstallState
                {
                    BundledSeededSha256 = File.ReadAllText(legacyPath).Trim()
                };
            }
        }
        catch { }
        return new ModFixesInstallState();
    }

    private static void SaveModFixesInstallState(ModFixesInstallState state)
    {
        try
        {
            Directory.CreateDirectory(PathsConfig.InternalFilesDir);
            AtomicFile.WriteAllText(
                PathsConfig.ModFixesInstallStatePath,
                JsonConvert.SerializeObject(state, Formatting.Indented));
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Failed saving ModFixes install state: {ex.Message}");
        }
    }

    private static string? GetTopLevelFolder(string entryFullName)
    {
        string norm = entryFullName.Replace('\\', '/').TrimStart('/');
        int slash = norm.IndexOf('/');
        return slash > 0 ? norm[..slash] : null;
    }

    private static string ReadInstalledInfoVersion(string infoPath)
    {
        try
        {
            if (!File.Exists(infoPath)) return string.Empty;
            var obj = JObject.Parse(File.ReadAllText(infoPath));
            return obj["version"]?.ToString()?.Trim() ?? string.Empty;
        }
        catch { return string.Empty; }
    }

    private static int CompareSemVer(string a, string b)
    {
        static int[] ParseParts(string s)
        {
            string core = s.Split('-', '+')[0];
            return core.Split('.')
                .Select(p => int.TryParse(p, out int n) ? n : 0)
                .ToArray();
        }
        var pa = ParseParts(a);
        var pb = ParseParts(b);
        int len = Math.Max(pa.Length, pb.Length);
        for (int i = 0; i < len; i++)
        {
            int va = i < pa.Length ? pa[i] : 0;
            int vb = i < pb.Length ? pb[i] : 0;
            if (va != vb) return va.CompareTo(vb);
        }
        return 0;
    }

    public static void InstallAssemblyResolver()
    {
        if (_resolverInstalled) return;
        _resolverInstalled = true;

        string assembliesDir = PathsConfig.AssembliesDir;
        string internalDir = Path.Combine(assembliesDir, "smapi-internal");
        string modFixesDir = PathsConfig.ModFixesDir;

        AppDomain.CurrentDomain.AssemblyResolve += (_, args) =>
        {
            try
            {
                var req = new AssemblyName(args.Name);
                string? simpleName = req.Name;
                if (string.IsNullOrWhiteSpace(simpleName)) return null;
                if (Path.GetFileName(simpleName) != simpleName) return null; // block traversal

                // Handle PC-style "Stardew Valley" assembly alias
                if (simpleName.Equals("Stardew Valley", StringComparison.OrdinalIgnoreCase))
                    simpleName = "StardewValley";

                var loaded = AppDomain.CurrentDomain.GetAssemblies()
                    .FirstOrDefault(a => string.Equals(a.GetName().Name, simpleName, StringComparison.OrdinalIgnoreCase));
                if (loaded != null) return loaded;

                string p1 = Path.Combine(internalDir, simpleName + ".dll");
                if (File.Exists(p1)) return Assembly.LoadFrom(p1);

                string p2 = Path.Combine(assembliesDir, simpleName + ".dll");
                if (File.Exists(p2)) return Assembly.LoadFrom(p2);

                string p3 = Path.Combine(modFixesDir, simpleName + ".dll");
                if (File.Exists(p3)) return Assembly.LoadFrom(p3);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"AssemblyResolve error for {args.Name}: {ex.Message}");
            }
            return null;
        };
    }
}
