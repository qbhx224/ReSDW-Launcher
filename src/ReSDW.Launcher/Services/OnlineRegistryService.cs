using System.Diagnostics;
using System.Security.Cryptography;
using System.Text;
using Mono.Cecil;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class MirrorEndpoint
{
    [JsonProperty("id")] public string Id { get; set; } = string.Empty;
    [JsonProperty("name")] public string Name { get; set; } = string.Empty;
    [JsonProperty("baseUrl")] public string BaseUrl { get; set; } = string.Empty;
}

/// <summary>
/// 3-mirror online distribution client (Tencent CNB -> Cloudflare R2 -> GitHub Raw)
/// for downloading and updating SMAPI-Android core and SDWModFixes plugins with strict SHA-256 verification.
/// </summary>
public static class OnlineRegistryService
{
    private static readonly HttpClient Http = new()
    {
        Timeout = Timeout.InfiniteTimeSpan
    };

    private static List<MirrorEndpoint> DefaultMirrors => new()
    {
        new() { Id = "cnb", Name = HostStrings.Get("registry.cnb"), BaseUrl = "https://cnb.cool/resdw/resdw-github-sync/-/git/raw/main" },
        new() { Id = "r2", Name = HostStrings.Get("registry.r2"), BaseUrl = "https://resdw.qbhx123.top" },
        new() { Id = "github", Name = HostStrings.Get("registry.github"), BaseUrl = "https://raw.githubusercontent.com/qbhx224/resdw-registry/main" }
    };

    private static readonly object CacheLock = new();
    private static readonly SemaphoreSlim CompatUpdateGate = new(1, 1);
    private static (string Path, string Sha256)? _pendingCompatRefresh;
    private static readonly TimeSpan RegistryFetchTimeout = TimeSpan.FromSeconds(10);
    private static JObject? _cachedRawRegistry;
    private static DateTime _cacheAtUtc = DateTime.MinValue;
    private static MirrorEndpoint? _lastWorkingMirror;
    private static JArray? _dynamicMirrors;
    private static Task<(JObject registry, MirrorEndpoint usedMirror)>? _inFlightRegistryFetch;
    private static DateTime _betaAccessCheckedAtUtc = DateTime.MinValue;
    private static bool _betaAccessLastValid;

    public static void InvalidateCache()
    {
        lock (CacheLock)
        {
            _cachedRawRegistry = null;
            _cacheAtUtc = DateTime.MinValue;
            _inFlightRegistryFetch = null;
            _betaAccessCheckedAtUtc = DateTime.MinValue;
            _betaAccessLastValid = false;
        }
    }

    internal static string ComputeBetaPasscodeHash(string salt, string passcode)
    {
        string normalized = $"{salt}:{passcode.Trim().ToUpperInvariant()}";
        byte[] bytes = SHA256.HashData(Encoding.UTF8.GetBytes(normalized));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }

    public static object GetUpdateChannelStatus()
    {
        var settings = LauncherSettings.Load();
        bool isBeta = settings.UpdateChannel == "beta" && !string.IsNullOrWhiteSpace(settings.BetaPasscodeHash);
        return new
        {
            channel = isBeta ? "beta" : "stable",
            isBeta
        };
    }

    public static async Task<object> VerifyAndUnlockBetaChannelAsync(string passcode)
    {
        string trimmed = (passcode ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(trimmed))
            throw new ArgumentException(HostStrings.Get("registry.betaEmptyPasscode"));

        var (access, _) = await FetchBetaAccessAsync();
        bool enabled = access["enabled"]?.Value<bool>() ?? false;
        if (!enabled)
            throw new InvalidOperationException(HostStrings.Get("registry.betaClosed"));

        string salt = access["salt"]?.ToString() ?? "resdw-beta-v1";
        string hash = ComputeBetaPasscodeHash(salt, trimmed);
        var hashes = access["passcodeHashes"]?.Values<string>()
            .Where(h => !string.IsNullOrWhiteSpace(h))
            .Select(h => h!.Trim().ToLowerInvariant())
            .ToHashSet(StringComparer.OrdinalIgnoreCase) ?? [];

        if (!hashes.Contains(hash))
            throw new UnauthorizedAccessException(HostStrings.Get("registry.betaInvalidPasscode"));

        var settings = LauncherSettings.Load();
        settings.UpdateChannel = "beta";
        settings.BetaPasscodeHash = hash;
        settings.Save();
        InvalidateCache();
        ModCompatService.ResetCache();

        lock (CacheLock)
        {
            _betaAccessCheckedAtUtc = DateTime.UtcNow;
            _betaAccessLastValid = true;
        }

        string label = access["label"]?.ToString()?.Trim() ?? "Beta";
        PathsConfig.AppendLauncherLog($"Unlocked beta update channel ({label}).");
        return new
        {
            ok = true,
            channel = "beta",
            isBeta = true,
            label
        };
    }

    public static object ExitBetaChannel()
    {
        var settings = LauncherSettings.Load();
        settings.UpdateChannel = "stable";
        settings.BetaPasscodeHash = "";
        settings.Save();
        InvalidateCache();
        ModCompatService.ResetCache();
        PathsConfig.AppendLauncherLog("Exited beta update channel; switched back to stable.");
        return new
        {
            ok = true,
            channel = "stable",
            isBeta = false
        };
    }

    private static async Task<(JObject access, MirrorEndpoint usedMirror)> FetchBetaAccessAsync()
    {
        var mirrors = GetOrderedMirrors();
        var errors = new List<string>();
        foreach (var mirror in mirrors)
        {
            string url = $"{mirror.BaseUrl}/beta/access.json";
            try
            {
                using var cts = new CancellationTokenSource(RegistryFetchTimeout);
                using var resp = await Http.GetAsync(url, cts.Token);
                resp.EnsureSuccessStatusCode();
                string json = await resp.Content.ReadAsStringAsync(cts.Token);
                return (JObject.Parse(json), mirror);
            }
            catch (Exception ex)
            {
                errors.Add($"{mirror.Name}: {FormatNetworkError(ex)}");
            }
        }
        throw new IOException(HostStrings.Format("registry.unavailable", string.Join(HostStrings.Get("import.errorSeparator"), errors)));
    }

    private static async Task<bool> EnsureBetaAccessStillValidAsync(LauncherSettings settings)
    {
        if (settings.UpdateChannel != "beta" || string.IsNullOrWhiteSpace(settings.BetaPasscodeHash))
            return false;

        lock (CacheLock)
        {
            if (_betaAccessLastValid && (DateTime.UtcNow - _betaAccessCheckedAtUtc) < TimeSpan.FromMinutes(3))
                return true;
        }

        try
        {
            var (access, _) = await FetchBetaAccessAsync();
            bool enabled = access["enabled"]?.Value<bool>() ?? false;
            var hashes = access["passcodeHashes"]?.Values<string>()
                .Where(h => !string.IsNullOrWhiteSpace(h))
                .Select(h => h!.Trim().ToLowerInvariant())
                .ToHashSet(StringComparer.OrdinalIgnoreCase) ?? [];

            bool valid = enabled && hashes.Contains(settings.BetaPasscodeHash.Trim().ToLowerInvariant());
            if (!valid)
            {
                settings.UpdateChannel = "stable";
                settings.BetaPasscodeHash = "";
                settings.Save();
                PathsConfig.AppendLauncherLog("Beta channel passcode expired or disabled; reverted to stable channel.");
            }
            lock (CacheLock)
            {
                _betaAccessCheckedAtUtc = DateTime.UtcNow;
                _betaAccessLastValid = valid;
            }
            return valid;
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Beta access re-check skipped due to network error: {ex.Message}");
            return false;
        }
    }

    static OnlineRegistryService()
    {
        string ver = "0.9.0-beta.1";
        try
        {
            string detected = StardewApkTool.GetLauncherVersionName();
            if (!string.IsNullOrWhiteSpace(detected) && detected != "unknown")
                ver = detected;
        }
        catch { }
        Http.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", $"ReSDW-Launcher/{ver}");
    }

    private static List<MirrorEndpoint> GetOrderedMirrors()
    {
        // Start from dynamic mirrors if fetched, merged with defaults so we never lose a fallback route
        var pool = new List<MirrorEndpoint>();
        var dynamicMirrors = _dynamicMirrors?.OfType<JObject>().Select(item =>
        {
            string mirrorId = item["id"]?.ToString().Trim() ?? "";
            return new MirrorEndpoint
            {
                Id = mirrorId,
                Name = LocalizedMetadata.Text(item, "name", mirrorId, defaultKey: $"registry.{mirrorId.ToLowerInvariant()}").Trim(),
                BaseUrl = item["baseUrl"]?.ToString().Trim() ?? ""
            };
        }) ?? [];
        foreach (var m in dynamicMirrors.Concat(DefaultMirrors))
        {
            if (string.IsNullOrWhiteSpace(m.Id) || string.IsNullOrWhiteSpace(m.BaseUrl)) continue;
            if (!pool.Any(x => x.Id.Equals(m.Id, StringComparison.OrdinalIgnoreCase)))
                pool.Add(new MirrorEndpoint { Id = m.Id, Name = m.Name, BaseUrl = m.BaseUrl.TrimEnd('/') });
        }

        string pref = (LauncherSettings.Load().DownloadMirror ?? "auto").Trim().ToLowerInvariant();
        if (pref != "auto")
        {
            var preferred = pool.FirstOrDefault(m => m.Id.Equals(pref, StringComparison.OrdinalIgnoreCase));
            if (preferred != null)
            {
                pool.Remove(preferred);
                pool.Insert(0, preferred);
                return pool;
            }
        }

        // In auto mode, prioritize CNB first for Mainland China speed, or last working mirror if known
        if (_lastWorkingMirror != null)
        {
            var last = pool.FirstOrDefault(m => m.Id.Equals(_lastWorkingMirror.Id, StringComparison.OrdinalIgnoreCase));
            if (last != null)
            {
                pool.Remove(last);
                pool.Insert(0, last);
                return pool;
            }
        }

        // Ensure default auto priority is cnb -> r2 -> github
        var priority = new[] { "cnb", "r2", "github" };
        return pool.OrderBy(m =>
        {
            int idx = Array.FindIndex(priority, p => p.Equals(m.Id, StringComparison.OrdinalIgnoreCase));
            return idx >= 0 ? idx : 99;
        }).ToList();
    }

    private static string FormatNetworkError(Exception ex)
    {
        if (ex is OperationCanceledException)
            return HostStrings.Get("registry.timeout");
        if (ex is HttpRequestException httpEx)
        {
            if (httpEx.StatusCode is { } code)
                return $"HTTP {(int)code}";
            if (httpEx.InnerException is not null && !string.IsNullOrWhiteSpace(httpEx.InnerException.Message))
                return httpEx.InnerException.Message;
        }
        return ex.Message;
    }

    private static async Task<(JObject registry, MirrorEndpoint usedMirror)> FetchRawRegistryAsync(bool forceRefresh)
    {
        Task<(JObject registry, MirrorEndpoint usedMirror)> inFlight;
        bool isOwner = false;

        lock (CacheLock)
        {
            if (!forceRefresh && _cachedRawRegistry != null &&
                (DateTime.UtcNow - _cacheAtUtc) < TimeSpan.FromMinutes(3) &&
                _lastWorkingMirror != null)
            {
                return ((JObject)_cachedRawRegistry.DeepClone(), _lastWorkingMirror);
            }

            if (_inFlightRegistryFetch != null)
            {
                inFlight = _inFlightRegistryFetch;
            }
            else
            {
                inFlight = FetchRawRegistryCoreAsync();
                _inFlightRegistryFetch = inFlight;
                isOwner = true;
            }
        }

        try
        {
            var result = await inFlight;
            return ((JObject)result.registry.DeepClone(), result.usedMirror);
        }
        finally
        {
            if (isOwner)
            {
                lock (CacheLock)
                {
                    if (ReferenceEquals(_inFlightRegistryFetch, inFlight))
                        _inFlightRegistryFetch = null;
                }
            }
        }
    }

    private static async Task<(JObject registry, MirrorEndpoint usedMirror)> FetchRawRegistryCoreAsync()
    {
        var settings = LauncherSettings.Load();
        bool useBeta = await EnsureBetaAccessStillValidAsync(settings);
        string manifestRelPath = useBeta ? "beta/registry.json" : "registry.json";

        var mirrors = GetOrderedMirrors();
        var errors = new List<string>();

        foreach (var mirror in mirrors)
        {
            string url = $"{mirror.BaseUrl}/{manifestRelPath}";
            try
            {
                using var cts = new CancellationTokenSource(RegistryFetchTimeout);
                using var resp = await Http.GetAsync(url, cts.Token);
                resp.EnsureSuccessStatusCode();
                string json = await resp.Content.ReadAsStringAsync(cts.Token);
                var parsed = JObject.Parse(json);

                // Refresh dynamic mirrors from registry if provided
                if (parsed["mirrors"] is JArray { Count: > 0 } endpoints)
                    _dynamicMirrors = endpoints;

                lock (CacheLock)
                {
                    _cachedRawRegistry = (JObject)parsed.DeepClone();
                    _cacheAtUtc = DateTime.UtcNow;
                    _lastWorkingMirror = mirror;
                }
                return (parsed, mirror);
            }
            catch (Exception ex)
            {
                string readable = FormatNetworkError(ex);
                errors.Add($"{mirror.Name}: {readable}");
                PathsConfig.AppendLauncherLog($"Registry fetch failed on {mirror.Id} ({url}): {readable}");
            }
        }

        throw new IOException(HostStrings.Format("registry.unavailable", string.Join(HostStrings.Get("import.errorSeparator"), errors)));
    }

    internal static async Task<CoopRelay[]> FetchCoopRelaysAsync()
    {
        var (raw, _) = await FetchRawRegistryAsync(forceRefresh: false);
        return ParseCoopRelays(raw);
    }

    internal static CoopRelay[] ParseCoopRelays(JObject raw)
    {
        if (raw["coopRelays"] is not JArray rows) return [];
        var relays = new List<CoopRelay>();
        foreach (var row in rows.OfType<JObject>())
        {
            var uri = row["uri"]?.ToString().Trim();
            if (!CoopRelaySelector.Valid(uri) ||
                (row["enabled"] is { } enabled && !enabled.Equals(new JValue(true))) ||
                (row["relayCapable"] is { } capable && !capable.Equals(new JValue(true)))) continue;
            string id = row["id"]?.ToString() ?? uri!;
            relays.Add(new(id, LocalizedMetadata.Text(row, "name", id), uri!,
                row["region"]?.ToString() ?? "", int.TryParse(row["priority"]?.ToString(), out int p) ? p : 0));
        }
        return relays.OrderByDescending(x => x.Priority).DistinctBy(x => x.Uri).Take(32).ToArray();
    }

    public static async Task<object> FetchRegistryStatusAsync(bool forceRefresh = false)
    {
        var (raw, usedMirror) = await FetchRawRegistryAsync(forceRefresh);
        if (raw["compat"] is JObject compat &&
            compat["path"] is JValue { Value: string path } && path is ("compat/mod-compat.json" or "beta/compat/mod-compat.json") &&
            compat["sha256"] is JValue { Value: string { Length: 64 } hash } && hash.All(char.IsAsciiHexDigit))
        {
            if (forceRefresh)
            {
                try { await RefreshModCompatAsync(path, hash); } catch { }
            }
            else
            {
                _ = Task.Run(() => RefreshModCompatAsync(path, hash));
            }
        }

        return BuildRegistryStatus(raw, usedMirror);
    }

    internal static object BuildRegistryStatus(JObject raw, MirrorEndpoint usedMirror)
    {
        // Build SMAPI status
        bool smapiInstalled = SmapiCoreManager.IsInstalled;
        string installedSmapiVer = SmapiCoreManager.GetInstalledSmapiVersion();
        int installedBuildCode = SmapiCoreManager.GetInstalledSmapiBuildCode();
        string registryChannel = string.Equals(raw["channel"]?.ToString(), "beta", StringComparison.OrdinalIgnoreCase)
            ? "beta"
            : "stable";
        bool isBetaRegistry = registryChannel == "beta";
        object? smapiDto = null;
        if (raw["smapi"] is JObject sm)
        {
            string remoteVer = sm["version"]?.ToString() ?? "";
            int remoteBuildCode = sm["buildCode"]?.Value<int>() ?? 0;
            int coreCmp = SmapiCoreManager.CompareSemVer(remoteVer, installedSmapiVer);
            bool needsUpdate = smapiInstalled && !string.IsNullOrWhiteSpace(remoteVer) && (
                (remoteBuildCode > 0 && installedBuildCode > 0)
                    ? remoteBuildCode > installedBuildCode
                    : (coreCmp > 0 ||
                       (isBetaRegistry && coreCmp >= 0 && !string.Equals(remoteVer, installedSmapiVer, StringComparison.OrdinalIgnoreCase)) ||
                       (!isBetaRegistry && installedSmapiVer.Contains('-') && !remoteVer.Contains('-') && coreCmp >= 0))
            );
            string status = !smapiInstalled
                ? "not_installed"
                : (needsUpdate ? "update_available" : "up_to_date");

            smapiDto = new
            {
                version = remoteVer,
                minGameVersion = sm["minGameVersion"]?.ToString() ?? "",
                changelog = LocalizedMetadata.Text(sm, "changelog", defaultKey: $"smapi.changelog.{remoteVer}"),
                summary = LocalizedMetadata.Text(sm, "summary"),
                description = LocalizedMetadata.Text(sm, "description"),
                path = sm["path"]?.ToString() ?? "",
                sizeBytes = sm["sizeBytes"]?.Value<long>() ?? 0,
                sha256 = sm["sha256"]?.ToString() ?? "",
                installed = smapiInstalled,
                installedVersion = installedSmapiVer,
                status
            };
        }

        // Map currently installed plugins by id
        var installedMap = ModFixService.ListPlugins()
            .ToDictionary(p => p.Id, p => p, StringComparer.OrdinalIgnoreCase);

        var pluginsOut = new List<object>();
        if (raw["plugins"] is JArray pArr)
        {
            foreach (var p in pArr.OfType<JObject>())
            {
                string id = p["id"]?.ToString() ?? "";
                if (string.IsNullOrWhiteSpace(id)) continue;
                string remoteVer = p["version"]?.ToString() ?? "1.0.0";
                bool hasLocal = installedMap.TryGetValue(id, out var local);
                string localVer = local?.Version ?? "";
                string status = !hasLocal
                    ? "not_installed"
                    : (SmapiCoreManager.CompareSemVer(remoteVer, localVer) > 0 ? "update_available" : "up_to_date");

                pluginsOut.Add(new
                {
                    id,
                    name = LocalizedMetadata.PluginText(p, id, "name", ModCompatService.PluginName(id)),
                    version = remoteVer,
                    description = LocalizedMetadata.PluginText(p, id, "description"),
                    summary = LocalizedMetadata.PluginText(p, id, "summary"),
                    targetModId = p["targetModId"]?.ToString() ?? "",
                    configEditor = p["configEditor"]?.ToString() ?? "none",
                    hotReload = p["hotReload"]?.Value<bool>() ?? false,
                    path = p["path"]?.ToString() ?? "",
                    sizeBytes = p["sizeBytes"]?.Value<long>() ?? 0,
                    sha256 = p["sha256"]?.ToString() ?? "",
                    installed = hasLocal,
                    installedVersion = localVer,
                    enabled = local?.Enabled ?? false,
                    status
                });
            }
        }

        // Build Launcher self-update status
        string installedLauncherVer = StardewApkTool.GetLauncherVersionName();
        long installedLauncherCode = StardewApkTool.GetLauncherVersionCode();
        object? launcherDto = null;
        if (raw["launcher"] is JObject ln)
        {
            string remoteVer = ln["version"]?.ToString()?.Trim() ?? "";
            long remoteCode = ln["versionCode"]?.Value<long>() ?? 0;
            string relPath = ln["path"]?.ToString()?.Trim() ?? "";
            string directUrl = ln["downloadUrl"]?.ToString()?.Trim() ?? "";
            string resolvedDownloadUrl = !string.IsNullOrWhiteSpace(directUrl)
                ? directUrl
                : (!string.IsNullOrWhiteSpace(relPath)
                    ? $"{usedMirror.BaseUrl}/{relPath.TrimStart('/')}"
                    : "");

            bool hasUpdate = remoteCode > 0
                ? remoteCode > installedLauncherCode
                : (!string.IsNullOrWhiteSpace(remoteVer) &&
                   SmapiCoreManager.CompareSemVer(remoteVer, installedLauncherVer) > 0);

            launcherDto = new
            {
                version = remoteVer,
                versionCode = remoteCode,
                publishedAt = ln["publishedAt"]?.ToString() ?? "",
                changelog = LocalizedMetadata.Text(ln, "changelog", defaultKey: $"launcher.changelog.{remoteVer}"),
                summary = LocalizedMetadata.Text(ln, "summary"),
                description = LocalizedMetadata.Text(ln, "description"),
                path = relPath,
                downloadUrl = resolvedDownloadUrl,
                sizeBytes = ln["sizeBytes"]?.Value<long>() ?? 0,
                sha256 = ln["sha256"]?.ToString() ?? "",
                installedVersion = installedLauncherVer,
                installedVersionCode = installedLauncherCode,
                status = hasUpdate ? "update_available" : "up_to_date"
            };
        }

        var mirrors = GetOrderedMirrors();
        return new
        {
            channel = registryChannel,
            updatedAt = raw["updatedAt"]?.ToString() ?? "",
            activeMirrorId = usedMirror.Id,
            activeMirrorName = mirrors.FirstOrDefault(m => m.Id == usedMirror.Id)?.Name ?? usedMirror.Name,
            mirrors,
            launcher = launcherDto,
            smapi = smapiDto,
            plugins = pluginsOut
        };
    }

    public static async Task<string> InstallOnlineSmapiAsync(Action<string, int>? onProgress = null)
    {
        onProgress?.Invoke(HostStrings.Get("registry.checkSmapi"), 8);
        var (raw, _) = await FetchRawRegistryAsync(forceRefresh: true);
        var sm = raw["smapi"] as JObject
            ?? throw new InvalidOperationException(HostStrings.Get("registry.missingSmapi"));

        string relPath = sm["path"]?.ToString() ?? "";
        string expectedSha = sm["sha256"]?.ToString() ?? "";
        string targetVer = sm["version"]?.ToString() ?? "";
        if (string.IsNullOrWhiteSpace(relPath))
            throw new InvalidOperationException(HostStrings.Get("registry.smapiPath"));

        Directory.CreateDirectory(PathsConfig.StagingDir);
        string tempZip = Path.Combine(PathsConfig.StagingDir, $"smapi-{Guid.NewGuid():N}.zip");
        try
        {
            await DownloadVerifiedAsync(relPath, expectedSha, tempZip, pct =>
            {
                int mapped = 10 + (int)(pct * 0.72);
                onProgress?.Invoke(HostStrings.Format("registry.downloadSmapi", targetVer, pct), mapped);
            });

            onProgress?.Invoke(HostStrings.Get("registry.installSmapi"), 88);
            string installedVer = SmapiCoreManager.InstallSmapiCoreArchive(tempZip, msg => onProgress?.Invoke(msg, 94));
            onProgress?.Invoke(HostStrings.Format("registry.smapiDone", installedVer), 100);
            return installedVer;
        }
        finally
        {
            AtomicFile.TryDeleteFile(tempZip);
        }
    }

    public static async Task<string> InstallOnlinePluginAsync(string pluginId, Action<string, int>? onProgress = null)
    {
        if (string.IsNullOrWhiteSpace(pluginId))
            throw new ArgumentException(HostStrings.Get("registry.id"));

        onProgress?.Invoke(HostStrings.Get("registry.plugin"), 5);
        var (raw, _) = await FetchRawRegistryAsync(forceRefresh: false);

        // Ensure shared library (SDWModFixes.Shared.dll) is installed or upgraded when cloud version is newer
        string sharedDllPath = Path.Combine(PathsConfig.ModFixesDir, "SDWModFixes.Shared.dll");
        if (raw["sharedLib"] is JObject sharedObj)
        {
            string sharedPath = sharedObj["path"]?.ToString() ?? "";
            string sharedSha = (sharedObj["sha256"]?.ToString() ?? "").Trim().ToLowerInvariant();
            string remoteSharedVer = (sharedObj["version"]?.ToString() ?? "").Trim();
            bool needShared = !IsSharedLibUpToDate(sharedDllPath, remoteSharedVer);
            if (needShared && !string.IsNullOrEmpty(sharedPath))
            {
                onProgress?.Invoke(HostStrings.Get("registry.shared"), 15);
                Directory.CreateDirectory(PathsConfig.StagingDir);
                string sharedTmp = Path.Combine(PathsConfig.StagingDir, $"shared-{Guid.NewGuid():N}.zip");
                try
                {
                    await DownloadVerifiedAsync(sharedPath, sharedSha, sharedTmp, null);
                    ModFixService.InstallFixArchive(sharedTmp);
                }
                finally
                {
                    AtomicFile.TryDeleteFile(sharedTmp);
                }
            }
        }

        var plugins = raw["plugins"] as JArray;
        var target = plugins?.OfType<JObject>()
            .FirstOrDefault(p => string.Equals(p["id"]?.ToString(), pluginId, StringComparison.OrdinalIgnoreCase))
            ?? throw new FileNotFoundException(HostStrings.Format("registry.missingPatch", pluginId));

        string relPath = target["path"]?.ToString() ?? "";
        string expectedSha = target["sha256"]?.ToString() ?? "";
        string name = LocalizedMetadata.PluginText(target, pluginId, "name", ModCompatService.PluginName(pluginId));
        string ver = target["version"]?.ToString() ?? "";

        // Skip downloading if the same or newer version of this plugin is already installed locally
        var localPlugin = ModFixService.ListPlugins()
            .FirstOrDefault(p => string.Equals(p.Id, pluginId, StringComparison.OrdinalIgnoreCase));
        if (localPlugin != null && !string.IsNullOrWhiteSpace(ver) &&
            SmapiCoreManager.CompareSemVer(ver, localPlugin.Version) <= 0)
        {
            onProgress?.Invoke(HostStrings.Format("registry.latest", name, localPlugin.Version), 100);
            PathsConfig.AppendLauncherLog($"Skipped online plugin download (already up-to-date): {pluginId} v{localPlugin.Version}");
            return name;
        }

        Directory.CreateDirectory(PathsConfig.StagingDir);
        string tempZip = Path.Combine(PathsConfig.StagingDir, $"plugin-{Guid.NewGuid():N}.zip");
        try
        {
            await DownloadVerifiedAsync(relPath, expectedSha, tempZip, pct =>
            {
                int mapped = 20 + (int)(pct * 0.65);
                onProgress?.Invoke(HostStrings.Format("registry.downloading", name, pct), mapped);
            });

            onProgress?.Invoke(HostStrings.Format("registry.installing", name), 90);
            ModFixService.InstallFixArchive(tempZip);
            onProgress?.Invoke(HostStrings.Format("registry.installed", name, ver), 100);
            return name;
        }
        finally
        {
            AtomicFile.TryDeleteFile(tempZip);
        }
    }

    public static async Task<(string apkPath, string version, long versionCode, string fallbackUrl)> DownloadOnlineLauncherApkAsync(
        Action<string, int>? onProgress = null)
    {
        onProgress?.Invoke(HostStrings.Get("registry.latestInfo"), 4);
        var (raw, usedMirror) = await FetchRawRegistryAsync(forceRefresh: true);
        var ln = raw["launcher"] as JObject
            ?? throw new InvalidOperationException(HostStrings.Get("registry.noUpdate"));

        string targetVer = ln["version"]?.ToString()?.Trim() ?? "";
        long targetCode = ln["versionCode"]?.Value<long>() ?? 0;
        string relPath = ln["path"]?.ToString()?.Trim() ?? "";
        string directUrl = ln["downloadUrl"]?.ToString()?.Trim() ?? "";
        string expectedSha = ln["sha256"]?.ToString()?.Trim() ?? "";
        string fallbackUrl = !string.IsNullOrWhiteSpace(directUrl)
            ? directUrl
            : (!string.IsNullOrWhiteSpace(relPath)
                ? $"{usedMirror.BaseUrl}/{relPath.TrimStart('/')}"
                : "");

        if (string.IsNullOrWhiteSpace(relPath) && string.IsNullOrWhiteSpace(directUrl))
            throw new InvalidOperationException(HostStrings.Get("registry.noUrl"));

        string updateDir = Path.Combine(PathsConfig.CacheDir, "apk_updates");
        Directory.CreateDirectory(updateDir);

        string safeVer = string.IsNullOrWhiteSpace(targetVer)
            ? (targetCode > 0 ? $"v{targetCode}" : "latest")
            : new string(targetVer.Select(ch => char.IsLetterOrDigit(ch) || ch == '.' || ch == '-' ? ch : '_').ToArray());
        string apkPath = Path.Combine(updateDir, $"resdw-launcher-{safeVer}.apk");

        // Reuse already downloaded & SHA-256 verified APK when retrying after granting install permission
        if (File.Exists(apkPath) && !string.IsNullOrWhiteSpace(expectedSha))
        {
            string cachedSha = ComputeSha256Hex(apkPath);
            if (string.Equals(cachedSha, expectedSha, StringComparison.OrdinalIgnoreCase))
            {
                onProgress?.Invoke(HostStrings.Format("registry.ready", targetVer), 100);
                return (apkPath, targetVer, targetCode, fallbackUrl);
            }
        }

        // Remove stale APK files in update cache before downloading new package
        foreach (string stale in Directory.GetFiles(updateDir, "*.apk"))
        {
            if (!string.Equals(stale, apkPath, StringComparison.OrdinalIgnoreCase))
                AtomicFile.TryDeleteFile(stale);
        }

        string tempApk = apkPath + ".part";
        try
        {
            if (!string.IsNullOrWhiteSpace(relPath))
            {
                await DownloadVerifiedAsync(
                    relPath,
                    expectedSha,
                    tempApk,
                    pct =>
                    {
                        int mapped = 6 + (int)(pct * 0.90);
                        onProgress?.Invoke(HostStrings.Format("registry.launcher", targetVer, pct), mapped);
                    },
                    timeout: TimeSpan.FromMinutes(5),
                    extraFallbackUrl: directUrl);
            }
            else
            {
                await DownloadDirectVerifiedAsync(
                    directUrl,
                    expectedSha,
                    tempApk,
                    pct =>
                    {
                        int mapped = 6 + (int)(pct * 0.90);
                        onProgress?.Invoke(HostStrings.Format("registry.launcher", targetVer, pct), mapped);
                    },
                    timeout: TimeSpan.FromMinutes(5));
            }

            if (File.Exists(apkPath))
                File.Delete(apkPath);
            File.Move(tempApk, apkPath);
            onProgress?.Invoke(HostStrings.Get("registry.verified"), 100);
            return (apkPath, targetVer, targetCode, fallbackUrl);
        }
        finally
        {
            AtomicFile.TryDeleteFile(tempApk);
        }
    }

    public static async Task<List<object>> TestMirrorsAsync()
    {
        var mirrors = GetOrderedMirrors();
        var tasks = mirrors.Select(async m =>
        {
            var sw = Stopwatch.StartNew();
            try
            {
                using var cts = new CancellationTokenSource(RegistryFetchTimeout);
                using var req = new HttpRequestMessage(HttpMethod.Get, $"{m.BaseUrl}/registry.json");
                using var resp = await Http.SendAsync(req, HttpCompletionOption.ResponseHeadersRead, cts.Token);
                sw.Stop();
                bool ok = resp.IsSuccessStatusCode;
                return (object)new { id = m.Id, name = m.Name, baseUrl = m.BaseUrl, ok, latencyMs = (int)sw.ElapsedMilliseconds };
            }
            catch
            {
                sw.Stop();
                return (object)new { id = m.Id, name = m.Name, baseUrl = m.BaseUrl, ok = false, latencyMs = -1 };
            }
        });
        return (await Task.WhenAll(tasks)).ToList();
    }

    private static async Task RefreshModCompatAsync(string path, string expectedSha256)
    {
        lock (CacheLock)
        {
            _pendingCompatRefresh = (path, expectedSha256);
        }

        if (!await CompatUpdateGate.WaitAsync(0))
            return;

        try
        {
            while (true)
            {
                (string Path, string Sha256)? next;
                lock (CacheLock)
                {
                    next = _pendingCompatRefresh;
                    _pendingCompatRefresh = null;
                }
                if (next is null)
                    break;

                string? tempPath = null;
                try
                {
                    string cachePath = PathsConfig.ModCompatPath;
                    if (File.Exists(cachePath) && ComputeSha256Hex(cachePath).Equals(next.Value.Sha256, StringComparison.OrdinalIgnoreCase))
                        continue;

                    Directory.CreateDirectory(PathsConfig.StagingDir);
                    tempPath = Path.Combine(PathsConfig.StagingDir, $"mod-compat-{Guid.NewGuid():N}.json");
                    await DownloadVerifiedAsync(next.Value.Path, next.Value.Sha256, tempPath, onPercent: null);
                    byte[] bytes = await File.ReadAllBytesAsync(tempPath);
                    string json = new UTF8Encoding(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: true).GetString(bytes);
                    if (!ModCompatService.TryUpdateCacheFromRemote(json, next.Value.Sha256))
                        PathsConfig.AppendLauncherLog("Compatibility catalog update was rejected.");
                }
                catch (Exception ex)
                {
                    PathsConfig.AppendLauncherLog($"Compatibility catalog update failed: {ex.Message}");
                }
                finally
                {
                    if (tempPath is not null)
                        AtomicFile.TryDeleteFile(tempPath);
                }
            }
        }
        finally
        {
            CompatUpdateGate.Release();
        }
    }

    private static async Task DownloadVerifiedAsync(
        string relativePath,
        string expectedSha256,
        string destPath,
        Action<int>? onPercent,
        TimeSpan? timeout = null,
        string? extraFallbackUrl = null)
    {
        string cleanRel = relativePath.TrimStart('/');
        var mirrors = GetOrderedMirrors();
        var errors = new List<string>();
        var effectiveTimeout = timeout ?? TimeSpan.FromSeconds(45);

        foreach (var mirror in mirrors)
        {
            string url = $"{mirror.BaseUrl}/{cleanRel}";
            try
            {
                await DownloadSingleUrlVerifiedAsync(url, expectedSha256, destPath, onPercent, effectiveTimeout);
                lock (CacheLock) { _lastWorkingMirror = mirror; }
                PathsConfig.AppendLauncherLog($"Downloaded & verified {cleanRel} via {mirror.Id}");
                return;
            }
            catch (Exception ex)
            {
                AtomicFile.TryDeleteFile(destPath);
                string readable = FormatNetworkError(ex);
                errors.Add($"{mirror.Name}: {readable}");
                PathsConfig.AppendLauncherLog($"Download failed via {mirror.Id} ({url}): {readable}");
            }
        }

        if (!string.IsNullOrWhiteSpace(extraFallbackUrl))
        {
            try
            {
                await DownloadSingleUrlVerifiedAsync(extraFallbackUrl, expectedSha256, destPath, onPercent, effectiveTimeout);
                PathsConfig.AppendLauncherLog($"Downloaded & verified {cleanRel} via fallback URL");
                return;
            }
            catch (Exception ex)
            {
                AtomicFile.TryDeleteFile(destPath);
                string readable = FormatNetworkError(ex);
                errors.Add(HostStrings.Format("registry.direct", readable));
                PathsConfig.AppendLauncherLog($"Download failed via fallback URL ({extraFallbackUrl}): {readable}");
            }
        }

        throw new IOException(HostStrings.Format("registry.allFailed", string.Join(HostStrings.Get("import.errorSeparator"), errors)));
    }

    private static async Task DownloadDirectVerifiedAsync(
        string url,
        string expectedSha256,
        string destPath,
        Action<int>? onPercent,
        TimeSpan timeout)
    {
        try
        {
            await DownloadSingleUrlVerifiedAsync(url, expectedSha256, destPath, onPercent, timeout);
            PathsConfig.AppendLauncherLog($"Downloaded & verified direct URL ({url})");
        }
        catch (Exception ex)
        {
            AtomicFile.TryDeleteFile(destPath);
            throw new IOException(HostStrings.Format("registry.failed", FormatNetworkError(ex)), ex);
        }
    }

    private static async Task DownloadSingleUrlVerifiedAsync(
        string url,
        string expectedSha256,
        string destPath,
        Action<int>? onPercent,
        TimeSpan timeout)
    {
        AtomicFile.TryDeleteFile(destPath);
        using var cts = new CancellationTokenSource(timeout);
        using var resp = await Http.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, cts.Token);
        resp.EnsureSuccessStatusCode();

        long total = resp.Content.Headers.ContentLength ?? -1;
        long read = 0;
        int lastPct = -1;

        using (var input = await resp.Content.ReadAsStreamAsync(cts.Token))
        using (var output = new FileStream(destPath, FileMode.Create, FileAccess.Write, FileShare.None))
        {
            byte[] buffer = new byte[32768];
            int n;
            while ((n = await input.ReadAsync(buffer, cts.Token)) > 0)
            {
                await output.WriteAsync(buffer.AsMemory(0, n), cts.Token);
                read += n;
                if (total > 0 && onPercent != null)
                {
                    int pct = (int)Math.Clamp(read * 100 / total, 0, 100);
                    if (pct != lastPct)
                    {
                        lastPct = pct;
                        onPercent(pct);
                    }
                }
            }
        }

        if (!string.IsNullOrWhiteSpace(expectedSha256))
        {
            string actualSha = ComputeSha256Hex(destPath);
            if (!string.Equals(actualSha, expectedSha256.Trim(), StringComparison.OrdinalIgnoreCase))
            {
                AtomicFile.TryDeleteFile(destPath);
                throw new InvalidDataException(HostStrings.Get("registry.checksum"));
            }
        }

        onPercent?.Invoke(100);
    }

    private static bool IsSharedLibUpToDate(string sharedDllPath, string remoteVer)
    {
        if (!File.Exists(sharedDllPath))
            return false;
        if (string.IsNullOrWhiteSpace(remoteVer))
            return true;

        string localVer = ReadAssemblyFileVersion(sharedDllPath);
        return !string.IsNullOrWhiteSpace(localVer) &&
               SmapiCoreManager.CompareSemVer(remoteVer, localVer) <= 0;
    }

    private static string ReadAssemblyFileVersion(string dllPath)
    {
        try
        {
            string fv = FileVersionInfo.GetVersionInfo(dllPath).FileVersion ?? "";
            if (!string.IsNullOrWhiteSpace(fv))
                return fv;
        }
        catch { }

        try
        {
            using var asm = AssemblyDefinition.ReadAssembly(dllPath);
            var fileVerAttr = asm.CustomAttributes.FirstOrDefault(a =>
                a.AttributeType.FullName == "System.Reflection.AssemblyFileVersionAttribute");
            if (fileVerAttr?.ConstructorArguments.FirstOrDefault().Value is string afv && !string.IsNullOrWhiteSpace(afv))
                return afv;

            var infoVerAttr = asm.CustomAttributes.FirstOrDefault(a =>
                a.AttributeType.FullName == "System.Reflection.AssemblyInformationalVersionAttribute");
            if (infoVerAttr?.ConstructorArguments.FirstOrDefault().Value is string aiv && !string.IsNullOrWhiteSpace(aiv))
                return aiv;

            return asm.Name.Version?.ToString() ?? "";
        }
        catch
        {
            return "";
        }
    }

    private static string ComputeSha256Hex(string filePath)
    {
        using var sha = SHA256.Create();
        using var fs = File.OpenRead(filePath);
        byte[] hash = sha.ComputeHash(fs);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }
}
