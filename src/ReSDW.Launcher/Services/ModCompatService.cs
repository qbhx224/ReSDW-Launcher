using System.Security.Cryptography;
using System.Text;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class ModCompatPluginActionDto
{
    [JsonProperty("pluginId")] public string PluginId { get; init; } = "";
    [JsonProperty("pluginName")] public string PluginName { get; init; } = "";
    [JsonProperty("installed")] public bool Installed { get; init; }
    [JsonProperty("enabled")] public bool Enabled { get; init; }
}

public sealed class ModCompatEvaluationDto
{
    [JsonProperty("status")] public string Status { get; init; } = "";
    [JsonProperty("severity")] public string Severity { get; init; } = "info";
    [JsonProperty("hasIssue")] public bool HasIssue { get; init; }
    [JsonProperty("title")] public string Title { get; init; } = "";
    [JsonProperty("reason")] public string Reason { get; init; } = "";
    [JsonProperty("suggestion")] public string Suggestion { get; init; } = "";
    [JsonProperty("minSmapiVersion")] public string? MinSmapiVersion { get; init; }
    [JsonProperty("smapiTooOld")] public bool SmapiTooOld { get; init; }
    [JsonProperty("testedMaxVersion")] public string? TestedMaxVersion { get; init; }
    [JsonProperty("untestedVersion")] public bool UntestedVersion { get; init; }
    [JsonProperty("plugins")] public List<ModCompatPluginActionDto> Plugins { get; init; } = [];
}

public sealed class LaunchCompatModDto
{
    [JsonProperty("uniqueId")] public string UniqueId { get; init; } = "";
    [JsonProperty("name")] public string Name { get; init; } = "";
    [JsonProperty("folderPath")] public string FolderPath { get; init; } = "";
    [JsonProperty("title")] public string Title { get; init; } = "";
    [JsonProperty("reason")] public string Reason { get; init; } = "";
    [JsonProperty("suggestion")] public string Suggestion { get; init; } = "";
}

public sealed class LaunchCompatCheckResultDto
{
    [JsonProperty("hasCritical")] public bool HasCritical => Mods.Count > 0;
    [JsonProperty("mods")] public List<LaunchCompatModDto> Mods { get; init; } = [];
}

public static class ModCompatService
{
    private const string BaselineResource = "ReSDW.Launcher.mod-compat-baseline.json";
    private static readonly Dictionary<string, string> KnownPluginKeys = new(StringComparer.OrdinalIgnoreCase)
    {
        ["SpaceCoreFix"] = "plugin.SpaceCoreFix",
        ["SveFix"] = "plugin.SveFix",
        ["FarmTypeManagerFix"] = "plugin.FarmTypeManagerFix",
        ["HarvestWithScytheFix"] = "plugin.HarvestWithScytheFix",
        ["GenericConfigMenuModFix"] = "plugin.GenericConfigMenuModFix",
        ["FashionSenseModFix"] = "plugin.FashionSenseModFix",
        ["UnlockableBundlesModFix"] = "plugin.UnlockableBundlesModFix",
        ["CjbItemSpawnerFix"] = "plugin.CjbItemSpawnerFix",
        ["LookupAnythingFix"] = "plugin.LookupAnythingFix",
        ["MobileModUiFix"] = "plugin.MobileModUiFix",
        ["MenuAutoFit"] = "plugin.MenuAutoFit",
        ["ScreenKeyOverlay"] = "plugin.ScreenKeyOverlay",
        ["HeavyModPerfFix"] = "plugin.HeavyModPerfFix",
        ["MobileCoopEnhancer"] = "plugin.MobileCoopEnhancer",
        ["SmartSaveBackup"] = "plugin.SmartSaveBackup",
        ["TitleExitButton"] = "plugin.TitleExitButton",
        ["MobilePhoneFix"] = "plugin.MobilePhoneFix",
        ["SelphModsFix"] = "plugin.SelphModsFix",
        ["SunberryVillageFix"] = "plugin.SunberryVillageFix",
        ["CustomMuseumFrameworkFix"] = "plugin.CustomMuseumFrameworkFix",
        ["WearMoreRingsFix"] = "plugin.WearMoreRingsFix",
        ["CustomBackpackFix"] = "plugin.CustomBackpackFix",
        ["VirtualJoypadEnhancer"] = "plugin.VirtualJoypadEnhancer",
        ["SdvRadianceFix"] = "plugin.SdvRadianceFix"
    };
    internal static string PluginName(string id) =>
        KnownPluginKeys.TryGetValue(id, out string? key) ? HostStrings.Get(key) : id;

    private static readonly object CatalogLock = new();
    private static readonly System.Text.RegularExpressions.Regex CalendarVersionPattern =
        new(@"^\d{4}\.\d{1,2}\.\d{1,2}(?:\.\d+)?$", System.Text.RegularExpressions.RegexOptions.CultureInvariant);
    private static Catalog? _catalog;

    public static void ResetCache()
    {
        lock (CatalogLock)
        {
            _catalog = null;
            AtomicFile.TryDeleteFile(PathsConfig.ModCompatPath);
        }
    }

    public static bool TryUpdateCacheFromRemote(string rawJson, string expectedSha256)
    {
        if (string.IsNullOrWhiteSpace(rawJson) || string.IsNullOrWhiteSpace(expectedSha256))
            return false;
        string actualSha256 = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(rawJson)));
        if (!actualSha256.Equals(expectedSha256.Trim(), StringComparison.OrdinalIgnoreCase)
            || ParseCatalog(rawJson) is not { } catalog)
            return false;

        lock (CatalogLock)
        {
            Catalog baseline = LoadBaselineCatalog();
            if (IsOlderCalendarVersion(catalog.Version, baseline.Version))
                return true;

            try
            {
                AtomicFile.WriteAllText(PathsConfig.ModCompatPath, rawJson);
                _catalog = catalog;
                return true;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                PathsConfig.AppendLauncherLog($"Compatibility cache update failed: {ex.Message}");
                return false;
            }
        }
    }

    internal static ModScanResponseDto EvaluateScan(ModScanResponseDto scan, Lazy<List<ModFixPluginDto>>? installedPlugins)
    {
        Catalog catalog = GetCatalog();
        scan.CompatVersion = catalog.Version;
        var plugins = new Lazy<Dictionary<string, ModFixPluginDto>>(() => ReadPluginIndex(installedPlugins));
        var smapiVersion = new Lazy<string>(SmapiCoreManager.GetInstalledSmapiVersion);
        var enabledModIds = new HashSet<string>(
            scan.Mods
                .Where(m => m.Enabled && !m.Broken && !string.IsNullOrWhiteSpace(m.UniqueId))
                .Select(m => m.UniqueId.Trim()),
            StringComparer.OrdinalIgnoreCase);

        foreach (var mod in scan.Mods)
        {
            if (FindRule(catalog, mod) is not { } rule)
                continue;

            var evaluation = Evaluate(mod, rule, plugins, smapiVersion, enabledModIds);
            if (evaluation is null)
                continue;
            mod.Compat = evaluation;
            if (!evaluation.HasIssue)
                continue;

            if (evaluation.Status == "incompatible")
                scan.CompatIncompatibleCount++;
            scan.CompatNeedsAttentionCount++;
        }

        return scan;
    }

    private static Dictionary<string, ModFixPluginDto> ReadPluginIndex(Lazy<List<ModFixPluginDto>>? installedPlugins)
    {
        try
        {
            return (installedPlugins?.Value ?? ModFixService.ListPlugins(ensureDirectories: false))
                .ToDictionary(plugin => plugin.Id, StringComparer.OrdinalIgnoreCase);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            PathsConfig.AppendLauncherLog($"Compatibility plugin state unavailable: {ex.Message}");
            return new(StringComparer.OrdinalIgnoreCase);
        }
    }

    public static LaunchCompatCheckResultDto CheckCriticalModsForLaunch(string? profileId, string? saveFolderName)
    {
        var targets = ModProfileService.GetModsEnabledForLaunch(profileId, saveFolderName);
        var matches = GetCriticalMatches(targets);
        return new LaunchCompatCheckResultDto
        {
            Mods = matches.OrderBy(match => match.Mod.Name, StringComparer.OrdinalIgnoreCase)
                .Select(match => new LaunchCompatModDto
                {
                    UniqueId = match.Mod.UniqueId,
                    Name = match.Mod.Name,
                    FolderPath = match.Mod.FolderPath,
                    Title = match.Rule.Title,
                    Reason = match.Rule.Reason,
                    Suggestion = match.Rule.Suggestion
                })
                .ToList()
        };
    }

    internal static HashSet<string> GetCriticalModPaths(IEnumerable<ModItemDto> mods) =>
        GetCriticalMatches(mods).Select(match => match.Mod.FolderPath).ToHashSet(StringComparer.Ordinal);

    private static List<(ModItemDto Mod, Rule Rule)> GetCriticalMatches(IEnumerable<ModItemDto> mods)
    {
        Catalog catalog = GetCatalog();
        var matches = new List<(ModItemDto, Rule)>();
        foreach (ModItemDto mod in mods)
        {
            if (FindRule(catalog, mod) is { Status: "incompatible", Severity: "critical" } rule)
                matches.Add((mod, rule));
        }
        return matches;
    }

    public static string BuildCompatSummaryReport(ModScanResponseDto? scan = null)
    {
        scan ??= ModService.ScanMods();
        var report = new StringBuilder();
        report.AppendLine(HostStrings.Format("compat.version", scan.CompatVersion));
        report.AppendLine();

        WriteGroup(HostStrings.Get("compat.incompatible"), mod => mod.Compat?.Status == "incompatible", mod => mod.Compat!.Reason);
        WriteGroup(HostStrings.Get("compat.patches"),
            mod => mod.Compat?.Status == "needs_patch",
            mod => string.Join(HostStrings.Get("import.separator"), mod.Compat!.Plugins.Where(plugin => !plugin.Enabled).Select(plugin =>
                $"{plugin.PluginId} ({HostStrings.Get(plugin.Installed ? "compat.inactive" : "compat.missing")})")));
        WriteGroup(HostStrings.Get("compat.upgrade"), mod => mod.Compat?.SmapiTooOld == true,
            mod => HostStrings.Format("compat.minimum", mod.Compat!.MinSmapiVersion));
        return report.ToString();

        void WriteGroup(string title, Func<ModItemDto, bool> matches, Func<ModItemDto, string> details)
        {
            report.AppendLine(title);
            var mods = scan.Mods.Where(matches).ToList();
            if (mods.Count == 0)
                report.AppendLine(HostStrings.Get("compat.none"));
            foreach (var mod in mods)
                report.AppendLine($"- {mod.Name} ({mod.UniqueId}) v{mod.Version} · {HostStrings.Get(mod.Enabled ? "compat.enabled" : "compat.disabled")} · {details(mod)}");
            report.AppendLine();
        }
    }

    private static ModCompatEvaluationDto? Evaluate(ModItemDto mod, Rule rule,
        Lazy<Dictionary<string, ModFixPluginDto>> installedPlugins, Lazy<string> installedSmapi,
        HashSet<string> enabledModIds)
    {
        string status = rule.Status;
        string severity = rule.Severity;
        string title = rule.Title;
        string? minSmapi = string.IsNullOrWhiteSpace(rule.MinSmapiVersion) ? null : rule.MinSmapiVersion.Trim();
        bool smapiTooOld = false;
        bool needsAction = status != "verified";
        var plugins = new List<ModCompatPluginActionDto>();

        if (status == "caution")
        {
            string[] conflictPluginIds = CleanIds(rule.ConflictsWithPlugins).ToArray();
            string[] conflictModIds = CleanIds(rule.ConflictsWithMods).ToArray();
            bool hasPluginGate = conflictPluginIds.Length > 0;
            bool hasModGate = conflictModIds.Length > 0;
            if ((hasPluginGate || hasModGate)
                && !(hasPluginGate && conflictPluginIds.Any(id => IsConflictPluginActive(id, installedPlugins.Value)))
                && !(hasModGate && conflictModIds.Any(enabledModIds.Contains)))
            {
                return null;
            }
        }

        if (status != "incompatible" && (status == "needs_patch" || minSmapi is not null))
        {
            smapiTooOld = minSmapi is not null && !string.IsNullOrWhiteSpace(installedSmapi.Value)
                && CompareSmapiMinimum(installedSmapi.Value, minSmapi) < 0;
            foreach (string id in CleanIds(rule.RecommendedPlugins))
            {
                bool installed = installedPlugins.Value.TryGetValue(id, out var plugin);
                string displayName = !string.IsNullOrWhiteSpace(plugin?.Name)
                    ? plugin.Name
                    : PluginName(id);
                plugins.Add(new ModCompatPluginActionDto
                {
                    PluginId = id,
                    PluginName = displayName,
                    Installed = installed,
                    Enabled = plugin?.Enabled == true
                });
            }

            if (plugins.Any(plugin => !plugin.Enabled))
            {
                status = "needs_patch";
                needsAction = true;
            }
            else if (smapiTooOld)
            {
                status = "needs_smapi";
                title = HostStrings.Get("compat.update");
                needsAction = true;
            }
            else
            {
                status = "ready";
                title = HostStrings.Get("compat.ready");
                needsAction = false;
            }
        }
        else if (status == "caution")
            severity = "warn";

        bool hasIssue = mod.Enabled && needsAction;
        string reason = rule.Reason;
        string suggestion = status == "ready" ? "" : rule.Suggestion;
        string? testedMaxVersion = GetTestedMaxVersion(rule);
        bool untestedVersion = testedMaxVersion is not null && CompareVersions(mod.Version, testedMaxVersion) > 0;

        if (untestedVersion && status is ("ready" or "verified"))
        {
            status = "untested_version";
            hasIssue = false;
            title = HostStrings.Get("compat.untested");
            reason = HostStrings.Format("compat.versions", testedMaxVersion, mod.Version);
            if (plugins.Count > 0)
                reason += HostStrings.Format("compat.pending", string.Join(HostStrings.Get("import.separator"), plugins.Select(p => p.PluginName)));
            suggestion = HostStrings.Get("compat.rollback");
        }
        else if (status == "ready")
        {
            if (plugins.Count > 0)
                reason = HostStrings.Format("compat.active", string.Join(HostStrings.Get("import.separator"), plugins.Select(p => p.PluginName)));
            else if (minSmapi is not null)
                reason = HostStrings.Format("compat.satisfied", minSmapi);
        }
        return new ModCompatEvaluationDto
        {
            Status = status,
            Severity = hasIssue ? severity : "info",
            HasIssue = hasIssue,
            Title = title,
            Reason = reason,
            Suggestion = suggestion,
            MinSmapiVersion = minSmapi,
            SmapiTooOld = smapiTooOld,
            TestedMaxVersion = testedMaxVersion,
            UntestedVersion = untestedVersion,
            Plugins = plugins
        };
    }

    private static bool IsConflictPluginActive(string pluginId, Dictionary<string, ModFixPluginDto> installedPlugins)
    {
        if (!installedPlugins.TryGetValue(pluginId, out var plugin) || !plugin.Enabled)
            return false;

        if (pluginId.Equals("HeavyModPerfFix", StringComparison.OrdinalIgnoreCase))
        {
            string? pluginDir = ModFixService.FindPluginDirectory(pluginId);
            if (!string.IsNullOrEmpty(pluginDir))
            {
                string configPath = Path.Combine(pluginDir, "config.json");
                if (File.Exists(configPath))
                {
                    try
                    {
                        var cfg = JObject.Parse(File.ReadAllText(configPath));
                        bool enabled = cfg["Enabled"]?.Value<bool>() ?? true;
                        bool sleepCleanup = cfg["EnableSleepMemoryCleanup"]?.Value<bool>() ?? true;
                        if (!enabled || !sleepCleanup)
                            return false;
                    }
                    catch { }
                }
            }
        }

        return true;
    }

    internal static string? GetTestedMaxVersion(string uniqueId, string installedVersion) =>
        GetTestedMaxVersion(FindRule(GetCatalog(), uniqueId, installedVersion));

    private static string? GetTestedMaxVersion(Rule? rule) =>
        rule is { Status: not "incompatible", TestedMaxVersion: { } version } && !string.IsNullOrWhiteSpace(version)
            ? version.Trim()
            : null;

    private static Rule? FindRule(Catalog catalog, ModItemDto mod) =>
        mod.Broken ? null : FindRule(catalog, mod.UniqueId, mod.Version);

    private static Rule? FindRule(Catalog catalog, string uniqueId, string installedVersion)
    {
        if (string.IsNullOrWhiteSpace(uniqueId) || !catalog.Rules.TryGetValue(uniqueId.Trim(), out var rules))
            return null;

        return rules.FirstOrDefault(rule =>
            (string.IsNullOrWhiteSpace(rule.MinModVersion) || CompareVersions(installedVersion, rule.MinModVersion) >= 0) &&
            (string.IsNullOrWhiteSpace(rule.MaxModVersion) || CompareVersions(installedVersion, rule.MaxModVersion) <= 0));
    }

    /// <summary>
    /// Compare installed SMAPI version against a rule's minimum SMAPI requirement.
    /// In ReSDW's versioning scheme, a beta suffix on the same 4-part core (e.g. 4.5.2.5-beta1)
    /// builds on top of 4.5.2.5 rather than predating it, so a plain numeric minimum (4.5.2.5)
    /// is satisfied by 4.5.2.5-beta1 while an explicit prerelease minimum (4.5.2.5-beta1) still
    /// compares prerelease identifiers.
    /// </summary>
    internal static int CompareSmapiMinimum(string? installedVersion, string? minVersion)
    {
        string min = minVersion?.Trim() ?? "";
        if (!min.Contains('-'))
            return SmapiCoreManager.CompareSemVer(installedVersion ?? "", min);
        return CompareVersions(installedVersion, min);
    }

    internal static int CompareVersions(string? leftVersion, string? rightVersion)
    {
        leftVersion = leftVersion?.Trim() ?? "";
        rightVersion = rightVersion?.Trim() ?? "";
        // Keep the launcher's four-component SMAPI version comparison and order prereleases at equal cores.
        int core = SmapiCoreManager.CompareSemVer(leftVersion, rightVersion);
        if (core != 0)
            return core;

        string[] left = leftVersion.Split('+', 2)[0].Split('-', 2);
        string[] right = rightVersion.Split('+', 2)[0].Split('-', 2);
        if (left.Length == 1 || right.Length == 1)
            return right.Length.CompareTo(left.Length);

        string[] leftIds = left[1].Split('.');
        string[] rightIds = right[1].Split('.');
        for (int i = 0; i < Math.Min(leftIds.Length, rightIds.Length); i++)
        {
            string leftId = leftIds[i];
            string rightId = rightIds[i];
            bool leftNumeric = leftId.All(char.IsAsciiDigit);
            bool rightNumeric = rightId.All(char.IsAsciiDigit);
            int order;
            if (leftNumeric && rightNumeric)
            {
                leftId = leftId.TrimStart('0');
                rightId = rightId.TrimStart('0');
                order = leftId.Length.CompareTo(rightId.Length);
            }
            else
                order = rightNumeric.CompareTo(leftNumeric);

            if (order == 0)
                order = string.CompareOrdinal(leftId, rightId);
            if (order != 0)
                return order;
        }
        return leftIds.Length.CompareTo(rightIds.Length);
    }

    private static Catalog GetCatalog()
    {
        lock (CatalogLock)
        {
            if (_catalog is not null)
                return _catalog;

            Catalog baseline = LoadBaselineCatalog();
            try
            {
                if (File.Exists(PathsConfig.ModCompatPath)
                    && ParseCatalog(File.ReadAllText(PathsConfig.ModCompatPath)) is { } cached
                    && !IsOlderCalendarVersion(cached.Version, baseline.Version))
                    return _catalog = cached;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                PathsConfig.AppendLauncherLog($"Compatibility cache unavailable: {ex.Message}");
            }

            return _catalog = baseline;
        }
    }

    private static Catalog LoadBaselineCatalog()
    {
        using Stream? resource = typeof(ModCompatService).Assembly.GetManifestResourceStream(BaselineResource);
        using StreamReader? reader = resource is null ? null : new StreamReader(resource);
        return (reader is null ? null : ParseCatalog(reader.ReadToEnd()))
            ?? new Catalog("", new Dictionary<string, List<Rule>>(StringComparer.OrdinalIgnoreCase));
    }

    private static bool IsOlderCalendarVersion(string candidate, string baseline) =>
        CalendarVersionPattern.IsMatch(candidate)
        && CalendarVersionPattern.IsMatch(baseline)
        && CompareVersions(candidate, baseline) < 0;

    private static Catalog? ParseCatalog(string rawJson)
    {
        try
        {
            var root = JObject.Parse(rawJson.TrimStart('\uFEFF'));
            if (root["schemaVersion"] is not { Type: JTokenType.Integer } schema || schema.Value<int>() != 1
                || root["version"] is not { Type: JTokenType.String } version || string.IsNullOrWhiteSpace(version.ToString())
                || root["rules"] is not JArray entries)
                return null;

            var rules = new List<Rule>();
            foreach (var entry in entries)
            {
                if (entry is not JObject obj || obj["modId"]?.Type != JTokenType.String
                    || obj.ToObject<Rule>() is not { } rule || string.IsNullOrWhiteSpace(rule.ModId)
                    || rule.Status is not ("incompatible" or "needs_patch" or "caution" or "verified")
                    || rule.Severity is not ("critical" or "warn" or "info"))
                    return null;
                rule.Metadata = obj;
                rules.Add(rule);
            }

            var index = new Dictionary<string, List<Rule>>(StringComparer.OrdinalIgnoreCase);
            foreach (var rule in rules)
                Add(rule.ModId.Trim(), rule);
            foreach (var rule in rules)
            {
                foreach (string alias in CleanIds(rule.Aliases))
                    Add(alias, rule);
            }
            return new Catalog(version.ToString().Trim(), index);

            void Add(string id, Rule rule)
            {
                if (!index.TryGetValue(id, out var list))
                    index[id] = list = [];
                if (!list.Contains(rule))
                    list.Add(rule);
            }
        }
        catch (Exception ex) when (ex is JsonException or FormatException or OverflowException)
        {
            return null;
        }
    }

    private static IEnumerable<string> CleanIds(string[]? ids) =>
        (ids ?? []).Where(id => !string.IsNullOrWhiteSpace(id)).Select(id => id.Trim()).Distinct(StringComparer.OrdinalIgnoreCase);

    private sealed record Catalog(string Version, Dictionary<string, List<Rule>> Rules);

    private sealed class Rule
    {
        public string ModId { get; set; } = "";
        public string[]? Aliases { get; set; }
        public string Status { get; set; } = "";
        public string Severity { get; set; } = "";
        public string? MinSmapiVersion { get; set; }
        public string? MinModVersion { get; set; }
        public string? MaxModVersion { get; set; }
        public string? TestedMaxVersion { get; set; }
        public string[]? RecommendedPlugins { get; set; }
        public string[]? ConflictsWithPlugins { get; set; }
        public string[]? ConflictsWithMods { get; set; }
        [JsonIgnore] public JObject Metadata { get; set; } = new();
        [JsonIgnore] public string Title => Text("title");
        [JsonIgnore] public string Reason => Text("reason");
        [JsonIgnore] public string Suggestion => Text("suggestion");

        private string Text(string field)
        {
            // Supply translations only for the two known baseline warnings. New remote
            // rules and explicit translations must retain their own descriptions.
            string? key = null;
            if (Status == "caution" && ConflictsWithPlugins is ["HeavyModPerfFix"]
                && ModId is "ZeroXPatch.TextureCachePurge" or "ZeroXPatch.StardewStabilizer"
                && Metadata["title"]?.ToString() == HostStrings.Get(HostLanguage.ZhHans, "compat.conflict"))
            {
                key = field switch
                {
                    "title" => "compat.conflict",
                    "reason" => ModId == "ZeroXPatch.TextureCachePurge" ? "compat.textures" : "compat.memory",
                    _ => "compat.disableConflict"
                };
            }
            key ??= HostStrings.RuleKey(field, Metadata[field]?.ToString() ?? "");
            return LocalizedMetadata.Text(Metadata, field, defaultKey: key);
        }
    }
}
