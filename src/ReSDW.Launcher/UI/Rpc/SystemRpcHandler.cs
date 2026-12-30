using System.Diagnostics;
using Android.OS;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles launcher snapshot/status, settings, storage/cache, diagnostics,
/// clipboard/theme/system-bars, external archive import, and game launch orchestration.
/// </summary>
public sealed class SystemRpcHandler
{
    private sealed record StartupPrewarm(Task<object?> Snapshot, long StartedAt, HostLanguage Language);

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

            case "getSettings":
                resultTask = Task.FromResult<object?>(LauncherSettings.Load());
                return true;

            case "saveSettings":
            {
                var existing = LauncherSettings.Load();
                var settings = payload.ToObject<LauncherSettings>() ?? new LauncherSettings();
                // Preserve server-verified beta channel state unless explicitly changed via SmapiRpcHandler
                if (!payload.ContainsKey("updateChannel"))
                    settings.UpdateChannel = existing.UpdateChannel;
                if (!payload.ContainsKey("betaPasscodeHash"))
                    settings.BetaPasscodeHash = existing.BetaPasscodeHash;
                var previous = HostLocale.Current;
                settings.Save();
                HostLocale.RefreshFromSettings(settings);
                if (HostLocale.Current != previous) InvalidateStartupPrewarm();
                if (!settings.EnableRemoteCoop)
                {
                    try { RemoteCoopService.Disconnect(); } catch { }
                }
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

                string pkg = provider == "deepseek" ? "com.deepseek.chat" : "com.larus.nova";
                string url = provider == "deepseek"
                    ? "https://chat.deepseek.com/"
                    : "https://www.doubao.com/chat/";

                resultTask = OpenAiProviderAsync(pkg, url, prompt.Length);
                return true;
            }

            case "getAiConfig":
                resultTask = Task.FromResult<object?>(AiDiagnosisService.GetPublicConfig());
                return true;

            case "getAiDiagnosisState":
                resultTask = Task.FromResult<object?>(AiDiagnosisService.GetDiagnosisState());
                return true;

            case "saveAiConfig":
                resultTask = Task.FromResult<object?>(AiDiagnosisService.SaveConfig(
                    preset: payload["preset"]?.ToString(),
                    baseUrl: payload["baseUrl"]?.ToString(),
                    model: payload["model"]?.ToString(),
                    apiKey: payload["apiKey"]?.ToString(),
                    clearApiKey: payload["clearApiKey"]?.Value<bool>() ?? false));
                return true;

            case "runAiDiagnosis":
                resultTask = AiDiagnosisService.DiagnoseAsync().ContinueWith<object?>(t => t.GetAwaiter().GetResult());
                return true;

            case "fetchAiModels":
                resultTask = AiDiagnosisService.FetchModelsAsync(
                    payload["baseUrl"]?.ToString(),
                    payload["apiKey"]?.ToString())
                    .ContinueWith<object?>(t => new { ok = true, models = t.GetAwaiter().GetResult() });
                return true;

            case "copyText":
                _platform.CopyToClipboard(payload["text"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "openUrl":
            {
                string url = (payload["url"]?.ToString() ?? "").Trim();
                if (!Uri.TryCreate(url, UriKind.Absolute, out var parsed) ||
                    (parsed.Scheme != Uri.UriSchemeHttp && parsed.Scheme != Uri.UriSchemeHttps))
                    throw new ArgumentException(HostStrings.Get("rpc.url"));
                _platform.OpenUrl(url);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "openModBrowser":
            {
                string url = (payload["url"]?.ToString() ?? "").Trim();
                if (string.IsNullOrEmpty(url))
                    url = ModBrowserActivity.DefaultNexusUrl;
                if (!Uri.TryCreate(url, UriKind.Absolute, out var parsed) ||
                    (parsed.Scheme != Uri.UriSchemeHttp && parsed.Scheme != Uri.UriSchemeHttps))
                    throw new ArgumentException(HostStrings.Get("rpc.url"));
                string? title = payload["title"]?.ToString();
                string? themeJson = payload["theme"] is JObject themeObj ? themeObj.ToString(Formatting.None) : null;
                _platform.OpenModBrowser(url, title, themeJson);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "openModDownloads":
                _platform.OpenModDownloads();
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "openAlipayDonate":
            {
                string qrUrl = (payload["qrUrl"]?.ToString() ?? "").Trim();
                if (!Uri.TryCreate(qrUrl, UriKind.Absolute, out var parsed) ||
                    parsed.Scheme != Uri.UriSchemeHttps ||
                    !string.Equals(parsed.Host, "qr.alipay.com", StringComparison.OrdinalIgnoreCase))
                    throw new ArgumentException(HostStrings.Get("rpc.url"));
                resultTask = OpenAlipayDonateAsync(qrUrl);
                return true;
            }

            case "saveDonateImage":
            {
                string base64 = (payload["base64"]?.ToString() ?? "").Trim();
                string rawName = (payload["fileName"]?.ToString() ?? "ReSDW_Donate.png").Trim();
                bool openWeChatScan = payload["openWeChatScan"]?.Value<bool>() == true;
                if (string.IsNullOrWhiteSpace(base64))
                    throw new ArgumentException("Image payload is empty.");
                byte[] bytes = Convert.FromBase64String(base64);
                if (bytes.Length == 0 || bytes.Length > 2 * 1024 * 1024)
                    throw new ArgumentException("Image payload size is invalid.");
                string safeName = Path.GetFileName(rawName);
                if (string.IsNullOrWhiteSpace(safeName)) safeName = "ReSDW_Donate.png";
                string mimeType = safeName.EndsWith(".jpg", StringComparison.OrdinalIgnoreCase) ||
                                  safeName.EndsWith(".jpeg", StringComparison.OrdinalIgnoreCase)
                    ? "image/jpeg"
                    : "image/png";
                resultTask = SaveDonateImageAsync(bytes, safeName, mimeType, openWeChatScan);
                return true;
            }

            case "exportDiagnosticBundle":
                resultTask = Task.Run<object?>(() =>
                {
                    var (zipPath, fileName) = DiagnosticsService.ExportDiagnosticBundleZip();
                    _platform.ShareFile(zipPath, fileName, "application/zip", HostStrings.Get("rpc.diagnostics"));
                    return new { ok = true, fileName };
                });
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
                    throw new UnauthorizedAccessException(HostStrings.Get("rpc.update"));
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

    private async Task<object?> OpenAiProviderAsync(string packageName, string fallbackUrl, int copiedLength)
    {
        bool openedApp = await _platform.TryLaunchAppOrOpenUrlAsync(packageName, fallbackUrl);
        return new
        {
            ok = true,
            copiedLength,
            openedApp,
            openedUrl = openedApp ? "" : fallbackUrl
        };
    }

    private async Task<object?> OpenAlipayDonateAsync(string qrUrl)
    {
        bool openedApp = await _platform.TryOpenAlipayQrAsync(qrUrl);
        return new { ok = true, openedApp };
    }

    private async Task<object?> SaveDonateImageAsync(byte[] bytes, string fileName, string mimeType, bool openWeChatScan)
    {
        bool openedApp = await _platform.SaveImageToGalleryAndMaybeOpenWeChatScanAsync(bytes, fileName, mimeType, openWeChatScan);
        return new { ok = true, saved = true, openedApp, fileName };
    }

    internal static void StartStartupPrewarm()
    {
        var language = HostLocale.Current;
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
        Interlocked.Exchange(ref _startupPrewarm, new StartupPrewarm(snapshot, startedAt, language));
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
        if (prewarm != null && prewarm.Language == HostLocale.Current &&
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
            // The language marker is the first field, so large snapshots need no second parse.
            if (!raw.StartsWith("{\"language\":\"" + HostLocale.Code(HostLocale.Current) + "\"", StringComparison.Ordinal))
                return null;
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
        if (prewarm != null && prewarm.Language == HostLocale.Current && Stopwatch.GetElapsedTime(prewarm.StartedAt) <= TimeSpan.FromSeconds(5))
        {
            var snapshot = await prewarm.Snapshot;
            if (snapshot != null && prewarm.Language == HostLocale.Current) return snapshot;
        }

        return await BuildLauncherSnapshot();
    }

    private static async Task<object> BuildLauncherSnapshot()
    {
        var language = HostLocale.Code(HostLocale.Current);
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
            throw new RpcException("SNAPSHOT_SCAN_FAILED", HostStrings.Get("rpc.snapshot"));

        var snapshot = new
        {
            language,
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
            gameUnsupportedReason = StardewApkTool.UnsupportedReason,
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
            int totalFiles = uris.Count;
            _platform.EmitImportProgress(
                stage: "prepare",
                message: totalFiles > 1
                    ? HostStrings.Format("import.preparing", totalFiles)
                    : HostStrings.Get("import.reading"),
                percent: 0,
                fileIndex: 1,
                totalFiles: totalFiles);

            int modCount = 0;
            int modConfigPreservedCount = 0;
            int modTranslationReappliedCount = 0;
            int saveCount = 0;
            int saveSkipped = 0;
            var saveDetails = new List<string>();
            int fixCount = 0;
            string smapiVer = string.Empty;
            var profileDetails = new List<string>();
            var importedProfiles = new List<ModProfileImportResult>();
            var appliedTranslations = new List<string>();
            var appliedPortraits = new List<string>();
            var appliedOverlays = new List<string>();
            var pendingTranslations = new List<PendingTranslationPromptDto>();
            int reroutedCount = 0;
            var rejectedXnbFiles = new List<string>();
            var errors = new List<string>();

            var stagedFiles = new List<(string TempPath, string ShortName, DetectedArchiveKind Kind)>(totalFiles);
            try
            {
                Directory.CreateDirectory(PathsConfig.StagingDir);

                // Phase 1: Copy all selected URIs to staging & detect kind so translations always run AFTER mods
                for (int i = 0; i < uris.Count; i++)
                {
                    var uri = uris[i];
                    int fileIndex = i + 1;
                    var (displayName, knownSizeBytes) = QueryContentUriMeta(uri);
                    string shortName = string.IsNullOrWhiteSpace(displayName)
                        ? HostStrings.Format("import.archive", fileIndex)
                        : displayName;

                    string ext = Path.GetExtension(shortName);
                    string safeExt = ext.Equals(".json", StringComparison.OrdinalIgnoreCase)
                        ? ".json"
                        : ext.Equals(".png", StringComparison.OrdinalIgnoreCase)
                            ? ".png"
                            : ext.Equals(".xnb", StringComparison.OrdinalIgnoreCase)
                                ? ".xnb"
                                : ".archive";
                    string tempFile = Path.Combine(PathsConfig.StagingDir, $"import-{Guid.NewGuid():N}{safeExt}");
                    try
                    {
                        void EmitCopyStage(string msg, int localPct)
                        {
                            int overallPct = totalFiles > 1
                                ? (int)Math.Round(((i * 100.0 + localPct) / totalFiles) * 0.30)
                                : localPct;
                            _platform.EmitImportProgress(
                                stage: "copy",
                                message: msg,
                                percent: Math.Clamp(overallPct, 1, 99),
                                fileIndex: fileIndex,
                                totalFiles: totalFiles,
                                fileName: shortName);
                        }

                        EmitCopyStage(
                            knownSizeBytes > 0
                                ? HostStrings.Format("import.readStart", FormatMb(knownSizeBytes))
                                : HostStrings.Get("import.selection"),
                            2);

                        using (var input = _platform.HostActivity.ContentResolver?.OpenInputStream(uri)
                            ?? throw new IOException(HostStrings.Get("import.readFailed")))
                        using (var output = new FileStream(tempFile, FileMode.Create, FileAccess.Write, FileShare.None, 131072))
                        {
                            byte[] buffer = new byte[131072];
                            long copied = 0;
                            long lastEmitMs = System.Environment.TickCount64;
                            int read;
                            while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                            {
                                output.Write(buffer, 0, read);
                                copied += read;
                                long now = System.Environment.TickCount64;
                                if (now - lastEmitMs >= 80)
                                {
                                    lastEmitMs = now;
                                    int copyPct = knownSizeBytes > 0
                                        ? 2 + (int)Math.Round(Math.Min(1.0, (double)copied / knownSizeBytes) * 22.0)
                                        : 12;
                                    string copyMsg = knownSizeBytes > 0
                                        ? HostStrings.Format("import.progress", FormatMb(copied), FormatMb(knownSizeBytes))
                                        : HostStrings.Format("import.bytes", FormatMb(copied));
                                    EmitCopyStage(copyMsg, copyPct);
                                }
                            }
                        }

                        bool skipKindProbe = string.Equals(importKind, "mod_portrait", StringComparison.OrdinalIgnoreCase)
                            || string.Equals(importKind, "mod_overlay", StringComparison.OrdinalIgnoreCase)
                            || string.Equals(importKind, "mod_translation", StringComparison.OrdinalIgnoreCase);
                        var kind = totalFiles > 1 && !skipKindProbe
                            ? ArchiveImportService.DetectArchiveKind(tempFile, shortName)
                            : DetectedArchiveKind.Unknown;
                        stagedFiles.Add((tempFile, shortName, kind));
                    }
                    catch (Exception ex)
                    {
                        errors.Add(ex.Message);
                        AtomicFile.TryDeleteFile(tempFile);
                    }
                }

                // Order: non-translation items first (e.g. Mod base packages), ModTranslation items last
                var ordered = stagedFiles
                    .OrderBy(item => item.Kind == DetectedArchiveKind.ModTranslation ? 1 : 0)
                    .ToList();

                // Phase 2: Import in dependency-friendly order
                for (int i = 0; i < ordered.Count; i++)
                {
                    var (tempFile, shortName, _) = ordered[i];
                    int fileIndex = i + 1;
                    try
                    {
                        void EmitExtractStage(string stageMsg, int localPct, int doneEntries, int totalEntries)
                        {
                            int clampedLocal = Math.Clamp(localPct, 25, 100);
                            int overallPct = ordered.Count > 1
                                ? 30 + (int)Math.Round(((i * 100.0 + clampedLocal) / ordered.Count) * 0.69)
                                : clampedLocal;
                            _platform.EmitImportProgress(
                                stage: "extract",
                                message: stageMsg,
                                percent: Math.Clamp(overallPct, 1, 99),
                                fileIndex: fileIndex,
                                totalFiles: ordered.Count,
                                fileName: shortName,
                                extractedEntries: doneEntries,
                                totalEntries: totalEntries);
                        }

                        var res = ArchiveImportService.ImportSmart(
                            tempFile,
                            importKind,
                            EmitExtractStage,
                            shortName);
                        if (res.AutoRerouted) reroutedCount++;

                        switch (res.DetectedKind)
                        {
                            case DetectedArchiveKind.Mod:
                                modCount += res.ItemCount;
                                modConfigPreservedCount += res.ConfigPreservedCount;
                                modTranslationReappliedCount += res.TranslationReappliedCount;
                                break;
                            case DetectedArchiveKind.Save:
                                saveCount += res.ItemCount;
                                saveSkipped += res.SkippedCount;
                                if (!string.IsNullOrWhiteSpace(res.Detail))
                                    saveDetails.Add(res.Detail);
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
                            case DetectedArchiveKind.ModTranslation:
                                if (res.PendingTranslations.Count > 0)
                                    pendingTranslations.AddRange(res.PendingTranslations);
                                else if (res.PendingTranslation != null)
                                    pendingTranslations.Add(res.PendingTranslation);
                                if (res.AppliedTranslations.Count > 0)
                                    appliedTranslations.AddRange(res.AppliedTranslations);
                                else if (!string.IsNullOrWhiteSpace(res.Detail))
                                    appliedTranslations.Add(res.Detail);
                                break;
                            case DetectedArchiveKind.ModPortrait:
                                if (!string.IsNullOrWhiteSpace(res.Detail))
                                    appliedPortraits.Add(res.Detail);
                                break;
                            case DetectedArchiveKind.ModOverlay:
                                if (!string.IsNullOrWhiteSpace(res.Detail))
                                    appliedOverlays.Add(res.Detail);
                                break;
                        }
                    }
                    catch (LegacyXnbModException xnbEx)
                    {
                        rejectedXnbFiles.Add(string.IsNullOrWhiteSpace(xnbEx.SourceName) ? shortName : xnbEx.SourceName);
                    }
                    catch (Exception ex)
                    {
                        errors.Add(ex.Message);
                    }
                }
            }
            finally
            {
                foreach (var item in stagedFiles)
                    AtomicFile.TryDeleteFile(item.TempPath);

                _platform.EmitImportProgress(
                    stage: "done",
                    message: string.Empty,
                    percent: 100,
                    fileIndex: totalFiles,
                    totalFiles: totalFiles,
                    done: true);
            }

            if (string.Equals(importKind, "mod_overlay", StringComparison.OrdinalIgnoreCase))
                ModTranslationService.ClearPendingDirectOverlayTarget();
            if (string.Equals(importKind, "mod_portrait", StringComparison.OrdinalIgnoreCase))
                PortraitureService.ClearPendingPortraitPackName();

            var parts = new List<string>();
            if (modCount > 0)
            {
                var notes = new List<string>();
                if (modConfigPreservedCount > 0) notes.Add(HostStrings.Format("import.kept", modConfigPreservedCount));
                if (modTranslationReappliedCount > 0) notes.Add(HostStrings.Format("import.reapplied", modTranslationReappliedCount));
                parts.Add(notes.Count > 0
                    ? HostStrings.Format("import.modsDetailed", modCount, string.Join(HostStrings.Get("import.separator"), notes))
                    : HostStrings.Format("import.mods", modCount));
            }
            if (appliedTranslations.Count > 0)
            {
                parts.Add(appliedTranslations.Count == 1
                    ? HostStrings.Format("import.applied", appliedTranslations[0])
                    : HostStrings.Format("import.appliedCount", appliedTranslations.Count));
            }
            if (appliedPortraits.Count > 0)
            {
                parts.Add(HostStrings.Format("import.portraitApplied", string.Join(HostStrings.Get("import.separator"), appliedPortraits)));
            }
            if (appliedOverlays.Count > 0)
            {
                parts.Add(HostStrings.Format("import.overlayApplied", string.Join(HostStrings.Get("import.separator"), appliedOverlays.Distinct(StringComparer.OrdinalIgnoreCase))));
            }
            if (saveCount > 0 || saveSkipped > 0 || saveDetails.Count > 0)
            {
                var saveNotes = new List<string>();
                if (saveSkipped > 0) saveNotes.Add(HostStrings.Format("import.skipExisting", saveSkipped));
                if (saveDetails.Count > 0) saveNotes.Add(string.Join(HostStrings.Get("import.errorSeparator"), saveDetails));
                parts.Add(saveNotes.Count > 0
                    ? HostStrings.Format("import.savesDetailed", saveCount, string.Join(HostStrings.Get("import.separator"), saveNotes))
                    : HostStrings.Format("import.saves", saveCount));
            }
            if (fixCount > 0) parts.Add(HostStrings.Format("import.patches", fixCount));
            if (!string.IsNullOrEmpty(smapiVer)) parts.Add($"SMAPI v{smapiVer}");
            if (profileDetails.Count > 0) parts.Add(HostStrings.Format("import.profiles", string.Join(HostStrings.Get("import.separator"), profileDetails)));

            if (parts.Count > 0)
            {
                bool standaloneFormatted = parts.Count == 1 && (appliedTranslations.Count > 0 || appliedPortraits.Count > 0 || appliedOverlays.Count > 0);
                string summaryText = standaloneFormatted
                    ? parts[0]
                    : HostStrings.Format(reroutedCount > 0 ? "import.detected" : "import.imported",
                        string.Join(HostStrings.Get("import.separator"), parts));
                string suffix = errors.Count > 0 ? HostStrings.Format("import.failures", errors.Count) : "";
                _platform.EmitToast($"{summaryText}{suffix}", "IMPORT_SUCCESS");
                _platform.EmitRefresh();
                foreach (var imp in importedProfiles)
                {
                    if (imp.MissingCount > 0 || imp.HasExtras)
                    {
                        _platform.EmitEvent("modProfileImported", imp);
                    }
                }
            }
            else if (errors.Count > 0)
            {
                _platform.EmitToast(HostStrings.Format("import.failed", errors[0]), "IMPORT_FAILED");
            }

            if (rejectedXnbFiles.Count > 0)
            {
                _platform.EmitEvent("legacyXnbRejected", new
                {
                    files = rejectedXnbFiles,
                    message = ArchiveImportService.LegacyXnbRejectMessage
                });
            }

            foreach (var pending in pendingTranslations)
            {
                _platform.EmitEvent("translationTargetRequired", pending);
            }
        });
    }

    private (string? displayName, long sizeBytes) QueryContentUriMeta(Android.Net.Uri uri)
    {
        string? name = null;
        long size = -1;
        try
        {
            using var cursor = _platform.HostActivity.ContentResolver?.Query(
                uri,
                [Android.Provider.IOpenableColumns.DisplayName, Android.Provider.IOpenableColumns.Size],
                null,
                null,
                null);
            if (cursor != null && cursor.MoveToFirst())
            {
                int nameIdx = cursor.GetColumnIndex(Android.Provider.IOpenableColumns.DisplayName);
                if (nameIdx >= 0 && !cursor.IsNull(nameIdx))
                    name = cursor.GetString(nameIdx);
                int sizeIdx = cursor.GetColumnIndex(Android.Provider.IOpenableColumns.Size);
                if (sizeIdx >= 0 && !cursor.IsNull(sizeIdx))
                    size = cursor.GetLong(sizeIdx);
            }
        }
        catch { }

        if (size <= 0)
        {
            try
            {
                using var afd = _platform.HostActivity.ContentResolver?.OpenAssetFileDescriptor(uri, "r");
                if (afd != null && afd.Length > 0)
                    size = afd.Length;
            }
            catch { }
        }
        return (name, size);
    }

    private static string FormatMb(long bytes)
    {
        if (bytes < 1024 * 1024)
            return $"{Math.Max(1, bytes / 1024)} KB";
        return $"{bytes / (1024.0 * 1024.0):F1} MB";
    }
}
