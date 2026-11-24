using System.IO.Compression;
using System.Reflection;
using Mono.Cecil;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Manages SMAPI-Android core installation from online/local ZIP archives,
/// legacy plugin directory migration, SemVer comparison, and AppDomain.AssemblyResolve
/// for smapi-internal/, Stardew Assemblies/, and ModFixes/.
/// (No SMAPI or plugin binaries are bundled inside the APK.)
/// </summary>
public static class BundledCoreManager
{
    private static bool _resolverInstalled;

    public static bool IsInstalled => File.Exists(PathsConfig.SmapiDllPath);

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
        if (!IsInstalled)
            throw new FileNotFoundException("尚未安装 SMAPI 模组核心，请先在线下载最新版或导入本地 SMAPI 压缩包");
    }

    /// <summary>
    /// Installs or upgrades SMAPI-Android core from a local or downloaded ZIP archive.
    /// Automatically strips a single wrapper directory, skips conflicting SkiaSharp.dll,
    /// and cleans stale SMAPI.Toolkit assemblies.
    /// </summary>
    public static string InstallSmapiCoreArchive(string archiveFilePath, Action<string>? onProgress = null)
    {
        Directory.CreateDirectory(PathsConfig.AssembliesDir);
        onProgress?.Invoke("正在解压并安装 SMAPI 核心...");

        using var zip = ZipFile.OpenRead(archiveFilePath);
        bool hasAnchor = zip.Entries.Any(e =>
            !string.IsNullOrEmpty(e.Name) &&
            e.Name.Equals("StardewModdingAPI.dll", StringComparison.OrdinalIgnoreCase));
        if (!hasAnchor)
            throw new InvalidOperationException("所选压缩包不是有效的 SMAPI 核心包（未找到 StardewModdingAPI.dll）");

        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "SkiaSharp.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SkiaSharp.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SMAPI.Toolkit.dll"));
        TryDeleteFile(Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", "SMAPI.Toolkit.CoreInterfaces.dll"));

        string? wrapperPrefix = DetectSingleWrapperPrefix(zip, "StardewModdingAPI.dll");
        int count = 0;

        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            if (entry.Name.Equals("SkiaSharp.dll", StringComparison.OrdinalIgnoreCase)) continue;

            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (wrapperPrefix != null && rel.StartsWith(wrapperPrefix, StringComparison.OrdinalIgnoreCase))
                rel = rel[wrapperPrefix.Length..];
            if (string.IsNullOrEmpty(rel)) continue;

            string dest = PathsConfig.ResolveSafeChild(PathsConfig.AssembliesDir, rel);
            if (ExtractEntrySafely(entry, dest))
                count++;
        }

        if (!IsInstalled)
            throw new FileNotFoundException("SMAPI 压缩包解压后未发现 StardewModdingAPI.dll");

        string installedVer = GetInstalledSmapiVersion();
        PathsConfig.AppendLauncherLog($"Installed SMAPI-Android core ({count} files, version={installedVer})");
        return installedVer;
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

    private static bool ExtractEntrySafely(ZipArchiveEntry entry, string dest)
    {
        try
        {
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);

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

    public static void MigrateAndCleanRetiredDisableSaveBackup()
    {
        string legacyDir = Path.Combine(PathsConfig.ModFixesDir, "DisableSaveBackup");
        if (!Directory.Exists(legacyDir))
            return;

        string newDir = Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup");
        try
        {
            if (Directory.Exists(newDir))
            {
                bool legacyWasDisabled = File.Exists(Path.Combine(legacyDir, "DisableSaveBackup.dll.disabled")) &&
                    !File.Exists(Path.Combine(legacyDir, "DisableSaveBackup.dll"));
                string newDll = Path.Combine(newDir, "SmartSaveBackup.dll");
                string newDisabledDll = newDll + ".disabled";
                if (legacyWasDisabled && File.Exists(newDll) && !File.Exists(newDisabledDll))
                {
                    try { File.Move(newDll, newDisabledDll, overwrite: true); } catch { }
                }

                string legacyCfg = Path.Combine(legacyDir, "config.json");
                string newCfg = Path.Combine(newDir, "config.json");
                if (File.Exists(legacyCfg) && !File.Exists(newCfg))
                {
                    try { File.Copy(legacyCfg, newCfg, overwrite: false); } catch { }
                }

                foreach (string sub in new[] { "quicksaves", "rolling" })
                {
                    string srcSub = Path.Combine(legacyDir, sub);
                    if (!Directory.Exists(srcSub)) continue;
                    string dstSub = Path.Combine(newDir, sub);
                    CopyDirectoryIfMissing(srcSub, dstSub);
                }
            }

            Directory.Delete(legacyDir, recursive: true);
            PathsConfig.AppendLauncherLog("Migrated and cleaned retired ModFixes/DisableSaveBackup -> SmartSaveBackup");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Retired DisableSaveBackup cleanup warning: {ex.Message}");
        }
    }

    private static void CopyDirectoryIfMissing(string sourceDir, string destDir)
    {
        Directory.CreateDirectory(destDir);
        foreach (string file in Directory.EnumerateFiles(sourceDir))
        {
            string dst = Path.Combine(destDir, Path.GetFileName(file));
            if (!File.Exists(dst))
            {
                try { File.Copy(file, dst, overwrite: false); } catch { }
            }
        }
        foreach (string sub in Directory.EnumerateDirectories(sourceDir))
        {
            CopyDirectoryIfMissing(sub, Path.Combine(destDir, Path.GetFileName(sub)));
        }
    }

    public static int CompareSemVer(string a, string b)
    {
        static int[] ParseParts(string s)
        {
            if (string.IsNullOrWhiteSpace(s)) return Array.Empty<int>();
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
                if (Path.GetFileName(simpleName) != simpleName) return null;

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
