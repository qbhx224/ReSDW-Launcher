using Android.App;

namespace ReSDW.Launcher.Core;

public static class PathsConfig
{
    public static string ExternalFilesDir =>
        Application.Context.GetExternalFilesDir(null)?.AbsolutePath
        ?? Application.Context.FilesDir!.AbsolutePath;

    public static string InternalFilesDir => Application.Context.FilesDir!.AbsolutePath;
    public static string CacheDir => Application.Context.CacheDir!.AbsolutePath;

    /// <summary>
    /// Single unified App-Private data root (zero extra storage permissions needed, 100% consistent with :game).
    /// </summary>
    public static string ActiveDataRoot => ExternalFilesDir;

    public static string AssembliesDir => Path.Combine(ExternalFilesDir, "Stardew Assemblies");
    public static string AssetsDir => Path.Combine(ExternalFilesDir, "Stardew Assets");
    public static string ContentDir => Path.Combine(AssetsDir, "Content");
    public static string ErrorLogsDir => Path.Combine(ExternalFilesDir, "ErrorLogs");
    public static string DiagnosticsDir => Path.Combine(ExternalFilesDir, "Diagnostics");
    public static string ModFixesDir => Path.Combine(ExternalFilesDir, "ModFixes");

    public static string ModsDir => Path.Combine(ActiveDataRoot, "Mods");
    public static string DisabledModsDir => Path.Combine(ActiveDataRoot, "DisabledMods");
    public static string SavesDir => Path.Combine(ActiveDataRoot, "Saves");
    public static string HiddenSavesDir => Path.Combine(ActiveDataRoot, "HiddenSaves");
    public static string BackupsDir => Path.Combine(ActiveDataRoot, "Backups");

    /// <summary>
    /// Same-partition staging directory for atomic Mod/Save archive extraction and rename.
    /// </summary>
    public static string StagingDir => Path.Combine(ActiveDataRoot, ".staging");

    public static string StardewDllPath => Path.Combine(AssembliesDir, "StardewValley.dll");
    public static string SmapiDllPath => Path.Combine(AssembliesDir, "StardewModdingAPI.dll");
    public static string ClonerStatePath => Path.Combine(ExternalFilesDir, "cloner_state.json");
    public static string BundledCoreVersionPath => Path.Combine(AssembliesDir, "mobile-core.version");
    public static string BundledModFixesVersionPath => Path.Combine(ModFixesDir, "mod-fixes.version");
    public static string SettingsPath => Path.Combine(ExternalFilesDir, "launcher-settings.json");
    public static string LauncherLogPath => Path.Combine(ExternalFilesDir, "launcher.log");
    public static string LatestSmapiLogPath => Path.Combine(ErrorLogsDir, "SMAPI-latest.txt");

    public static void EnsureCoreDirectories()
    {
        Directory.CreateDirectory(AssembliesDir);
        Directory.CreateDirectory(AssetsDir);
        Directory.CreateDirectory(ErrorLogsDir);
        Directory.CreateDirectory(DiagnosticsDir);
        Directory.CreateDirectory(ModFixesDir);
        Directory.CreateDirectory(ModsDir);
        Directory.CreateDirectory(DisabledModsDir);
        Directory.CreateDirectory(SavesDir);
        Directory.CreateDirectory(HiddenSavesDir);
        Directory.CreateDirectory(BackupsDir);
        Directory.CreateDirectory(StagingDir);
    }

    public static string SafePath(string raw)
    {
        return raw.Replace('\\', '/').TrimStart('/');
    }

    public static string ResolveSafeChild(string rootDir, string relativeEntry)
    {
        string normalizedRoot = Path.GetFullPath(rootDir);
        if (!normalizedRoot.EndsWith(Path.DirectorySeparatorChar))
            normalizedRoot += Path.DirectorySeparatorChar;

        string cleaned = relativeEntry.Replace('\\', '/').TrimStart('/');
        string full = Path.GetFullPath(Path.Combine(normalizedRoot, cleaned));
        if (!full.StartsWith(normalizedRoot, StringComparison.Ordinal))
            throw new UnauthorizedAccessException($"Blocked zip-slip entry: {relativeEntry}");
        return full;
    }

    public static void AppendLauncherLog(string message)
    {
        try
        {
            Directory.CreateDirectory(ExternalFilesDir);
            string line = $"[{DateTime.UtcNow:O}] [PID:{Android.OS.Process.MyPid()}] {message}{System.Environment.NewLine}";
            File.AppendAllText(LauncherLogPath, line);
        }
        catch
        {
            // Ignore logging failures
        }
    }
}
