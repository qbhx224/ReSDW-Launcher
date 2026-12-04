using System.Diagnostics;
using Android.OS;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles launcher snapshot/status, settings, storage/cache, diagnostics,
/// clipboard/theme/system-bars, external archive import, and game launch orchestration.
/// </summary>
public sealed class SystemRpcHandler
{
    private sealed record StartupPrewarm(Task<object?> Snapshot, long StartedAt);

    private static StartupPrewarm? _startupPrewarm;
    private readonly AndroidPlatformBridge _platform;
    private readonly GameLaunchService _gameLaunch;

    public SystemRpcHandler(AndroidPlatformBridge platform)
    {
        _platform = platform;
        _gameLaunch = new GameLaunchService(platform);
    }

    public bool TryDispatch(string method, JObject payload, out Task<object?> resultTask)
    {
        switch (method)
        {
            case "getBootstrapState":
                resultTask = Task.FromResult<object?>(BuildBootstrapState());
                return true;

            case "getLauncherSnapshot":
                resultTask = GetLauncherSnapshotAsync();
                return true;

            case "getStatus":
            {
                StardewApkTool.Refresh();
                var pluginScan = new Lazy<List<ModFixPluginDto>>(ModFixService.ListPlugins);
                var mods = ModService.ScanMods(ensureDirectories: true, installedPlugins: pluginScan);
                var modFixes = pluginScan.Value;
                var saves = SaveService.ListSaves();
                resultTask = Task.FromResult<object?>(BuildStatusObject(mods, saves, modFixes));
                return true;
            }

            case "getSettings":
                resultTask = Task.FromResult<object?>(LauncherSettings.Load());
                return true;

            case "saveSettings":
            {
                var settings = payload.ToObject<LauncherSettings>() ?? new LauncherSettings();
                settings.Save();
                resultTask = Task.FromResult<object?>(settings);
                return true;
            }

            case "getStorageInfo":
                resultTask = Task.FromResult<object?>(BuildStorageInfo());
                return true;

            case "clearCache":
                ClearCache();
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "resetCloneState":
                GameCloner.ResetCloneState();
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "getDiagnostics":
                resultTask = Task.FromResult<object?>(DiagnosticsService.CaptureSnapshot());
                return true;

            case "analyzeLog":
                resultTask = Task.FromResult<object?>(DiagnosticsService.AnalyzeSmapiLog(
                    payload["keyword"]?.ToString(),
                    payload["levelFilter"]?.ToString()));
                return true;

            case "openAiDiagnosis":
            {
                string provider = (payload["provider"]?.ToString() ?? "doubao").Trim().ToLowerInvariant();
                string prompt = DiagnosticsService.BuildAiDiagnosisPrompt();
                _platform.CopyToClipboard(prompt);

                string url = provider == "deepseek"
                    ? "https://chat.deepseek.com/"
                    : "https://www.doubao.com/chat/";

                _platform.OpenUrl(url);
                resultTask = Task.FromResult<object?>(new { ok = true, copiedLength = prompt.Length, openedUrl = url });
                return true;
            }

            case "copyText":
                _platform.CopyToClipboard(payload["text"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "openUrl":
            {
                string url = (payload["url"]?.ToString() ?? "").Trim();
                if (!Uri.TryCreate(url, UriKind.Absolute, out var parsed) ||
                    (parsed.Scheme != Uri.UriSchemeHttp && parsed.Scheme != Uri.UriSchemeHttps))
                    throw new ArgumentException("仅支持打开 http/https 链接");
                _platform.OpenUrl(url);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "exportDiagnosticBundle":
                resultTask = Task.Run<object?>(() =>
                {
                    var (zipPath, fileName) = DiagnosticsService.ExportDiagnosticBundleZip();
                    _platform.ShareFile(zipPath, fileName, "application/zip", "分享测试诊断包");
                    return new { ok = true, fileName };
                });
                return true;

            case "canInstallPackages":
                resultTask = Task.FromResult<object?>(new { allowed = _platform.CanRequestPackageInstalls() });
                return true;

            case "openInstallPermissionSettings":
                _platform.OpenInstallUnknownAppsSettings();
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "downloadAndInstallLauncherUpdate":
                resultTask = DownloadAndInstallLauncherUpdateAsync();
                return true;

            case "installDownloadedLauncherApk":
            {
                string apkPath = (payload["apkPath"]?.ToString() ?? "").Trim();
                string updateDir = Path.GetFullPath(Path.Combine(PathsConfig.CacheDir, "apk_updates"));
                string fullApkPath = Path.GetFullPath(apkPath);
                if (!fullApkPath.StartsWith(updateDir + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
                    throw new UnauthorizedAccessException("仅允许安装应用更新缓存目录内的安装包");
                if (!_platform.CanRequestPackageInstalls())
                {
                    resultTask = Task.FromResult<object?>(new { ok = true, needsPermission = true, apkPath = fullApkPath });
                    return true;
                }
                _platform.InstallApk(fullApkPath);
                resultTask = Task.FromResult<object?>(new { ok = true, needsPermission = false, apkPath = fullApkPath });
                return true;
            }

            case "getSystemTheme":
                resultTask = Task.FromResult<object?>(
                    DynamicColorExtractor.GetSystemThemePayload(_platform.HostActivity));
                return true;

            case "syncSystemBars":
                _platform.ApplySystemBarStyle(
                    payload["isDark"]?.Value<bool>() ?? true,
                    payload["background"]?.ToString() ?? "#121411");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "launchGame":
                resultTask = _gameLaunch.LaunchAsync(
                    payload["profileId"]?.ToString(),
                    payload["saveFolderName"]?.ToString(),
                    payload["disableCriticalMods"]?.Value<bool>() == true);
                return true;

            default:
                resultTask = Task.FromResult<object?>(null);
                return false;
        }
    }

    internal static void StartStartupPrewarm()
    {
        long startedAt = Stopwatch.GetTimestamp();
        var snapshot = Task.Run<object?>(async () =>
        {
            try
            {
                return await BuildLauncherSnapshot();
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Launcher startup prewarm failed: {ex.Message}");
                return null;
            }
        });
        Interlocked.Exchange(ref _startupPrewarm, new StartupPrewarm(snapshot, startedAt));
    }

    internal static void InvalidateStartupPrewarm() => Interlocked.Exchange(ref _startupPrewarm, null);

    private object BuildBootstrapState()
    {
        long t0 = Stopwatch.GetTimestamp();
        var settings = LauncherSettings.Load();
        var systemTheme = DynamicColorExtractor.GetSystemThemePayload(_platform.HostActivity);

        object? snapshot = null;
        bool isLive = false;

        var prewarm = Volatile.Read(ref _startupPrewarm);
        if (prewarm != null &&
            prewarm.Snapshot.IsCompletedSuccessfully &&
            Stopwatch.GetElapsedTime(prewarm.StartedAt) <= TimeSpan.FromSeconds(5) &&
            prewarm.Snapshot.Result != null &&
            Interlocked.CompareExchange(ref _startupPrewarm, null, prewarm) == prewarm)
        {
            snapshot = prewarm.Snapshot.Result;
            isLive = true;
        }
        else
        {
            snapshot = TryReadSnapshotCacheRaw();
        }

        double ms = Stopwatch.GetElapsedTime(t0).TotalMilliseconds;
        PathsConfig.AppendLauncherLog(
            $"BootstrapState ready in {ms:F1}ms (hasSnapshot={snapshot != null}, isLive={isLive})");

        return new
        {
            settings,
            systemTheme,
            snapshot,
            isLive
        };
    }

    private static JRaw? TryReadSnapshotCacheRaw()
    {
        try
        {
            if (!File.Exists(PathsConfig.SnapshotCachePath)) return null;
            string raw = File.ReadAllText(PathsConfig.SnapshotCachePath).Trim();
            if (raw.Length < 2 || raw[0] != '{' || raw[^1] != '}') return null;
            return new JRaw(raw);
        }
        catch
        {
            return null;
        }
    }

    private static readonly object SnapshotWriteLock = new();
    private static long _snapshotWriteSequence;
    private static long _lastSavedSequence;
    private static string? _lastSavedJson;

    private static void SaveSnapshotCacheAsync(object snapshot)
    {
        long sequence = Interlocked.Increment(ref _snapshotWriteSequence);
        _ = Task.Run(() =>
        {
            try
            {
                lock (SnapshotWriteLock)
                {
                    if (sequence < _lastSavedSequence) return;
                    string json = JsonConvert.SerializeObject(snapshot);
                    if (json != _lastSavedJson || !File.Exists(PathsConfig.SnapshotCachePath))
                    {
                        AtomicFile.WriteAllText(PathsConfig.SnapshotCachePath, json);
                        _lastSavedJson = json;
                    }
                    _lastSavedSequence = sequence;
                }
            }
            catch { }
        });
    }

    private static async Task<object?> GetLauncherSnapshotAsync()
    {
        var prewarm = Interlocked.Exchange(ref _startupPrewarm, null);
        if (prewarm != null && Stopwatch.GetElapsedTime(prewarm.StartedAt) <= TimeSpan.FromSeconds(5))
        {
            var snapshot = await prewarm.Snapshot;
            if (snapshot != null) return snapshot;
        }

        return await BuildLauncherSnapshot();
    }

    private static async Task<object> BuildLauncherSnapshot()
    {
        var apkTask = ScanSnapshotPart("game APK", () =>
        {
            StardewApkTool.Refresh();
            return true;
        }, fallback: false);
        var pluginScan = new Lazy<List<ModFixPluginDto>>(ModFixService.ListPlugins);
        var modScan = new Lazy<ModScanResponseDto>(() => ModService.ScanMods(ensureDirectories: true, installedPlugins: pluginScan));
        var modsTask = ScanSnapshotPart<ModScanResponseDto?>("mods", () => modScan.Value, fallback: null);
        var modFixesTask = ScanSnapshotPart<List<ModFixPluginDto>?>("plugins", () => pluginScan.Value, fallback: null);
        var savesTask = ScanSnapshotPart<List<SaveItemDto>?>("saves", SaveService.ListSaves, fallback: null);
        var profilesTask = ScanSnapshotPart<ModProfilesStoreDto?>("mod profiles",
            () => ModProfileService.LoadStore(modScan), fallback: null);

        await Task.WhenAll(apkTask, modsTask, modFixesTask, savesTask, profilesTask);
        var mods = await modsTask;
        var modFixes = await modFixesTask;
        var saves = await savesTask;
        if (!await apkTask || mods == null || modFixes == null || saves == null)
            throw new RpcException("SNAPSHOT_SCAN_FAILED", "读取启动器状态失败，请重试");

        var snapshot = new
        {
            status = BuildStatusObject(mods, saves, modFixes),
            mods = mods.Mods,
            compatVersion = mods.CompatVersion,
            compatIncompatibleCount = mods.CompatIncompatibleCount,
            compatNeedsAttentionCount = mods.CompatNeedsAttentionCount,
            modFixes,
            saves,
            backups = (List<BackupListItemDto>?)null,
            storage = (object?)null,
            diagnostics = (DiagnosticsSnapshotDto?)null,
            profiles = await profilesTask
        };
        SaveSnapshotCacheAsync(snapshot);
        return snapshot;
    }

    private static Task<T> ScanSnapshotPart<T>(string section, Func<T> scan, T fallback) =>
        Task.Run(() =>
        {
            try
            {
                return scan();
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Launcher snapshot scan [{section}] failed: {ex.Message}");
                return fallback;
            }
        });

    private static object BuildStatusObject(ModScanResponseDto mods, List<SaveItemDto> saves, List<ModFixPluginDto> modFixes)
    {
        int issueModCount = mods.Mods.Count(m => m.Broken || m.IsDuplicate || m.MissingDependencies.Count > 0 || m.Compat?.HasIssue == true);
        string smapiVer = SmapiCoreManager.GetInstalledSmapiVersion();
        return new
        {
            gameInstalled = StardewApkTool.IsInstalled,
            gamePackage = StardewApkTool.CurrentPackageInfo?.PackageName ?? "",
            gameVersion = StardewApkTool.CurrentVersionString,
            gameSupported = StardewApkTool.IsGameVersionSupported,
            minSupportedGameVersion = StardewApkTool.MinSupportedVersion.ToString(),
            gameStore = StardewApkTool.StoreKind,
            smapiInstalled = SmapiCoreManager.IsInstalled,
            smapiVersion = smapiVer,
            smapiSupported = SmapiCoreManager.IsInstalled && SmapiCoreManager.IsVersionSupported(smapiVer),
            minSupportedSmapiVersion = SmapiCoreManager.MinSupportedSmapiVersion,
            cloneReady = GameCloner.IsCloneUpToDate(),
            rustCoreVersion = NativeCoreInterop.Version,
            androidApi = (int)Build.VERSION.SdkInt,
            totalModCount = mods.Mods.Count,
            enabledModCount = mods.Mods.Count(m => m.Enabled && !m.Broken),
            disabledModCount = mods.Mods.Count(m => !m.Enabled && !m.Broken),
            brokenModCount = mods.Mods.Count(m => m.Broken),
            issueModCount,
            modFixEnabledCount = modFixes.Count(f => f.Enabled),
            modFixTotalCount = modFixes.Count,
            saveCount = saves.Count,
            activeDataRoot = PathsConfig.ActiveDataRoot,
            launcherVersion = StardewApkTool.GetLauncherVersionName(),
            launcherVersionCode = StardewApkTool.GetLauncherVersionCode()
        };
    }

    private async Task<object?> DownloadAndInstallLauncherUpdateAsync()
    {
        var (apkPath, version, versionCode, fallbackUrl) = await OnlineRegistryService.DownloadOnlineLauncherApkAsync(
            (msg, pct) => _platform.EmitDownloadProgress("launcher", msg, pct, done: pct >= 100));

        if (!_platform.CanRequestPackageInstalls())
        {
            return new
            {
                ok = true,
                needsPermission = true,
                apkPath,
                version,
                versionCode,
                fallbackUrl
            };
        }

        _platform.InstallApk(apkPath);
        return new
        {
            ok = true,
            needsPermission = false,
            apkPath,
            version,
            versionCode,
            fallbackUrl
        };
    }

    private static object BuildStorageInfo() => new
    {
        assembliesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssembliesDir),
        assetsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssetsDir),
        modsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModsDir) + AtomicFile.ComputeDirectorySize(PathsConfig.DisabledModsDir),
        modFixesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModFixesDir),
        savesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.SavesDir) + AtomicFile.ComputeDirectorySize(PathsConfig.HiddenSavesDir),
        backupsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.BackupsDir) + AtomicFile.ComputeDirectorySize(PathsConfig.SmapiSaveBackupsDir),
        cacheBytes = ComputeCacheSize(),
        externalDir = PathsConfig.ExternalFilesDir,
        activeDataRoot = PathsConfig.ActiveDataRoot
    };

    private static IEnumerable<FileSystemInfo> EnumerateClearableCacheEntries()
    {
        var appCache = new DirectoryInfo(PathsConfig.CacheDir);
        if (appCache.Exists)
        {
            foreach (var entry in appCache.EnumerateFileSystemInfos())
            {
                if (entry is DirectoryInfo &&
                    entry.Name.Equals("share_exports", StringComparison.OrdinalIgnoreCase))
                    continue;
                yield return entry;
            }
        }

        yield return new DirectoryInfo(PathsConfig.SmapiCacheDir);
    }

    private static long ComputeCacheSize()
    {
        long size = 0;
        foreach (var entry in EnumerateClearableCacheEntries())
        {
            if (entry is FileInfo file)
            {
                try { size += file.Length; }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            else
            {
                size += AtomicFile.ComputeDirectorySize(entry.FullName);
            }
        }
        return size;
    }

    private static void ClearCache()
    {
        StorageMaintenance.ClearSmapiRewriteCache();
        foreach (var entry in EnumerateClearableCacheEntries())
        {
            if (entry is DirectoryInfo)
                AtomicFile.ClearDirectoryRecursive(entry.FullName);
            else
                AtomicFile.TryDeleteFile(entry.FullName);
        }
    }

    public void ImportFromContentUris(List<Android.Net.Uri> uris, string importKind)
    {
        if (uris.Count == 0) return;
        _ = Task.Run(() =>
        {
            if (uris.Count > 1)
                _platform.EmitToast($"开始批量导入 {uris.Count} 个压缩包...", "IMPORT_BATCH_START");

            int modCount = 0;
            int modConfigPreservedCount = 0;
            int saveCount = 0;
            int saveSkipped = 0;
            int fixCount = 0;
            string smapiVer = string.Empty;
            var profileDetails = new List<string>();
            var importedProfiles = new List<ModProfileImportResult>();
            int reroutedCount = 0;
            var errors = new List<string>();

            foreach (var uri in uris)
            {
                string tempFile = Path.Combine(PathsConfig.StagingDir, $"import-{Guid.NewGuid():N}.archive");
                try
                {
                    Directory.CreateDirectory(PathsConfig.StagingDir);
                    using (var input = _platform.HostActivity.ContentResolver?.OpenInputStream(uri)
                        ?? throw new IOException("无法读取所选文件"))
                    using (var output = File.Create(tempFile))
                    {
                        input.CopyTo(output);
                    }

                    var res = ArchiveImportService.ImportSmart(tempFile, importKind);
                    if (res.AutoRerouted) reroutedCount++;

                    switch (res.DetectedKind)
                    {
                        case DetectedArchiveKind.Mod:
                            modCount += res.ItemCount;
                            modConfigPreservedCount += res.ConfigPreservedCount;
                            break;
                        case DetectedArchiveKind.Save:
                            saveCount += res.ItemCount;
                            saveSkipped += res.SkippedCount;
                            break;
                        case DetectedArchiveKind.ModFix:
                            fixCount += res.ItemCount;
                            break;
                        case DetectedArchiveKind.SmapiCore:
                            smapiVer = res.Detail;
                            break;
                        case DetectedArchiveKind.ModProfile:
                            if (!string.IsNullOrWhiteSpace(res.Detail))
                                profileDetails.Add(res.Detail);
                            if (res.ProfileImportResult != null)
                                importedProfiles.Add(res.ProfileImportResult);
                            break;
                    }
                }
                catch (Exception ex)
                {
                    errors.Add(ex.Message);
                }
                finally
                {
                    AtomicFile.TryDeleteFile(tempFile);
                }
            }

            var parts = new List<string>();
            if (modCount > 0)
            {
                parts.Add(modConfigPreservedCount > 0
                    ? $"{modCount} 个模组（已保留配置升级 {modConfigPreservedCount} 个）"
                    : $"{modCount} 个模组");
            }
            if (saveCount > 0 || saveSkipped > 0)
            {
                parts.Add(saveSkipped > 0
                    ? $"{saveCount} 个存档（跳过 {saveSkipped} 个已存在）"
                    : $"{saveCount} 个存档");
            }
            if (fixCount > 0) parts.Add($"{fixCount} 个兼容补丁");
            if (!string.IsNullOrEmpty(smapiVer)) parts.Add($"SMAPI v{smapiVer}");
            if (profileDetails.Count > 0) parts.Add($"模组方案 {string.Join("、", profileDetails)}");

            if (parts.Count > 0)
            {
                string prefix = reroutedCount > 0 ? "已智能识别并导入：" : "已导入：";
                string suffix = errors.Count > 0 ? $"（另有 {errors.Count} 个文件失败）" : "";
                _platform.EmitToast($"{prefix}{string.Join("、", parts)}{suffix}", "IMPORT_SUCCESS");
                _platform.EmitRefresh();
                foreach (var imp in importedProfiles)
                {
                    if (imp.MissingCount > 0)
                    {
                        _platform.EmitEvent("modProfileImported", imp);
                    }
                }
            }
            else if (errors.Count > 0)
            {
                _platform.EmitToast($"导入失败：{errors[0]}", "IMPORT_FAILED");
            }
        });
    }
}
