using System.Collections.Concurrent;
using System.Text;
using Android.App;

namespace ReSDW.Launcher.Core;

public static class PathsConfig
{
    private static readonly ConcurrentQueue<string> LogQueue = new();
    private static readonly AutoResetEvent LogSignal = new(false);
    private static int _logWorkerStarted;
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
    /// <summary>
    /// Stored in app-private InternalFilesDir (always owned by app UID, unaffected when user clears ModFixes/).
    /// Tracks which bundled plugins were seeded so user-deleted or newer online/ZIP plugins are never overwritten.
    /// </summary>
    public static string ModFixesInstallStatePath => Path.Combine(InternalFilesDir, "modfixes-install-state.json");
    public static string SettingsPath => Path.Combine(ExternalFilesDir, "launcher-settings.json");
    public static string LauncherLogPath => Path.Combine(ExternalFilesDir, "launcher.log");
    public static string LatestSmapiLogPath => Path.Combine(ErrorLogsDir, "SMAPI-latest.txt");

    public static void EnsureCoreDirectories()
    {
        Directory.CreateDirectory(AssembliesDir);
        Directory.CreateDirectory(AssetsDir);
        Directory.CreateDirectory(ErrorLogsDir);
        Directory.CreateDirectory(DiagnosticsDir);
        EnsureAppWritableDirectory(ModFixesDir);
        EnsureAppWritableDirectory(ModsDir);
        EnsureAppWritableDirectory(DisabledModsDir);
        EnsureAppWritableDirectory(SavesDir);
        Directory.CreateDirectory(HiddenSavesDir);
        Directory.CreateDirectory(BackupsDir);
        Directory.CreateDirectory(StagingDir);
    }

    /// <summary>
    /// Ensures a directory inside ExternalFilesDir is readable and writable by the app UID.
    /// On Android 14-17, if an external tool (Shizuku / MT Manager / ADB) recreated e.g. ModFixes/
    /// as UID shell with mode 770, the app UID gets EACCES even to list it. Because the parent
    /// ExternalFilesDir is owned by the app UID, we can rmdir (if empty) or rename it aside and
    /// recreate a clean app-owned directory automatically.
    /// </summary>
    public static void EnsureAppWritableDirectory(string dirPath)
    {
        Directory.CreateDirectory(dirPath);
        try
        {
            using var e = Directory.EnumerateFileSystemEntries(dirPath).GetEnumerator();
            e.MoveNext();
            return;
        }
        catch (UnauthorizedAccessException)
        {
            try
            {
                Directory.Delete(dirPath, recursive: false);
            }
            catch
            {
                try
                {
                    string quarantine = $"{dirPath}.locked_{DateTimeOffset.UtcNow.ToUnixTimeSeconds()}";
                    Directory.Move(dirPath, quarantine);
                }
                catch { }
            }

            try
            {
                Directory.CreateDirectory(dirPath);
                AppendLauncherLog($"Self-healed unreadable cross-UID directory: {dirPath}");
            }
            catch (Exception ex)
            {
                AppendLauncherLog($"Failed to self-heal directory {dirPath}: {ex.Message}");
            }
        }
        catch { }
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
            string line = $"[{DateTime.UtcNow:O}] [PID:{Android.OS.Process.MyPid()}] {message}{System.Environment.NewLine}";
            LogQueue.Enqueue(line);
            EnsureLogWorkerStarted();
            LogSignal.Set();
        }
        catch
        {
            // Ignore logging failures
        }
    }

    private static void EnsureLogWorkerStarted()
    {
        if (Interlocked.CompareExchange(ref _logWorkerStarted, 1, 0) != 0)
            return;

        var thread = new Thread(DrainLauncherLogLoop)
        {
            Name = "ReSDW-LauncherLog",
            IsBackground = true,
            Priority = System.Threading.ThreadPriority.BelowNormal
        };
        thread.Start();
    }

    private static void DrainLauncherLogLoop()
    {
        var sb = new StringBuilder(1024);
        while (true)
        {
            try
            {
                LogSignal.WaitOne(250);
                if (LogQueue.IsEmpty) continue;

                sb.Clear();
                while (LogQueue.TryDequeue(out string? line))
                {
                    sb.Append(line);
                    if (sb.Length >= 16384) break;
                }

                if (sb.Length > 0)
                {
                    Directory.CreateDirectory(ExternalFilesDir);
                    File.AppendAllText(LauncherLogPath, sb.ToString());
                }
            }
            catch
            {
                // Ignore background logging failures
            }
        }
    }
}
