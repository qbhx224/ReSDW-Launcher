using Android.App;
using Android.OS;
using Newtonsoft.Json.Linq;

namespace ReSDW.Launcher.Core;

public static class PathsConfig
{
    private static readonly object StorageCacheLock = new();
    private static bool? _cachedUseSharedSetting;
    private static DateTime _cachedSettingsMtimeUtc = DateTime.MinValue;

    public static string ExternalFilesDir =>
        Application.Context.GetExternalFilesDir(null)?.AbsolutePath
        ?? Application.Context.FilesDir!.AbsolutePath;

    public static string InternalFilesDir => Application.Context.FilesDir!.AbsolutePath;
    public static string CacheDir => Application.Context.CacheDir!.AbsolutePath;

    public static string SharedStorageRoot =>
        Path.Combine(
            Android.OS.Environment.ExternalStorageDirectory?.AbsolutePath ?? "/storage/emulated/0",
            "ReSDW");

    public static bool HasAllFilesAccess()
    {
        try
        {
            if (Build.VERSION.SdkInt >= BuildVersionCodes.R)
                return Android.OS.Environment.IsExternalStorageManager;
            return true;
        }
        catch
        {
            return false;
        }
    }

    public static void InvalidateStorageModeCache()
    {
        lock (StorageCacheLock)
        {
            _cachedUseSharedSetting = null;
            _cachedSettingsMtimeUtc = DateTime.MinValue;
        }
    }

    public static bool IsSharedStorageRequested()
    {
        lock (StorageCacheLock)
        {
            try
            {
                if (!File.Exists(SettingsPath))
                {
                    _cachedUseSharedSetting = false;
                    _cachedSettingsMtimeUtc = DateTime.MinValue;
                    return false;
                }

                var mtime = File.GetLastWriteTimeUtc(SettingsPath);
                if (_cachedUseSharedSetting.HasValue && mtime == _cachedSettingsMtimeUtc)
                    return _cachedUseSharedSetting.Value;

                var obj = JObject.Parse(File.ReadAllText(SettingsPath));
                bool val = obj.Value<bool?>("useSharedStorage") ?? false;
                _cachedUseSharedSetting = val;
                _cachedSettingsMtimeUtc = mtime;
                return val;
            }
            catch
            {
                return false;
            }
        }
    }

    public static bool IsSharedStorageActive => IsSharedStorageRequested() && HasAllFilesAccess();

    /// <summary>
    /// Active data root for user-managed files (Mods, DisabledMods, Saves, HiddenSaves, Backups, .staging).
    /// Defaults to App-Private ExternalFilesDir (zero permission needed); switches to /sdcard/ReSDW when opted-in and permitted.
    /// </summary>
    public static string ActiveDataRoot => IsSharedStorageActive ? SharedStorageRoot : ExternalFilesDir;

    // Runtime & internal directories always live in App-Private ExternalFilesDir
    public static string AssembliesDir => Path.Combine(ExternalFilesDir, "Stardew Assemblies");
    public static string AssetsDir => Path.Combine(ExternalFilesDir, "Stardew Assets");
    public static string ContentDir => Path.Combine(AssetsDir, "Content");
    public static string ErrorLogsDir => Path.Combine(ExternalFilesDir, "ErrorLogs");
    public static string DiagnosticsDir => Path.Combine(ExternalFilesDir, "Diagnostics");

    /// <summary>
    /// SMAPI-Android's ModFixPluginLoader always loads hot-pluggable fix DLLs from ExternalFilesDir/ModFixes.
    /// </summary>
    public static string ModFixesDir => Path.Combine(ExternalFilesDir, "ModFixes");

    // User-managed directories follow ActiveDataRoot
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

        Directory.CreateDirectory(ActiveDataRoot);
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
