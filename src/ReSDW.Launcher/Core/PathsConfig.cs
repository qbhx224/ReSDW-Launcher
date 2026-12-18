using System.Collections.Concurrent;
using System.Text;
using Android.App;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

public static class PathsConfig
{
    private static readonly object CoreDirectoriesLock = new();
    private static volatile bool _coreDirsEnsured;
    private static readonly ConcurrentQueue<string> LogQueue = new();
    private static readonly AutoResetEvent LogSignal = new(false);
    private static int _logWorkerStarted;
    private const long MaxLauncherLogBytes = 512 * 1024;
    private const int RetainLauncherLogTailBytes = 128 * 1024;
    private static string? _cachedExternalFilesDir;

    public static bool IsExternalStorageReady =>
        !string.IsNullOrWhiteSpace(TryGetRealExternalFilesDir());

    private static string? TryGetRealExternalFilesDir()
    {
        if (!string.IsNullOrWhiteSpace(_cachedExternalFilesDir))
            return _cachedExternalFilesDir;
        string? ext = Application.Context.GetExternalFilesDir(null)?.AbsolutePath;
        if (!string.IsNullOrWhiteSpace(ext))
            _cachedExternalFilesDir = ext;
        return ext;
    }

    public static string ExternalFilesDir =>
        TryGetRealExternalFilesDir()
        ?? Application.Context.FilesDir!.AbsolutePath;

    public static string InternalFilesDir => Application.Context.FilesDir!.AbsolutePath;

    /// <summary>
    /// Dedicated internal app-private config directory under /data/user/0/org.qbhx.resdwlauncher/no_backup/resdw/.
    /// Kept intentionally outside Context.FilesDir so Stardew Valley 1.6's Game1.InitializeRunner()
    /// (which moves/deletes everything inside Context.FilesDir into ExternalFilesDir on game boot)
    /// can never touch, copy, or delete launcher config files, and excluded from Android Auto Backup.
    /// </summary>
    public static string InternalConfigDir =>
        Path.Combine(
            (Application.Context.NoBackupFilesDir
                ?? Application.Context.GetDir("resdw_config", Android.Content.FileCreationMode.Private))!.AbsolutePath,
            "resdw");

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
    public static string SmapiCacheDir => Path.Combine(ExternalFilesDir, ".smapi-cache");
    public static string SmapiModRewriteCacheDir => Path.Combine(SmapiCacheDir, "mod-rewrite-v1");
    public static string SmapiSaveBackupsDir => Path.Combine(ExternalFilesDir, "save-backups");

    public static string StardewDllPath => Path.Combine(AssembliesDir, "StardewValley.dll");
    public static string SmapiDllPath => Path.Combine(AssembliesDir, "StardewModdingAPI.dll");
    public static string BundledCoreVersionPath => Path.Combine(AssembliesDir, "mobile-core.version");

    /// <summary>
    /// Internal app-private config files under /data/user/0/org.qbhx.resdwlauncher/no_backup/resdw/
    /// (inaccessible to external file managers/USB, isolated from Stardew Valley's FilesDir migration,
    /// and excluded from Android Auto Backup).
    /// </summary>
    public static string GameLockPath => Path.Combine(InternalConfigDir, "game.lock");
    public static string AssembliesLockPath => Path.Combine(InternalConfigDir, "assemblies.lock");
    public static string SmapiUpdateTxPath => Path.Combine(InternalConfigDir, "smapi-update-tx.json");

    public static string ClonerStatePath => Path.Combine(InternalConfigDir, "cloner_state.json");
    public static string SettingsPath => Path.Combine(InternalConfigDir, "launcher-settings.json");
    public static string AiConfigPath => Path.Combine(InternalConfigDir, "ai-diagnosis.json");
    public static string AiCachePath => Path.Combine(InternalConfigDir, "ai-diagnosis-cache.json");
    public static string ModProfilesPath => Path.Combine(InternalConfigDir, "mod-profiles.json");
    public static string ModAliasesPath => Path.Combine(InternalConfigDir, "mod-aliases.json");
    public static string ModCompatPath => Path.Combine(InternalConfigDir, "mod-compat.json");
    public static string ModFixesInstallStatePath => Path.Combine(InternalConfigDir, "modfixes-install-state.json");
    public static string SnapshotCachePath => Path.Combine(InternalConfigDir, "snapshot-cache.json");
    public static string ApkProbeCachePath => Path.Combine(InternalConfigDir, "apk-probe-cache.json");

    public static string LauncherLogPath => Path.Combine(ExternalFilesDir, "launcher.log");
    public static string LatestSmapiLogPath => Path.Combine(ErrorLogsDir, "SMAPI-latest.txt");
    public static string PreviousSmapiLogPath => Path.Combine(ErrorLogsDir, "SMAPI-previous.txt");

    public static void EnsureCoreDirectories(bool force = false)
    {
        if (_coreDirsEnsured && !force) return;

        lock (CoreDirectoriesLock)
        {
            if (_coreDirsEnsured && !force) return;

            _coreDirsEnsured = false;
            bool externalReady = IsExternalStorageReady;
            Directory.CreateDirectory(InternalFilesDir);
            Directory.CreateDirectory(InternalConfigDir);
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
            _coreDirsEnsured = externalReady;
        }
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
            throw new UnauthorizedAccessException(HostStrings.Format("archive.blockedPath", relativeEntry));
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
                    RotateLauncherLogIfNeeded();
                }
            }
            catch
            {
                // Ignore background logging failures
            }
        }
    }

    private static void RotateLauncherLogIfNeeded()
    {
        try
        {
            var fi = new FileInfo(LauncherLogPath);
            if (!fi.Exists || fi.Length <= MaxLauncherLogBytes) return;

            byte[] tail;
            using (var fs = new FileStream(LauncherLogPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                long start = Math.Max(0, fs.Length - RetainLauncherLogTailBytes);
                fs.Seek(start, SeekOrigin.Begin);
                tail = new byte[fs.Length - start];
                int offset = 0;
                while (offset < tail.Length)
                {
                    int read = fs.Read(tail, offset, tail.Length - offset);
                    if (read <= 0) break;
                    offset += read;
                }
                if (offset < tail.Length) Array.Resize(ref tail, offset);
            }

            // Advance past the first newline so we start on a clean UTF-8 line boundary
            int firstNl = Array.IndexOf(tail, (byte)'\n');
            int sliceStart = (firstNl >= 0 && firstNl + 1 < tail.Length) ? firstNl + 1 : 0;

            string tmp = LauncherLogPath + ".rot";
            using (var outFs = new FileStream(tmp, FileMode.Create, FileAccess.Write, FileShare.None))
            {
                outFs.Write(tail, sliceStart, tail.Length - sliceStart);
            }
            File.Move(tmp, LauncherLogPath, overwrite: true);
        }
        catch { }
    }
}
