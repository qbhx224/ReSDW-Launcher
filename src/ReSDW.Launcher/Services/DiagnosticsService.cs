using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using Android.App;
using Android.Content;
using Android.OS;
using Android.Runtime;
using Newtonsoft.Json;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class DiagnosticsSnapshotDto
{
    [JsonProperty("latestLog")] public string LatestLog { get; set; } = string.Empty;
    [JsonProperty("crashSummary")] public string CrashSummary { get; set; } = string.Empty;
    [JsonProperty("exitReasons")] public string ExitReasons { get; set; } = string.Empty;
    [JsonProperty("redactedReport")] public string RedactedReport { get; set; } = string.Empty;
    [JsonProperty("errorCount")] public int ErrorCount { get; set; }
    [JsonProperty("warnCount")] public int WarnCount { get; set; }
}

public sealed class LogLineDto
{
    [JsonProperty("text")] public string Text { get; set; } = string.Empty;
    [JsonProperty("level")] public string Level { get; set; } = "info"; // error | warn | trace | info
}

public sealed class TranslatedIssueDto
{
    [JsonProperty("severity")] public string Severity { get; set; } = "error"; // error | warn
    [JsonProperty("title")] public string Title { get; set; } = string.Empty;
    [JsonProperty("explanation")] public string Explanation { get; set; } = string.Empty;
    [JsonProperty("suggestion")] public string Suggestion { get; set; } = string.Empty;
    [JsonProperty("modName")] public string ModName { get; set; } = string.Empty;
    [JsonProperty("folderPath")] public string FolderPath { get; set; } = string.Empty;
    [JsonProperty("canDisableMod")] public bool CanDisableMod { get; set; }
}

public sealed class LogAnalysisDto
{
    [JsonProperty("ok")] public bool Ok { get; set; } = true;
    [JsonProperty("errorCount")] public int ErrorCount { get; set; }
    [JsonProperty("warnCount")] public int WarnCount { get; set; }
    [JsonProperty("totalLines")] public int TotalLines { get; set; }
    [JsonProperty("matchedLines")] public int MatchedLines { get; set; }
    [JsonProperty("filteredText")] public string FilteredText { get; set; } = string.Empty;
    [JsonProperty("lines")] public List<LogLineDto> Lines { get; set; } = new();
    [JsonProperty("issues")] public List<TranslatedIssueDto> Issues { get; set; } = new();
}

public static class DiagnosticsService
{
    private const int MaxLogReadBytes = 120 * 1024;
    private static int _installed;
    private static readonly Regex RedactSecretRegex = new(
        @"(?i)(authorization|api[_-]?key|access[_-]?token|refresh[_-]?token|password|secret|cookie)\s*[:=]\s*[^\s,;""']+",
        RegexOptions.Compiled);
    private static readonly Regex RedactUserPathRegex = new(
        @"(?i)([A-Z]:\\Users\\|/Users/|/home/)[^\\/\s]+",
        RegexOptions.Compiled);

    public static string CrashManagedPath => Path.Combine(PathsConfig.DiagnosticsDir, "crash-managed.txt");

    public static void InstallCrashHandlers(string processTag)
    {
        if (Interlocked.Exchange(ref _installed, 1) != 0) return;

        AppDomain.CurrentDomain.UnhandledException += (_, e) =>
            RecordCrash(processTag, "AppDomain.UnhandledException", e.ExceptionObject as Exception);

        AndroidEnvironment.UnhandledExceptionRaiser += (_, e) =>
            RecordCrash(processTag, "AndroidEnvironment.UnhandledException", e.Exception);
    }

    private static void RecordCrash(string processTag, string source, Exception? ex)
    {
        try
        {
            Directory.CreateDirectory(PathsConfig.DiagnosticsDir);
            if (File.Exists(CrashManagedPath) && new FileInfo(CrashManagedPath).Length > 1024 * 1024)
            {
                File.Move(CrashManagedPath, CrashManagedPath + ".previous", overwrite: true);
            }
            string entry = $"=== [{DateTime.UtcNow:O}] [{processTag}] {source} ===\n{ex}\n\n";
            File.AppendAllText(CrashManagedPath, entry);
        }
        catch { }
    }

    public static DiagnosticsSnapshotDto CaptureSnapshot()
    {
        string latestLog = ReadTail(PathsConfig.LatestSmapiLogPath, MaxLogReadBytes);
        string crash = ReadTail(CrashManagedPath, 32 * 1024);
        string exits = ReadSystemExitReasons();

        var (errorCount, warnCount) = CountLogProblems(latestLog);
        string report = BuildRedactedReport(latestLog, crash, exits);

        return new DiagnosticsSnapshotDto
        {
            LatestLog = string.IsNullOrEmpty(latestLog) ? HostStrings.Get("diagnostics.noLog") : latestLog,
            CrashSummary = string.IsNullOrEmpty(crash) ? HostStrings.Get("diagnostics.noCrash") : crash,
            ExitReasons = exits,
            RedactedReport = report,
            ErrorCount = errorCount,
            WarnCount = warnCount
        };
    }

    public static LogAnalysisDto AnalyzeSmapiLog(string? keyword, string? levelFilter)
    {
        string latestLog = ReadTail(PathsConfig.LatestSmapiLogPath, MaxLogReadBytes);
        if (string.IsNullOrEmpty(latestLog))
        {
            string emptyMsg = HostStrings.Get("diagnostics.noLog");
            return new LogAnalysisDto
            {
                Ok = true,
                FilteredText = emptyMsg,
                Lines = new List<LogLineDto> { new() { Text = emptyMsg, Level = "info" } }
            };
        }

        string[] lines = latestLog.Split('\n');
        int errorCount = 0;
        int warnCount = 0;
        string kw = (keyword ?? string.Empty).Trim();
        string filter = (levelFilter ?? "all").Trim().ToLowerInvariant();
        var matched = new List<LogLineDto>();

        foreach (string rawLine in lines)
        {
            string line = rawLine.TrimEnd('\r');
            string level = ClassifyLineLevel(line);
            bool isErr = level == "error";
            bool isWarn = level == "warn";
            if (isErr) errorCount++;
            else if (isWarn) warnCount++;

            bool levelPass = filter switch
            {
                "error" => isErr,
                "warn" => isWarn,
                "problems" => isErr || isWarn,
                _ => true
            };
            if (!levelPass) continue;

            if (!string.IsNullOrEmpty(kw) && !line.Contains(kw, StringComparison.OrdinalIgnoreCase))
                continue;

            matched.Add(new LogLineDto { Text = line, Level = level });
        }

        if (matched.Count == 0)
            matched.Add(new LogLineDto { Text = HostStrings.Get("diagnostics.noMatches"), Level = "info" });

        return new LogAnalysisDto
        {
            Ok = true,
            ErrorCount = errorCount,
            WarnCount = warnCount,
            TotalLines = lines.Length,
            MatchedLines = matched.Count == 1 && matched[0].Text == HostStrings.Get("diagnostics.noMatches") ? 0 : matched.Count,
            FilteredText = string.Join("\n", matched.Select(l => l.Text)),
            Lines = matched,
            Issues = TranslateLogIssues(latestLog)
        };
    }

    private static readonly Regex SmapiPrefixRegex = new(
        @"^\[[^\]]+\s+(?:ERROR|WARN|ALERT|CRITICAL)\s+([^\]]+)\]\s*(.+)$",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex MissingDepRegex = new(
        @"-\s+(.+?)\s+because it requires mods which aren't installed\s*\(([^)]+)\)",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex FailedDepRegex = new(
        @"-\s+(.+?)\s+because it needs the '([^']+)' mod",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex IncompatibleModRegex = new(
        @"-\s+(.+?)\s+because it's no longer compatible",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex DuplicateModRegex = new(
        @"-\s+(.+?)\s+because you have multiple copies",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex RequiresNewerSmapiRegex = new(
        @"-\s+(.+?)\s+because it requires SMAPI\s+([^\s]+)",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    public static List<TranslatedIssueDto> TranslateLogIssues(string smapiLog)
    {
        var results = new List<TranslatedIssueDto>();
        if (string.IsNullOrWhiteSpace(smapiLog)) return results;

        var seenKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        List<ModItemDto> enabledMods;
        try
        {
            enabledMods = ModService.ScanMods().Mods.Where(m => m.Enabled && !m.Broken).ToList();
        }
        catch
        {
            enabledMods = new List<ModItemDto>();
        }

        ModItemDto? MatchLocalMod(string rawName)
        {
            if (string.IsNullOrWhiteSpace(rawName)) return null;
            string clean = rawName.Trim();
            // Strip version suffix like "SomeMod 1.2.3"
            int verIdx = clean.LastIndexOf(' ');
            string stripped = verIdx > 0 && char.IsDigit(clean[verIdx + 1]) ? clean[..verIdx].Trim() : clean;
            return enabledMods.FirstOrDefault(m =>
                m.Name.Equals(clean, StringComparison.OrdinalIgnoreCase) ||
                m.Name.Equals(stripped, StringComparison.OrdinalIgnoreCase) ||
                m.UniqueId.Equals(clean, StringComparison.OrdinalIgnoreCase) ||
                (!string.IsNullOrEmpty(m.Name) && stripped.Contains(m.Name, StringComparison.OrdinalIgnoreCase)));
        }

        void AddIssue(string key, string severity, string title, string explanation, string suggestion, string modName = "")
        {
            if (results.Count >= 12 || !seenKeys.Add(key)) return;
            var local = MatchLocalMod(modName);
            results.Add(new TranslatedIssueDto
            {
                Severity = severity,
                Title = title,
                Explanation = explanation,
                Suggestion = suggestion,
                ModName = !string.IsNullOrEmpty(local?.Name) ? local.Name : modName,
                FolderPath = local?.FolderPath ?? string.Empty,
                CanDisableMod = local != null
            });
        }

        foreach (string raw in smapiLog.Split('\n'))
        {
            string line = raw.Trim();
            if (string.IsNullOrEmpty(line)) continue;

            var mMiss = MissingDepRegex.Match(line);
            if (mMiss.Success)
            {
                string mod = mMiss.Groups[1].Value.Trim();
                string deps = mMiss.Groups[2].Value.Trim();
                AddIssue($"miss:{mod}", "error",
                    HostStrings.Format("diagnostics.missingTitle", mod),
                    HostStrings.Format("diagnostics.missingReason", deps),
                    HostStrings.Get("diagnostics.missingAction"),
                    mod);
                continue;
            }

            var mFailDep = FailedDepRegex.Match(line);
            if (mFailDep.Success)
            {
                string mod = mFailDep.Groups[1].Value.Trim();
                string dep = mFailDep.Groups[2].Value.Trim();
                AddIssue($"fdep:{mod}", "error",
                    HostStrings.Format("diagnostics.dependencyTitle", mod),
                    HostStrings.Format("diagnostics.dependencyReason", dep),
                    HostStrings.Get("diagnostics.dependencyAction"),
                    mod);
                continue;
            }

            var mIncompat = IncompatibleModRegex.Match(line);
            if (mIncompat.Success)
            {
                string mod = mIncompat.Groups[1].Value.Trim();
                AddIssue($"incompat:{mod}", "error",
                    HostStrings.Format("diagnostics.oldTitle", mod),
                    HostStrings.Get("diagnostics.oldReason"),
                    HostStrings.Get("diagnostics.oldAction"),
                    mod);
                continue;
            }

            var mDup = DuplicateModRegex.Match(line);
            if (mDup.Success)
            {
                string mod = mDup.Groups[1].Value.Trim();
                AddIssue($"dup:{mod}", "error",
                    HostStrings.Format("diagnostics.duplicateTitle", mod),
                    HostStrings.Get("diagnostics.duplicateReason"),
                    HostStrings.Get("diagnostics.duplicateAction"),
                    mod);
                continue;
            }

            var mSmapi = RequiresNewerSmapiRegex.Match(line);
            if (mSmapi.Success)
            {
                string mod = mSmapi.Groups[1].Value.Trim();
                string reqVer = mSmapi.Groups[2].Value.Trim();
                AddIssue($"smapi:{mod}", "error",
                    HostStrings.Format("diagnostics.smapiTitle", mod),
                    HostStrings.Format("diagnostics.smapiReason", reqVer),
                    HostStrings.Get("diagnostics.smapiAction"),
                    mod);
                continue;
            }

            if (line.Contains("OutOfMemoryException", StringComparison.OrdinalIgnoreCase))
            {
                AddIssue("oom", "error",
                    HostStrings.Get("diagnostics.memoryTitle"),
                    HostStrings.Get("diagnostics.memoryReason"),
                    HostStrings.Get("diagnostics.memoryAction"));
                continue;
            }

            var mPrefix = SmapiPrefixRegex.Match(line);
            if (mPrefix.Success && IsErrorLine(line))
            {
                string source = mPrefix.Groups[1].Value.Trim();
                string body = mPrefix.Groups[2].Value.Trim();
                if (source.Equals("SMAPI", StringComparison.OrdinalIgnoreCase)) continue;

                if (body.Contains("failed in the", StringComparison.OrdinalIgnoreCase) ||
                    body.Contains("Exception", StringComparison.OrdinalIgnoreCase) ||
                    body.Contains("MissingMethod", StringComparison.OrdinalIgnoreCase) ||
                    body.Contains("TypeLoad", StringComparison.OrdinalIgnoreCase))
                {
                    AddIssue($"crash:{source}", "error",
                        HostStrings.Format("diagnostics.runtimeTitle", source),
                        HostStrings.Get("diagnostics.runtimeReason"),
                        HostStrings.Get("diagnostics.runtimeAction"),
                        source);
                }
                else if (body.Contains("Failed loading asset", StringComparison.OrdinalIgnoreCase) ||
                         body.Contains("ContentLoadException", StringComparison.OrdinalIgnoreCase))
                {
                    AddIssue($"asset:{source}", "warn",
                        HostStrings.Format("diagnostics.assetTitle", source),
                        HostStrings.Get("diagnostics.assetReason"),
                        HostStrings.Get("diagnostics.assetAction"),
                        source);
                }
            }
        }

        // Also check system low-memory exit reason if present
        string exits = ReadSystemExitReasons();
        if (exits.Contains("LOW_MEMORY", StringComparison.OrdinalIgnoreCase) || exits.Contains("reason=3 ", StringComparison.OrdinalIgnoreCase))
        {
            AddIssue("sys_lmk", "warn",
                HostStrings.Get("diagnostics.killedTitle"),
                HostStrings.Get("diagnostics.killedReason"),
                HostStrings.Get("diagnostics.killedAction"));
        }

        return results;
    }

    public static string BuildAiDiagnosisPrompt()
    {
        string latestLog = ReadTail(PathsConfig.LatestSmapiLogPath, MaxLogReadBytes);
        string crash = ReadTail(CrashManagedPath, 16 * 1024);
        string exits = ReadSystemExitReasons();

        var sb = new StringBuilder();
        sb.AppendLine(HostStrings.Get("diagnostics.intro"));
        sb.AppendLine(HostStrings.Get("diagnostics.request"));
        sb.AppendLine(HostStrings.Get("diagnostics.identify"));
        sb.AppendLine(HostStrings.Get("diagnostics.explain"));
        sb.AppendLine(HostStrings.Get("diagnostics.solve"));
        sb.AppendLine();
        sb.AppendLine(BuildRedactedReport(latestLog, crash, exits, maxChars: 12000));
        return sb.ToString();
    }

    public static string BuildAiLogFingerprintSource()
    {
        string latestLog = ReadTail(PathsConfig.LatestSmapiLogPath, MaxLogReadBytes);
        string crash = ReadTail(CrashManagedPath, 16 * 1024);
        if (string.IsNullOrWhiteSpace(latestLog) && string.IsNullOrWhiteSpace(crash))
            return string.Empty;
        return latestLog + "\n---CRASH---\n" + crash;
    }

    public static string BuildAiApiLogPayload(int maxChars = 10000)
    {
        string latestLog = ReadTail(PathsConfig.LatestSmapiLogPath, MaxLogReadBytes);
        string crash = ReadTail(CrashManagedPath, 16 * 1024);
        string exits = ReadSystemExitReasons();

        var sb = new StringBuilder();
        sb.AppendLine(BuildRedactedReport(latestLog, crash, exits, maxChars: Math.Max(4000, maxChars - 2200)));

        try
        {
            var scan = ModService.ScanMods();
            var enabledMods = scan.Mods.Where(m => m.Enabled && !m.Broken).Take(80).ToList();
            if (enabledMods.Count > 0)
            {
                sb.AppendLine();
                sb.AppendLine(HostStrings.Get("diagnostics.enabled"));
                foreach (var m in enabledMods)
                {
                    if (sb.Length > maxChars - 300) break;
                    sb.AppendLine($"- {m.Name} | {m.UniqueId} | {m.Version}");
                }
            }
        }
        catch { }

        string result = Redact(sb.ToString());
        return result.Length > maxChars ? result[..maxChars] : result;
    }

    private static string ClassifyLineLevel(string line)
    {
        if (IsErrorLine(line)) return "error";
        if (IsWarnLine(line)) return "warn";
        if (line.Contains(" TRACE ", StringComparison.OrdinalIgnoreCase) ||
            line.Contains(" DEBUG ", StringComparison.OrdinalIgnoreCase))
            return "trace";
        return "info";
    }

    private static (int errors, int warns) CountLogProblems(string text)
    {
        if (string.IsNullOrEmpty(text)) return (0, 0);
        int errors = 0, warns = 0;
        foreach (string line in text.Split('\n'))
        {
            if (IsErrorLine(line)) errors++;
            else if (IsWarnLine(line)) warns++;
        }
        return (errors, warns);
    }

    private static bool IsErrorLine(string line) =>
        line.Contains(" ERROR ", StringComparison.OrdinalIgnoreCase) ||
        line.Contains(" ALERT ", StringComparison.OrdinalIgnoreCase) ||
        line.Contains(" CRITICAL ", StringComparison.OrdinalIgnoreCase) ||
        line.Contains("Exception:", StringComparison.OrdinalIgnoreCase);

    private static bool IsWarnLine(string line) =>
        line.Contains(" WARN ", StringComparison.OrdinalIgnoreCase);

    public static string Redact(string text)
    {
        if (string.IsNullOrEmpty(text)) return string.Empty;
        string s = RedactSecretRegex.Replace(text, "$1=[REDACTED]");
        s = RedactUserPathRegex.Replace(s, "$1<USER>");
        return s;
    }

    private static string BuildRedactedReport(string smapiLog, string crashLog, string exitReasons, int maxChars = 24000)
    {
        var sb = new StringBuilder();
        sb.AppendLine(HostStrings.Get("diagnostics.warning"));
        sb.AppendLine(HostStrings.Format("diagnostics.header", StardewApkTool.CurrentVersionString, SmapiCoreManager.GetInstalledSmapiVersion(), (int)Build.VERSION.SdkInt));
        sb.AppendLine(HostStrings.Get("diagnostics.exits"));
        sb.AppendLine(exitReasons);

        if (!string.IsNullOrEmpty(crashLog))
        {
            sb.AppendLine(HostStrings.Get("diagnostics.crash"));
            sb.AppendLine(CompactLines(crashLog, maxChars / 4));
        }

        if (!string.IsNullOrEmpty(smapiLog))
        {
            sb.AppendLine(HostStrings.Get("diagnostics.log"));
            sb.AppendLine(CompactLines(smapiLog, (int)(maxChars * 0.65)));
        }

        string redacted = Redact(sb.ToString());
        return redacted.Length > maxChars ? redacted[..maxChars] : redacted;
    }

    private static string CompactLines(string input, int maxChars)
    {
        string[] lines = input.Split('\n');
        var keep = new SortedSet<int>();
        for (int i = 0; i < Math.Min(24, lines.Length); i++) keep.Add(i);
        for (int i = Math.Max(0, lines.Length - 48); i < lines.Length; i++) keep.Add(i);

        var errorCounts = new Dictionary<string, int>(StringComparer.Ordinal);
        var suppressedCounts = new Dictionary<string, int>(StringComparer.Ordinal);
        for (int i = 0; i < lines.Length; i++)
        {
            if (IsErrorLine(lines[i]))
            {
                string sig = NormalizeErrorSignature(lines[i]);
                errorCounts.TryGetValue(sig, out int seen);
                seen++;
                errorCounts[sig] = seen;
                if (seen <= 2)
                {
                    for (int j = Math.Max(0, i - 2); j <= Math.Min(lines.Length - 1, i + 10); j++)
                        keep.Add(j);
                }
                else
                {
                    suppressedCounts[sig] = seen;
                }
            }
        }
        var sb = new StringBuilder();
        foreach (int idx in keep)
        {
            if (sb.Length + lines[idx].Length + 1 > maxChars) break;
            sb.AppendLine(lines[idx].TrimEnd('\r'));
        }
        if (suppressedCounts.Count > 0 && sb.Length < maxChars - 120)
        {
            sb.AppendLine(HostStrings.Get("diagnostics.repeats"));
            foreach (var kv in suppressedCounts.OrderByDescending(x => x.Value).Take(8))
            {
                string note = $"[x{kv.Value}] {kv.Key}";
                if (sb.Length + note.Length + 2 > maxChars) break;
                sb.AppendLine(note);
            }
        }
        return sb.ToString();
    }

    private static string NormalizeErrorSignature(string line)
    {
        string trimmed = line.Trim();
        if (trimmed.StartsWith('[') && trimmed.IndexOf(']') is int close && close > 0 && close < 20)
            trimmed = trimmed[(close + 1)..].Trim();
        return trimmed.Length > 140 ? trimmed[..140] : trimmed;
    }

    private static string ReadSystemExitReasons()
    {
        if (Build.VERSION.SdkInt < BuildVersionCodes.R)
            return HostStrings.Get("diagnostics.unsupported");
        try
        {
            var am = Application.Context.GetSystemService(Context.ActivityService) as ActivityManager;
            var list = am?.GetHistoricalProcessExitReasons(Application.Context.PackageName, 0, 10);
            if (list == null || list.Count == 0) return HostStrings.Get("diagnostics.noHistory");
            var sb = new StringBuilder();
            foreach (var info in list)
            {
                sb.AppendLine(
                    $"[{DateTimeOffset.FromUnixTimeMilliseconds(info.Timestamp).LocalDateTime:MM-dd HH:mm:ss}] " +
                    $"{info.ProcessName} reason={info.Reason} status={info.Status} pss={info.Pss}KB rss={info.Rss}KB desc={info.Description}");
            }
            return sb.ToString().TrimEnd();
        }
        catch (Exception ex)
        {
            return HostStrings.Format("diagnostics.exitFailed", ex.Message);
        }
    }

    private static (string EntryName, string Content)? ReadLatestExitTrace()
    {
        if (Build.VERSION.SdkInt < BuildVersionCodes.R)
            return null;
        try
        {
            var am = Application.Context.GetSystemService(Context.ActivityService) as ActivityManager;
            var list = am?.GetHistoricalProcessExitReasons(Application.Context.PackageName, 0, 10);
            if (list == null || list.Count == 0)
                return null;

            foreach (var info in list)
            {
                bool isAnr = info.Reason == (int)ApplicationExitInfoReason.Anr;
                bool isNativeCrash = info.Reason == (int)ApplicationExitInfoReason.CrashNative;
                if (!isAnr && !isNativeCrash)
                    continue;

                using var stream = info.TraceInputStream;
                if (stream == null)
                    continue;

                const int maxTraceBytes = 512 * 1024;
                byte[] buffer = new byte[8192];
                using var ms = new MemoryStream();
                int total = 0;
                int read;
                while (total < maxTraceBytes && (read = stream.Read(buffer, 0, Math.Min(buffer.Length, maxTraceBytes - total))) > 0)
                {
                    ms.Write(buffer, 0, read);
                    total += read;
                }

                if (ms.Length == 0)
                    continue;

                string header =
                    $"=== ApplicationExitInfo Trace ===\n" +
                    $"Time: {DateTimeOffset.FromUnixTimeMilliseconds(info.Timestamp).LocalDateTime:O}\n" +
                    $"Process: {info.ProcessName} (pid={info.Pid})\n" +
                    $"Reason: {info.Reason} (status={info.Status})\n" +
                    $"Memory: pss={info.Pss}KB, rss={info.Rss}KB\n" +
                    $"Description: {info.Description}\n" +
                    (total >= maxTraceBytes ? "(Truncated at 512 KB)\n" : string.Empty) +
                    "\n";
                string body = Encoding.UTF8.GetString(ms.ToArray());
                string entryName = isAnr ? "anr-trace.txt" : "native-crash-trace.txt";
                return (entryName, header + body);
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"ReadLatestExitTrace skipped: {ex.Message}");
        }

        return null;
    }

    private static string ReadTail(string path, int maxBytes)
    {
        try
        {
            if (!File.Exists(path)) return string.Empty;
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            if (fs.Length > maxBytes) fs.Seek(-maxBytes, SeekOrigin.End);
            using var reader = new StreamReader(fs, Encoding.UTF8);
            return reader.ReadToEnd();
        }
        catch
        {
            return string.Empty;
        }
    }

    public static (string zipPath, string fileName) ExportDiagnosticBundleZip()
    {
        string shareDir = Path.Combine(PathsConfig.CacheDir, "share_exports");
        Directory.CreateDirectory(shareDir);

        foreach (string stale in Directory.GetFiles(shareDir, "resdw-diagnostics-*.zip"))
        {
            AtomicFile.TryDeleteFile(stale);
        }

        string fileName = $"resdw-diagnostics-{DateTime.Now:yyyyMMdd-HHmmss}.zip";
        string zipPath = Path.Combine(shareDir, fileName);

        var pluginScan = new Lazy<List<ModFixPluginDto>>(ModFixService.ListPlugins);
        var mods = ModService.ScanMods(ensureDirectories: true, installedPlugins: pluginScan);
        var modFixes = pluginScan.Value;
        var settings = LauncherSettings.Load();
        string exits = ReadSystemExitReasons();

        var summary = new StringBuilder();
        summary.AppendLine(HostStrings.Get("diagnostics.bundle"));
        summary.AppendLine(HostStrings.Format("diagnostics.generated", DateTimeOffset.Now.ToString("O")));
        summary.AppendLine(HostStrings.Format("diagnostics.version", StardewApkTool.GetLauncherVersionName(), StardewApkTool.GetLauncherVersionCode()));
        summary.AppendLine($"Android: {Build.VERSION.Release} (API {(int)Build.VERSION.SdkInt})");
        var (isContainer, containerReason) = ReSDW.Launcher.Game.DroitongCompatibility.Detect();
        summary.AppendLine(HostStrings.Format("diagnostics.device", Build.Manufacturer, Build.Model, Build.Hardware));
        summary.AppendLine(HostStrings.Format("diagnostics.container", isContainer, containerReason));
        summary.AppendLine($"ABIs: {string.Join(", ", Build.SupportedAbis ?? Array.Empty<string>())}");
        summary.AppendLine(HostStrings.Format("diagnostics.gc", System.Environment.GetEnvironmentVariable("MONO_GC_PARAMS") ?? HostStrings.Get("diagnostics.unset")));
        summary.AppendLine(HostStrings.Format("diagnostics.game", StardewApkTool.IsInstalled, StardewApkTool.CurrentVersionString, StardewApkTool.StoreKind, StardewApkTool.CurrentPackageInfo?.PackageName ?? "-"));
        summary.AppendLine(HostStrings.Format("diagnostics.probe", StardewApkTool.BuildDiagnosticLine()));
        summary.AppendLine(HostStrings.Format("diagnostics.smapi", SmapiCoreManager.IsInstalled, SmapiCoreManager.GetInstalledSmapiVersion()));
        summary.AppendLine(HostStrings.Format("diagnostics.ready", GameCloner.IsCloneUpToDate()));
        summary.AppendLine(HostStrings.Format("diagnostics.storage", FormatAvailableSpace(PathsConfig.ActiveDataRoot)));
        summary.AppendLine($"RustCore: {NativeCoreInterop.Version}");
        summary.AppendLine(HostStrings.Format("diagnostics.mirror", settings.DownloadMirror));
        summary.AppendLine(HostStrings.Format("diagnostics.mods", mods.Mods.Count, mods.Mods.Count(m => m.Enabled && !m.Broken), mods.Mods.Count(m => m.Broken)));
        summary.AppendLine(HostStrings.Format("diagnostics.patches", modFixes.Count(f => f.Enabled), modFixes.Count));
        summary.AppendLine();
        summary.AppendLine(HostStrings.Get("diagnostics.exitGroup"));
        summary.AppendLine(exits);
        summary.AppendLine();
        summary.AppendLine(HostStrings.Get("diagnostics.patchGroup"));
        foreach (var fix in modFixes.OrderBy(f => f.Id, StringComparer.OrdinalIgnoreCase))
        {
            summary.AppendLine($"- [{HostStrings.Get(fix.Enabled ? "compat.enabled" : "compat.disabled")}] {fix.Id} v{fix.Version} ({fix.Name})");
        }
        summary.AppendLine();
        summary.AppendLine(HostStrings.Get("diagnostics.modGroup"));
        foreach (var mod in mods.Mods.OrderByDescending(m => m.Enabled).ThenBy(m => m.Name, StringComparer.OrdinalIgnoreCase))
        {
            string state = HostStrings.Get(mod.Broken ? "mod.broken" : mod.Enabled ? "compat.enabled" : "compat.disabled");
            summary.AppendLine($"- [{state}] {mod.Name} ({mod.UniqueId}) v{mod.Version}");
        }

        using (var zip = ZipFile.Open(zipPath, ZipArchiveMode.Create))
        {
            WriteUtf8Entry(zip, "summary.txt", Redact(summary.ToString()));
            WriteUtf8Entry(zip, "mod-compat-report.txt", Redact(ModCompatService.BuildCompatSummaryReport(mods)));

            string launcherLog = ReadTail(PathsConfig.LauncherLogPath, 512 * 1024);
            if (!string.IsNullOrWhiteSpace(launcherLog))
                WriteUtf8Entry(zip, "launcher.log", Redact(launcherLog));

            string crashLog = ReadTail(CrashManagedPath, 256 * 1024);
            if (!string.IsNullOrWhiteSpace(crashLog))
                WriteUtf8Entry(zip, "crash-managed.txt", Redact(crashLog));

            string smapiLog = ReadTail(PathsConfig.LatestSmapiLogPath, 1024 * 1024);
            if (!string.IsNullOrWhiteSpace(smapiLog))
                WriteUtf8Entry(zip, "SMAPI-latest.txt", Redact(smapiLog));

            string prevSmapiLog = ReadTail(PathsConfig.PreviousSmapiLogPath, 1024 * 1024);
            if (!string.IsNullOrWhiteSpace(prevSmapiLog))
                WriteUtf8Entry(zip, "SMAPI-previous.txt", Redact(prevSmapiLog));

            var exitTrace = ReadLatestExitTrace();
            if (exitTrace.HasValue && !string.IsNullOrWhiteSpace(exitTrace.Value.Content))
                WriteUtf8Entry(zip, exitTrace.Value.EntryName, Redact(exitTrace.Value.Content));
        }

        return (zipPath, fileName);
    }

    private static string FormatAvailableSpace(string path)
    {
        try
        {
            Directory.CreateDirectory(path);
            var stat = new StatFs(path);
            long mb = stat.AvailableBytes / (1024L * 1024L);
            return $"{mb} MB";
        }
        catch (Exception ex)
        {
            return HostStrings.Format("diagnostics.unknown", ex.Message);
        }
    }

    private static void WriteUtf8Entry(ZipArchive zip, string entryName, string content)
    {
        var entry = zip.CreateEntry(entryName, CompressionLevel.Optimal);
        using var writer = new StreamWriter(entry.Open(), new UTF8Encoding(false));
        writer.Write(content);
    }
}
