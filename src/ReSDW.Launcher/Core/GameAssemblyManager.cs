using System.Reflection;
using Android.App;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

public static class GameAssemblyManager
{
    public static int ExtractAllAssemblies(Action<string>? onProgress = null)
    {
        Directory.CreateDirectory(PathsConfig.AssembliesDir);

        string gameApk = StardewApkTool.Arm64ApkPath
            ?? StardewApkTool.BaseApkPath
            ?? throw new InvalidOperationException(HostStrings.Get("game.packageMissing"));

        onProgress?.Invoke(HostStrings.Get("game.assemblies"));
        int gameCount = ExtractApkAssemblies(gameApk, PathsConfig.AssembliesDir);

        string launcherApk = Application.Context.ApplicationInfo?.PublicSourceDir
            ?? throw new InvalidOperationException(HostStrings.Get("game.launcherPath"));

        onProgress?.Invoke(HostStrings.Get("game.merge"));
        int launcherCount = ExtractApkAssemblies(launcherApk, PathsConfig.AssembliesDir);

        // Clean legacy lib directory if present
        string legacyLib = Path.Combine(PathsConfig.ExternalFilesDir, "lib");
        if (Directory.Exists(legacyLib))
        {
            try { Directory.Delete(legacyLib, recursive: true); } catch { }
        }

        PathsConfig.AppendLauncherLog($"Extracted assemblies: game={gameCount}, launcher={launcherCount} (backend={NativeCoreInterop.Version})");
        return gameCount + launcherCount;
    }

    private static int ExtractApkAssemblies(string apkPath, string outDir)
    {
        if (NativeCoreInterop.TryExtractXaba(apkPath, outDir, out int rustCount, out _))
        {
            return rustCount;
        }
        return XabaFallbackExtractor.ExtractFromApk(apkPath, outDir);
    }

    public static Assembly LoadAssembly(string dllFileName)
    {
        string path = Path.Combine(PathsConfig.AssembliesDir, dllFileName);
        if (!File.Exists(path))
            throw new FileNotFoundException(HostStrings.Format("game.missingAssembly", path), path);
        return Assembly.LoadFrom(path);
    }
}
