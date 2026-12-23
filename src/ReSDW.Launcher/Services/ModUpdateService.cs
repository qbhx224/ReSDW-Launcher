using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class ModUpdateItemDto
{
    [JsonProperty("uniqueId")] public string UniqueId { get; init; } = "";
    [JsonProperty("installedVersion")] public string InstalledVersion { get; init; } = "";
    [JsonProperty("latestVersion")] public string LatestVersion { get; init; } = "";
    [JsonProperty("url")] public string Url { get; init; } = "";
    [JsonProperty("source")] public string Source { get; init; } = "web";
    [JsonProperty("testedMaxVersion")] public string? TestedMaxVersion { get; init; }
    [JsonProperty("untestedUpdate")] public bool UntestedUpdate { get; init; }
}

public sealed class ModUpdateCheckResultDto
{
    [JsonProperty("ok")] public bool Ok { get; init; } = true;
    [JsonProperty("checkedAtMs")] public long CheckedAtMs { get; init; }
    [JsonProperty("checkedCount")] public int CheckedCount { get; init; }
    [JsonProperty("updateCount")] public int UpdateCount => Updates.Count;
    [JsonProperty("updates")] public Dictionary<string, ModUpdateItemDto> Updates { get; init; } = new(StringComparer.OrdinalIgnoreCase);
    [JsonProperty("errors")] public List<string> Errors { get; init; } = [];
    [JsonProperty("ignored")] public Dictionary<string, ModUpdateIgnoreRuleDto> Ignored { get; init; } = new(StringComparer.OrdinalIgnoreCase);
}

public sealed class ModUpdateIgnoreRuleDto
{
    [JsonProperty("mode")] public string Mode { get; init; } = "";
    [JsonProperty("version")] public string Version { get; init; } = "";
}

public static class ModUpdateService
{
    private const string Endpoint = "https://smapi.io/api/v4.0/mods";
    private const int BatchSize = 200;
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(15) };
    private static readonly SemaphoreSlim CheckGate = new(1, 1);
    private static readonly object CacheLock = new();
    private static ModUpdateCheckResultDto? _cached;
    private static string CachePath => Path.Combine(PathsConfig.CacheDir, "mod-updates-cache.json");
    private static string IgnorePath => Path.Combine(PathsConfig.InternalConfigDir, "mod-updates-ignored.json");

    private static readonly Regex NexusPath = new(@"^/stardewvalley/mods/([0-9]+)(?:/|$)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
    private static readonly Regex NexusKey = new(@"^nexus\s*:\s*([0-9]+)\s*(?:@.*)?$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
    private static readonly Regex UpdateKeyPattern = new(
        @"^(?:(?:Nexus|ModDrop|CurseForge|Chucklefish):0*[1-9][0-9]*|GitHub:[^\s/@]+/[^\s/@]+)(?:@[^\s@]+)?$",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
    private static readonly Regex VersionPattern = new(@"^(?<core>[0-9]+(?:\.[0-9]+){0,3})(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$", RegexOptions.CultureInvariant);

    internal static (string Url, string Source) NormalizeDownloadPageUrl(string? suggestedUrl, IReadOnlyList<string>? updateKeys)
    {
        string url = suggestedUrl?.Trim() ?? "";
        if (!Uri.TryCreate(url, UriKind.Absolute, out Uri? uri) || uri.Scheme is not ("http" or "https") || uri.Host.Length == 0)
        {
            if (url.Length != 0 || updateKeys is null)
                return ("", "web");

            foreach (string key in updateKeys)
            {
                Match match = NexusKey.Match(key.Trim());
                if (match.Success)
                    return NexusFiles(match.Groups[1].Value);
            }
            return NormalizeDownloadPageUrl(ModService.ResolveModUrl(updateKeys), null);
        }

        if (MatchesDomain(uri.Host, "nexusmods.com"))
        {
            Match match = NexusPath.Match(uri.AbsolutePath);
            if (match.Success)
                return NexusFiles(match.Groups[1].Value);
        }

        string source = MatchesDomain(uri.Host, "github.com") ? "github"
            : MatchesDomain(uri.Host, "moddrop.com") ? "moddrop"
            : MatchesDomain(uri.Host, "curseforge.com") ? "curseforge"
            : "web";
        return (url, source);

        static (string, string) NexusFiles(string id) => ($"https://www.nexusmods.com/stardewvalley/mods/{id}?tab=files", "nexus");
        static bool MatchesDomain(string host, string domain) =>
            host.Equals(domain, StringComparison.OrdinalIgnoreCase) || host.EndsWith("." + domain, StringComparison.OrdinalIgnoreCase);
    }

    internal static string[] GetValidUpdateKeys(IReadOnlyList<string>? keys)
    {
        return keys?.Select(key => key?.Trim())
            .OfType<string>()
            .Where(key => UpdateKeyPattern.IsMatch(key))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray() ?? [];
    }

    public static ModUpdateCheckResultDto GetCachedUpdates()
    {
        lock (CacheLock)
            return WithIgnoreRules(ReadCache(), ReadIgnoreRules());
    }

    public static ModUpdateCheckResultDto IgnoreModUpdate(string uniqueId, string mode, string? version)
    {
        uniqueId = NormalizeUniqueId(uniqueId);
        if (mode is not ("version" or "all") || (mode == "version" && string.IsNullOrWhiteSpace(version)))
            throw new ArgumentException(HostStrings.Get("update.invalidIgnore"));

        lock (CacheLock)
        {
            var cached = ReadCache();
            var rules = ReadIgnoreRules();
            rules[uniqueId] = new ModUpdateIgnoreRuleDto { Mode = mode, Version = mode == "version" ? version!.Trim() : "" };
            AtomicFile.WriteAllText(IgnorePath, JsonConvert.SerializeObject(rules));
            return WithIgnoreRules(cached, rules);
        }
    }

    public static ModUpdateCheckResultDto UnignoreModUpdate(string uniqueId)
    {
        uniqueId = NormalizeUniqueId(uniqueId);
        lock (CacheLock)
        {
            var cached = ReadCache();
            var rules = ReadIgnoreRules();
            if (rules.Remove(uniqueId))
                AtomicFile.WriteAllText(IgnorePath, JsonConvert.SerializeObject(rules));
            return WithIgnoreRules(cached, rules);
        }
    }

    public static ModUpdateCheckResultDto IgnoreModUpdatesBatch(
        IEnumerable<(string UniqueId, string? Version)> items,
        string mode)
    {
        if (mode is not ("version" or "all"))
            throw new ArgumentException(HostStrings.Get("update.invalidIgnore"));

        var entries = items
            .Where(item => !string.IsNullOrWhiteSpace(item.UniqueId))
            .Select(item => (UniqueId: NormalizeUniqueId(item.UniqueId), Version: item.Version?.Trim() ?? ""))
            .ToList();

        lock (CacheLock)
        {
            var cached = ReadCache();
            var rules = ReadIgnoreRules();
            bool changed = false;
            foreach (var (uniqueId, version) in entries)
            {
                if (mode == "version" && string.IsNullOrWhiteSpace(version))
                    continue;
                rules[uniqueId] = new ModUpdateIgnoreRuleDto
                {
                    Mode = mode,
                    Version = mode == "version" ? version : ""
                };
                changed = true;
            }
            if (changed)
                AtomicFile.WriteAllText(IgnorePath, JsonConvert.SerializeObject(rules));
            return WithIgnoreRules(cached, rules);
        }
    }

    public static void ClearIgnoreRulesForMods(IEnumerable<string> uniqueIds)
    {
        var ids = uniqueIds
            .Where(id => !string.IsNullOrWhiteSpace(id))
            .Select(id => id.Trim().ToLowerInvariant())
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();
        if (ids.Count == 0)
            return;

        lock (CacheLock)
        {
            var rules = ReadIgnoreRules();
            bool changed = false;
            foreach (string id in ids)
            {
                if (rules.Remove(id))
                    changed = true;
            }
            if (changed)
                AtomicFile.WriteAllText(IgnorePath, JsonConvert.SerializeObject(rules));
        }
    }

    private static string NormalizeUniqueId(string uniqueId)
    {
        if (string.IsNullOrWhiteSpace(uniqueId))
            throw new ArgumentException(HostStrings.Get("update.missingId"));
        return uniqueId.Trim().ToLowerInvariant();
    }

    private static Dictionary<string, ModUpdateIgnoreRuleDto> ReadIgnoreRules()
    {
        var rules = new Dictionary<string, ModUpdateIgnoreRuleDto>(StringComparer.OrdinalIgnoreCase);
        try
        {
            if (File.Exists(IgnorePath) &&
                JsonConvert.DeserializeObject<Dictionary<string, ModUpdateIgnoreRuleDto>>(File.ReadAllText(IgnorePath)) is { } saved)
            {
                foreach (var (id, rule) in saved)
                {
                    if (!string.IsNullOrWhiteSpace(id) && (rule?.Mode == "all" ||
                        (rule?.Mode == "version" && !string.IsNullOrWhiteSpace(rule.Version))))
                        rules[NormalizeUniqueId(id)] = rule;
                }
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException)
        {
            PathsConfig.AppendLauncherLog($"Mod update ignore rules could not be read: {ex.Message}");
        }
        return rules;
    }

    internal static ModUpdateCheckResultDto WithIgnoreRules(
        ModUpdateCheckResultDto cached, Dictionary<string, ModUpdateIgnoreRuleDto> rules)
    {
        var result = new ModUpdateCheckResultDto
        {
            CheckedAtMs = cached.CheckedAtMs, CheckedCount = cached.CheckedCount, Ignored = rules
        };
        foreach (var (id, update) in cached.Updates)
        {
            if (rules.TryGetValue(id, out var rule) && (rule.Mode != "version" || !IsNewer(update.LatestVersion, rule.Version)))
                continue;

            string? testedMaxVersion = ModCompatService.GetTestedMaxVersion(update.UniqueId, update.InstalledVersion);
            result.Updates[id] = new ModUpdateItemDto
            {
                UniqueId = update.UniqueId,
                InstalledVersion = update.InstalledVersion,
                LatestVersion = update.LatestVersion,
                Url = update.Url,
                Source = update.Source,
                TestedMaxVersion = testedMaxVersion,
                UntestedUpdate = testedMaxVersion is not null && ModCompatService.CompareVersions(update.LatestVersion, testedMaxVersion) > 0
            };
        }
        return result;
    }

    private static ModUpdateCheckResultDto ReadCache()
    {
        try
        {
            if (_cached is null && File.Exists(CachePath))
            {
                var saved = JsonConvert.DeserializeObject<ModUpdateCheckResultDto>(File.ReadAllText(CachePath));
                if (saved is { Ok: true, Updates: not null })
                    _cached = saved;
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException)
        {
            PathsConfig.AppendLauncherLog($"Mod update cache could not be read: {ex.Message}");
        }

        if (_cached is not { UpdateCount: > 0 } cached)
            return _cached ?? new ModUpdateCheckResultDto();

        var installed = GetInstalledMods();
        var updates = new Dictionary<string, ModUpdateItemDto>(StringComparer.OrdinalIgnoreCase);
        bool changed = false;
        foreach (var (key, update) in cached.Updates)
        {
            if (update is null || !installed.TryGetValue(key, out var entry) || !IsNewer(update.LatestVersion, entry.Mod.Version))
            {
                changed = true;
                continue;
            }
            var mod = entry.Mod;
            changed |= update.InstalledVersion != mod.Version || key != mod.UniqueId.ToLowerInvariant();
            updates[mod.UniqueId.ToLowerInvariant()] = new ModUpdateItemDto
            {
                UniqueId = mod.UniqueId, InstalledVersion = mod.Version, LatestVersion = update.LatestVersion,
                Url = update.Url, Source = update.Source
            };
        }
        if (!changed)
            return cached;

        var filtered = new ModUpdateCheckResultDto
        {
            CheckedAtMs = cached.CheckedAtMs, CheckedCount = cached.CheckedCount, Updates = updates
        };
        try { WriteCache(filtered); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            PathsConfig.AppendLauncherLog($"Filtered mod update cache could not be saved: {ex.Message}");
            _cached = filtered;
        }
        return filtered;
    }

    public static async Task<ModUpdateCheckResultDto> CheckUpdatesAsync()
    {
        await CheckGate.WaitAsync();
        try
        {
            var installed = GetInstalledMods();
            var result = new ModUpdateCheckResultDto
            {
                CheckedAtMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(), CheckedCount = installed.Count
            };
            string apiVersion = SmapiCoreManager.GetInstalledSmapiVersion();
            if (string.IsNullOrWhiteSpace(apiVersion)) apiVersion = "4.5.2";
            string launcherVersion = StardewApkTool.GetLauncherVersionName();

            foreach (var batch in installed.Values.Chunk(BatchSize))
            {
                var query = new
                {
                    apiVersion, gameVersion = "1.6.15", platform = "Android",
                    mods = batch.Select(entry => new { id = entry.Mod.UniqueId, installedVersion = entry.Mod.Version, updateKeys = entry.Keys })
                };
                using var request = new HttpRequestMessage(HttpMethod.Post, Endpoint);
                request.Headers.TryAddWithoutValidation("User-Agent", $"ReSDW-Launcher/{launcherVersion}");
                request.Content = new StringContent(JsonConvert.SerializeObject(query), Encoding.UTF8, "application/json");
                using var response = await Http.SendAsync(request);
                response.EnsureSuccessStatusCode();
                AddBatchResults(batch, JArray.Parse(await response.Content.ReadAsStringAsync()), result);
            }

            lock (CacheLock)
            {
                WriteCache(result);
                return WithIgnoreRules(result, ReadIgnoreRules());
            }
        }
        catch (OperationCanceledException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("update.timeout"), ex);
        }
        catch (HttpRequestException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("update.connection"), ex);
        }
        catch (JsonException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("update.invalid"), ex);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            throw new InvalidOperationException(HostStrings.Get("update.read"), ex);
        }
        finally { CheckGate.Release(); }
    }

    private static void AddBatchResults((ModItemDto Mod, string[] Keys)[] batch, JArray response, ModUpdateCheckResultDto result)
    {
        var remaining = batch.ToDictionary(entry => entry.Mod.UniqueId, StringComparer.OrdinalIgnoreCase);
        foreach (var entry in response.OfType<JObject>())
        {
            if (entry["id"]?.Type != JTokenType.String || !remaining.Remove(entry["id"]!.ToString(), out var installed))
                continue;
            var mod = installed.Mod;

            if (entry["errors"] is JArray errors)
            {
                foreach (var error in errors.Where(error => error.Type == JTokenType.String))
                    PathsConfig.AppendLauncherLog($"Mod update check for {mod.UniqueId}: {error}");
            }

            if (entry["suggestedUpdate"] is not JObject suggestion || suggestion["version"]?.Type != JTokenType.String)
                continue;
            string latestVersion = suggestion["version"]!.ToString().Trim();
            if (!IsNewer(latestVersion, mod.Version))
                continue;

            var (url, source) = NormalizeDownloadPageUrl(suggestion["url"] is JValue { Type: JTokenType.String } link ? link.ToString() : null, installed.Keys);
            if (url.Length == 0)
            {
                PathsConfig.AppendLauncherLog($"Mod update check for {mod.UniqueId}: no download page returned.");
                continue;
            }

            result.Updates[mod.UniqueId.ToLowerInvariant()] = new ModUpdateItemDto
            {
                UniqueId = mod.UniqueId, InstalledVersion = mod.Version, LatestVersion = latestVersion, Url = url, Source = source
            };
        }
        foreach (var entry in remaining.Values)
            PathsConfig.AppendLauncherLog($"Mod update check for {entry.Mod.UniqueId}: no result returned.");
    }

    private static Dictionary<string, (ModItemDto Mod, string[] Keys)> GetInstalledMods()
    {
        var scan = ModService.ScanMods();
        if (!scan.Ok) throw new InvalidOperationException(HostStrings.Get("update.installed"));
        var mods = new Dictionary<string, ModItemDto>(StringComparer.OrdinalIgnoreCase);
        foreach (var mod in scan.Mods)
        {
            if (!mod.Broken && !string.IsNullOrWhiteSpace(mod.UniqueId) &&
                (!mods.TryGetValue(mod.UniqueId, out var current) || (mod.Enabled && !current.Enabled)))
                mods[mod.UniqueId] = mod;
        }
        return mods.Values
            .Select(mod => (Mod: mod, Keys: GetValidUpdateKeys(mod.UpdateKeys)))
            .Where(entry => entry.Keys.Length > 0)
            .ToDictionary(entry => entry.Mod.UniqueId, StringComparer.OrdinalIgnoreCase);
    }

    private static bool IsNewer(string? latest, string? installed)
    {
        if (string.IsNullOrWhiteSpace(latest)) return false;
        string left = latest.Trim();
        string right = installed?.Trim() ?? "";
        string a = left.StartsWith('v') || left.StartsWith('V') ? left[1..] : left;
        string b = right.StartsWith('v') || right.StartsWith('V') ? right[1..] : right;
        return CanCompare(a) && CanCompare(b)
            ? ModCompatService.CompareVersions(a, b) > 0
            : !left.Equals(right, StringComparison.OrdinalIgnoreCase);

        static bool CanCompare(string value)
        {
            Match match = VersionPattern.Match(value);
            return match.Success && match.Groups["core"].Value.Split('.').All(segment => int.TryParse(segment, out _));
        }
    }

    private static void WriteCache(ModUpdateCheckResultDto result)
    {
        AtomicFile.WriteAllText(CachePath, JsonConvert.SerializeObject(result));
        _cached = result;
    }

    private static readonly Regex GitHubRepoPath = new(@"^/([^/\s]+)/([^/\s]+)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    public sealed class DirectModUpdateResultDto
    {
        [JsonProperty("ok")] public bool Ok { get; init; } = true;
        [JsonProperty("installed")] public bool Installed { get; init; }
        [JsonProperty("fallbackToBrowser")] public bool FallbackToBrowser { get; init; }
        [JsonProperty("url")] public string Url { get; init; } = "";
        [JsonProperty("fileName")] public string FileName { get; init; } = "";
        [JsonProperty("itemCount")] public int ItemCount { get; init; }
        [JsonProperty("message")] public string Message { get; init; } = "";
    }

    public static async Task<DirectModUpdateResultDto> DownloadAndInstallGitHubUpdateAsync(
        string uniqueId,
        string releaseUrl,
        Action<string, int>? onProgress = null)
    {
        string url = releaseUrl?.Trim() ?? "";
        if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) ||
            !(uri.Host.Equals("github.com", StringComparison.OrdinalIgnoreCase) || uri.Host.EndsWith(".github.com", StringComparison.OrdinalIgnoreCase)))
        {
            return new DirectModUpdateResultDto { FallbackToBrowser = true, Url = url };
        }

        var match = GitHubRepoPath.Match(uri.AbsolutePath);
        if (!match.Success)
            return new DirectModUpdateResultDto { FallbackToBrowser = true, Url = url };

        string owner = match.Groups[1].Value;
        string repo = match.Groups[2].Value;
        if (repo.EndsWith(".git", StringComparison.OrdinalIgnoreCase))
            repo = repo[..^4];

        try
        {
            onProgress?.Invoke(HostStrings.Format("browser.githubChecking", repo), 8);
            string apiUrl = $"https://api.github.com/repos/{owner}/{repo}/releases/latest";
            using var req = new HttpRequestMessage(HttpMethod.Get, apiUrl);
            req.Headers.TryAddWithoutValidation("User-Agent", "ReSDW-Launcher");
            req.Headers.TryAddWithoutValidation("Accept", "application/vnd.github+json");

            using var resp = await Http.SendAsync(req);
            if (!resp.IsSuccessStatusCode)
                return new DirectModUpdateResultDto { FallbackToBrowser = true, Url = url };

            string json = await resp.Content.ReadAsStringAsync();
            var root = JObject.Parse(json);
            var assets = (root["assets"] as JArray ?? [])
                .OfType<JObject>()
                .Select(a => (
                    Name: a["name"]?.ToString() ?? "",
                    DownloadUrl: a["browser_download_url"]?.ToString() ?? "",
                    Size: a["size"]?.Value<long>() ?? 0L))
                .Where(a => !string.IsNullOrWhiteSpace(a.DownloadUrl) &&
                            a.Name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                .ToList();

            if (assets.Count > 1)
            {
                var filtered = assets
                    .Where(a => !a.Name.Contains("source", StringComparison.OrdinalIgnoreCase)
                             && !a.Name.Contains("debug", StringComparison.OrdinalIgnoreCase)
                             && !a.Name.Contains("symbol", StringComparison.OrdinalIgnoreCase))
                    .ToList();
                if (filtered.Count > 0) assets = filtered;
            }

            // Only auto-install when there is an unambiguous single release zip.
            if (assets.Count != 1)
                return new DirectModUpdateResultDto { FallbackToBrowser = true, Url = url };

            var asset = assets[0];
            Directory.CreateDirectory(PathsConfig.StagingDir);
            string tempZip = Path.Combine(PathsConfig.StagingDir, $"gh-mod-{Guid.NewGuid():N}.zip");
            try
            {
                onProgress?.Invoke(HostStrings.Format("browser.downloading", asset.Name), 18);
                using var dlClient = new HttpClient { Timeout = TimeSpan.FromMinutes(5) };
                using var dlReq = new HttpRequestMessage(HttpMethod.Get, asset.DownloadUrl);
                dlReq.Headers.TryAddWithoutValidation("User-Agent", "ReSDW-Launcher");
                using var dlResp = await dlClient.SendAsync(dlReq, HttpCompletionOption.ResponseHeadersRead);
                dlResp.EnsureSuccessStatusCode();

                long total = dlResp.Content.Headers.ContentLength ?? asset.Size;
                await using (var net = await dlResp.Content.ReadAsStreamAsync())
                await using (var fs = new FileStream(tempZip, FileMode.Create, FileAccess.Write, FileShare.None, 81920, true))
                {
                    byte[] buf = new byte[81920];
                    long done = 0;
                    int read;
                    while ((read = await net.ReadAsync(buf)) > 0)
                    {
                        await fs.WriteAsync(buf.AsMemory(0, read));
                        done += read;
                        if (total > 0)
                        {
                            int pct = 18 + (int)Math.Clamp(done * 64 / total, 0, 64);
                            onProgress?.Invoke(HostStrings.Format("browser.downloading", asset.Name), pct);
                        }
                    }
                }

                onProgress?.Invoke(HostStrings.Format("browser.installingDetail", asset.Name), 88);
                var importRes = ArchiveImportService.ImportSmart(tempZip, "mod", null, asset.Name);
                RemoveCachedUpdate(uniqueId);
                onProgress?.Invoke(HostStrings.Format("browser.installSuccess", asset.Name, importRes.ItemCount), 100);

                return new DirectModUpdateResultDto
                {
                    Ok = true,
                    Installed = true,
                    FileName = asset.Name,
                    ItemCount = importRes.ItemCount,
                    Message = HostStrings.Format("browser.installSuccess", asset.Name, importRes.ItemCount)
                };
            }
            finally
            {
                AtomicFile.TryDeleteFile(tempZip);
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"GitHub direct mod update fallback ({uniqueId}): {ex.Message}");
            return new DirectModUpdateResultDto { FallbackToBrowser = true, Url = url };
        }
    }

    private static void RemoveCachedUpdate(string uniqueId)
    {
        if (string.IsNullOrWhiteSpace(uniqueId)) return;
        lock (CacheLock)
        {
            var cur = GetCachedUpdates();
            if (cur != null && cur.Updates.Remove(uniqueId.Trim()))
                WriteCache(cur);
        }
    }
}
