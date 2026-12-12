using System.Security.Cryptography;
using System.Text;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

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
    private static readonly Dictionary<string, string> KnownPluginNames = new(StringComparer.OrdinalIgnoreCase)
    {
        ["SpaceCoreFix"] = "太空核心修复（SpaceCore）",
        ["SveFix"] = "星露谷扩展修复（SVE）",
        ["FarmTypeManagerFix"] = "刷怪与采集修复（FTM）",
        ["HarvestWithScytheFix"] = "镰刀收割修复（Harvest With Scythe）",
        ["GenericConfigMenuModFix"] = "模组设置菜单修复（GMCM）",
        ["FashionSenseModFix"] = "时尚装扮界面修复（Fashion Sense）",
        ["UnlockableBundlesModFix"] = "自定义献祭包修复（Unlockable Bundles）",
        ["CjbItemSpawnerFix"] = "CJB 物品生成手机适配",
        ["LookupAnythingFix"] = "LookupAnything 手机适配",
        ["MobileModUiFix"] = "Mod 界面触控与键盘适配",
        ["MenuAutoFit"] = "模组界面自动缩放",
        ["ScreenKeyOverlay"] = "屏幕快捷键",
        ["HeavyModPerfFix"] = "重型模组优化",
        ["MobileCoopEnhancer"] = "多人联机增强",
        ["SmartSaveBackup"] = "智能存档",
        ["TitleExitButton"] = "主界面退出按钮",
        ["MobilePhoneFix"] = "手机模组适配",
        ["SelphModsFix"] = "额外机器与动物配置修复",
        ["SunberryVillageFix"] = "Sunberry Village 修复"
    };
    private static readonly object CatalogLock = new();
    private static readonly System.Text.RegularExpressions.Regex CalendarVersionPattern =
        new(@"^\d{4}\.\d{1,2}\.\d{1,2}(?:\.\d+)?$", System.Text.RegularExpressions.RegexOptions.CultureInvariant);
    private static Catalog? _catalog;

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

        foreach (var mod in scan.Mods)
        {
            if (FindRule(catalog, mod) is not { } rule)
                continue;

            var evaluation = Evaluate(mod, rule, plugins, smapiVersion);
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
                    Title = match.Rule.Title ?? "",
                    Reason = match.Rule.Reason ?? "",
                    Suggestion = match.Rule.Suggestion ?? ""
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
        report.AppendLine($"兼容性清单版本 {scan.CompatVersion}");
        report.AppendLine();

        WriteGroup("不兼容模组", mod => mod.Compat?.Status == "incompatible", mod => mod.Compat!.Reason);
        WriteGroup("缺少或未启用兼容性补丁",
            mod => mod.Compat?.Status == "needs_patch",
            mod => string.Join("、", mod.Compat!.Plugins.Where(plugin => !plugin.Enabled).Select(plugin =>
                $"{plugin.PluginId}（{(plugin.Installed ? "未启用" : "未安装")}）")));
        WriteGroup("需要升级 SMAPI", mod => mod.Compat?.SmapiTooOld == true,
            mod => $"至少需要 {mod.Compat!.MinSmapiVersion}");
        return report.ToString();

        void WriteGroup(string title, Func<ModItemDto, bool> matches, Func<ModItemDto, string> details)
        {
            report.AppendLine(title);
            var mods = scan.Mods.Where(matches).ToList();
            if (mods.Count == 0)
                report.AppendLine("  无");
            foreach (var mod in mods)
                report.AppendLine($"- {mod.Name} ({mod.UniqueId}) v{mod.Version} · {(mod.Enabled ? "已启用" : "已禁用")} · {details(mod)}");
            report.AppendLine();
        }
    }

    private static ModCompatEvaluationDto? Evaluate(ModItemDto mod, Rule rule,
        Lazy<Dictionary<string, ModFixPluginDto>> installedPlugins, Lazy<string> installedSmapi)
    {
        string status = rule.Status;
        string severity = rule.Severity;
        string title = rule.Title ?? "";
        string? minSmapi = string.IsNullOrWhiteSpace(rule.MinSmapiVersion) ? null : rule.MinSmapiVersion.Trim();
        bool smapiTooOld = false;
        bool needsAction = status != "verified";
        var plugins = new List<ModCompatPluginActionDto>();

        if (status == "caution")
        {
            string[] conflictIds = CleanIds(rule.ConflictsWithPlugins).ToArray();
            if (conflictIds.Length > 0
                && !conflictIds.Any(id => IsConflictPluginActive(id, installedPlugins.Value)))
            {
                return null;
            }
        }

        if (status != "incompatible" && (status == "needs_patch" || minSmapi is not null))
        {
            smapiTooOld = minSmapi is not null && !string.IsNullOrWhiteSpace(installedSmapi.Value)
                && CompareVersions(installedSmapi.Value, minSmapi) < 0;
            foreach (string id in CleanIds(rule.RecommendedPlugins))
            {
                bool installed = installedPlugins.Value.TryGetValue(id, out var plugin);
                string displayName = !string.IsNullOrWhiteSpace(plugin?.Name)
                    ? plugin.Name
                    : (KnownPluginNames.TryGetValue(id, out string? knownName) ? knownName : id);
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
                title = "需升级 SMAPI";
                needsAction = true;
            }
            else
            {
                status = "ready";
                title = "已满足手机端兼容要求";
                needsAction = false;
            }
        }
        else if (status == "caution")
            severity = "warn";

        bool hasIssue = mod.Enabled && needsAction;
        string reason = rule.Reason ?? "";
        string suggestion = status == "ready" ? "" : rule.Suggestion ?? "";
        string? testedMaxVersion = GetTestedMaxVersion(rule);
        bool untestedVersion = testedMaxVersion is not null && CompareVersions(mod.Version, testedMaxVersion) > 0;

        if (untestedVersion && status is ("ready" or "verified"))
        {
            status = "untested_version";
            hasIssue = false;
            title = "新版本尚未实测适配";
            reason = $"已实测版本上限为 v{testedMaxVersion}，当前安装的是 v{mod.Version}。";
            if (plugins.Count > 0)
                reason += $"配套兼容性补丁（{string.Join("、", plugins.Select(p => p.PluginName))}）已开启，但新版尚未完成手机端验证。";
            suggestion = "如遇界面异常或闪退，建议先回退至已验证版本，或等待兼容性补丁更新。";
        }
        else if (status == "ready")
        {
            if (plugins.Count > 0)
                reason = $"已开启配套兼容性补丁（{string.Join("、", plugins.Select(p => p.PluginName))}），可放心使用。";
            else if (minSmapi is not null)
                reason = $"当前 SMAPI 核心已满足版本要求（≥ {minSmapi}），可放心使用。";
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
        public string? Title { get; set; }
        public string? Reason { get; set; }
        public string? Suggestion { get; set; }
    }
}
