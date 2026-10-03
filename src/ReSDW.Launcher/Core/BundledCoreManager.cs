using System.IO.Compression;
using System.Reflection;
using Android.App;
using Mono.Cecil;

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
        if (!IsInstalled) return "4.5.2 (待解压)";
        try
        {
            using var asm = AssemblyDefinition.ReadAssembly(PathsConfig.SmapiDllPath);
            var early = asm.MainModule.Types.FirstOrDefault(t => t.FullName == "StardewModdingAPI.EarlyConstants");
            var field = early?.Fields.FirstOrDefault(f => f.Name == "RawApiVersionForAndroid" || f.Name == "RawApiVersion");
            if (field?.Constant is string ver && !string.IsNullOrWhiteSpace(ver))
                return ver;
            return asm.Name.Version?.ToString() ?? "4.5.2";
        }
        catch
        {
            return "4.5.2";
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
        using var assetStream = Application.Context.Assets!.Open("smapi-core.zip");
        using var ms = new MemoryStream();
        assetStream.CopyTo(ms);
        ms.Position = 0;

        using var zip = new ZipArchive(ms, ZipArchiveMode.Read);
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string dest = PathsConfig.ResolveSafeChild(PathsConfig.AssembliesDir, entry.FullName);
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

    public static void EnsureModFixesInstalled(Action<string>? onProgress = null)
    {
        Directory.CreateDirectory(PathsConfig.ModFixesDir);
        string expected = ReadBundledAssetText("mod-fixes.sha256");
        if (string.IsNullOrEmpty(expected))
            return; // Optional asset not bundled

        string current = File.Exists(PathsConfig.BundledModFixesVersionPath)
            ? File.ReadAllText(PathsConfig.BundledModFixesVersionPath).Trim()
            : string.Empty;

        if (string.Equals(expected, current, StringComparison.OrdinalIgnoreCase) &&
            Directory.EnumerateFiles(PathsConfig.ModFixesDir, "*.dll*", SearchOption.AllDirectories).Any())
        {
            return;
        }

        onProgress?.Invoke("正在解压内置 SDWModFixes 兼容插件...");
        using var assetStream = Application.Context.Assets!.Open("mod-fixes.zip");
        using var ms = new MemoryStream();
        assetStream.CopyTo(ms);
        ms.Position = 0;

        using var zip = new ZipArchive(ms, ZipArchiveMode.Read);
        int count = 0;
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name)) continue;
            string dest = PathsConfig.ResolveSafeChild(PathsConfig.ModFixesDir, entry.FullName);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);

            // Preserve user's disabled state (*.dll.disabled) when updating bundled plugins
            if (dest.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
                !Path.GetFileName(dest).Equals("SDWModFixes.Shared.dll", StringComparison.OrdinalIgnoreCase) &&
                File.Exists(dest + ".disabled") && !File.Exists(dest))
            {
                entry.ExtractToFile(dest + ".disabled", overwrite: true);
            }
            else
            {
                entry.ExtractToFile(dest, overwrite: true);
            }
            count++;
        }

        AtomicFile.WriteAllText(PathsConfig.BundledModFixesVersionPath, expected);
        PathsConfig.AppendLauncherLog($"Bundled SDWModFixes installed ({count} files, fingerprint={expected[..Math.Min(12, expected.Length)]})");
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
