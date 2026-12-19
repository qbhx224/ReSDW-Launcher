using System.IO.Compression;
using Android.App;
using Android.Content.PM;
using Android.OS;
using Newtonsoft.Json;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Content-signature-based Stardew Valley Split APK locator supporting both
/// Google Play (3-split) and Samsung Galaxy Store packages without brittle filename assumptions.
/// </summary>
public static class StardewApkTool
{
    public const string PlayStorePackage = "com.chucklefish.stardewvalley";
    public const string GalaxyStorePackage = "com.chucklefish.stardewvalleysamsung";
    public static readonly Version MinSupportedVersion = new(1, 6, 15, 3);

    private static readonly object RefreshLock = new();
    private static volatile ApkProbe? _lastProbe;

    private readonly record struct ApkFingerprint(string PackageName, long LastUpdateTime, string BaseApkPath, string SplitPaths);

    private sealed record ApkProbe(PackageInfo? PackageInfo, string StoreKind, ApkFingerprint? Fingerprint,
        string? Arm64ApkPath, string? ContentApkPath,
        bool HasArm32Assemblies = false, int SplitCount = 0, int ProbeReadErrorCount = 0)
    {
        public string? BaseApkPath => Fingerprint?.BaseApkPath;
        public string VersionString => PackageInfo?.VersionName ?? string.Empty;
    }

    private static ApkProbe CurrentProbe
    {
        get
        {
            if (_lastProbe is { } probe) return probe;
            lock (RefreshLock)
                return _lastProbe ?? RefreshLocked();
        }
    }

    public static PackageInfo? CurrentPackageInfo => CurrentProbe.PackageInfo;
    public static string StoreKind => CurrentProbe.StoreKind;
    public static string? BaseApkPath => CurrentProbe.BaseApkPath;
    public static string? Arm64ApkPath => CurrentProbe.Arm64ApkPath;
    public static string? ContentApkPath => CurrentProbe.ContentApkPath;

    public static bool Is64BitProcess => IntPtr.Size == 8;
    public static bool IsInstalled => CurrentProbe.BaseApkPath != null;
    public static string CurrentVersionString => CurrentProbe.VersionString;
    public static long GameLastUpdateTime => CurrentPackageInfo?.LastUpdateTime ?? 0;

    private static Version? ParseGameVersion(string version)
    {
        if (string.IsNullOrWhiteSpace(version)) return null;
        string clean = version.Split('-', ' ')[0];
        return Version.TryParse(clean, out var parsed) ? parsed : null;
    }

    public static bool IsGameVersionSupported => IsSupported(CurrentProbe);
    public static string UnsupportedReason => GetUnsupportedReason(CurrentProbe);

    private static bool IsSupported(ApkProbe probe) =>
        GetUnsupportedReason(probe).Length == 0;

    private static string GetUnsupportedReason(ApkProbe probe)
    {
        if (probe.BaseApkPath == null) return "not_installed";
        if (!Is64BitProcess) return "not_64bit_device";
        if (ParseGameVersion(probe.VersionString) is not { } version || version < MinSupportedVersion)
            return "version_too_old";
        if (probe.Arm64ApkPath == null && probe.ContentApkPath == null && probe.ProbeReadErrorCount > 0)
            return "apk_unreadable";
        if (probe.Arm64ApkPath == null)
            return probe.HasArm32Assemblies ? "missing_arm64_32bit" : "missing_arm64";
        if (probe.ContentApkPath == null)
            return "missing_content";
        return string.Empty;
    }

    public static string BuildUnsupportedMessage() => BuildUnsupportedMessage(CurrentProbe);

    private static string BuildUnsupportedMessage(ApkProbe probe) => GetUnsupportedReason(probe) switch
    {
        "not_installed" => HostStrings.Get("game.notInstalled"),
        "not_64bit_device" => HostStrings.Get("game.unsupported"),
        "version_too_old" => HostStrings.Format("game.update", probe.VersionString, MinSupportedVersion),
        "apk_unreadable" => HostStrings.Format("game.unreadable", probe.VersionString),
        "missing_arm64_32bit" => HostStrings.Format("game.wrongAbi", probe.VersionString),
        "missing_arm64" => HostStrings.Format("game.splitMissing", probe.VersionString),
        "missing_content" => HostStrings.Format("game.assetsMissing", probe.VersionString),
        _ => string.Empty
    };

    public static string BuildDiagnosticLine()
    {
        var probe = CurrentProbe;
        string reason = GetUnsupportedReason(probe);
        return $"arm64={probe.Arm64ApkPath != null}, arm32={probe.HasArm32Assemblies}, content={probe.ContentApkPath != null}, splits={probe.SplitCount}, readErrors={probe.ProbeReadErrorCount}, reason={(string.IsNullOrEmpty(reason) ? "ok" : reason)}";
    }

    internal static void ValidateGameForLaunch()
    {
        ApkProbe probe;
        lock (RefreshLock)
            probe = _lastProbe = ProbeLocked(saveDiskCache: false);

        if (probe.BaseApkPath == null)
            throw new InvalidOperationException(HostStrings.Get("game.notInstalled"));
        if (!IsSupported(probe))
            throw new InvalidOperationException(BuildUnsupportedMessage(probe));
    }

    public static PackageInfo? GetPackageInfo(string packageName)
    {
        try
        {
            var pm = Application.Context.PackageManager;
            if (pm == null) return null;
            if (Build.VERSION.SdkInt >= BuildVersionCodes.Tiramisu)
            {
                return pm.GetPackageInfo(packageName, PackageManager.PackageInfoFlags.Of(0L));
            }
            return pm.GetPackageInfo(packageName, 0);
        }
        catch
        {
            return null;
        }
    }

    public static long GetLauncherLastUpdateTime()
    {
        return GetPackageInfo(Application.Context.PackageName!)?.LastUpdateTime ?? 0;
    }

    public static long GetLauncherVersionCode()
    {
        var info = GetPackageInfo(Application.Context.PackageName!);
        if (info == null) return 0;
        return Build.VERSION.SdkInt >= BuildVersionCodes.P ? info.LongVersionCode : info.VersionCode;
    }

    public static string GetLauncherVersionName()
    {
        return GetPackageInfo(Application.Context.PackageName!)?.VersionName ?? string.Empty;
    }

    public static void Refresh()
    {
        lock (RefreshLock)
            RefreshLocked();
    }

    private sealed class PersistedApkProbe
    {
        public string PackageName { get; set; } = string.Empty;
        public long LastUpdateTime { get; set; }
        public string BaseApkPath { get; set; } = string.Empty;
        public string SplitPaths { get; set; } = string.Empty;
        public string? Arm64ApkPath { get; set; }
        public string? ContentApkPath { get; set; }
    }

    private static ApkProbe? TryLoadDiskCache(PackageInfo package, string store, ApkFingerprint fingerprint)
    {
        try
        {
            if (!File.Exists(PathsConfig.ApkProbeCachePath)) return null;
            var saved = JsonConvert.DeserializeObject<PersistedApkProbe>(File.ReadAllText(PathsConfig.ApkProbeCachePath));
            if (saved == null) return null;
            if (!string.Equals(saved.PackageName, fingerprint.PackageName, StringComparison.Ordinal) ||
                saved.LastUpdateTime != fingerprint.LastUpdateTime ||
                !string.Equals(saved.BaseApkPath, fingerprint.BaseApkPath, StringComparison.Ordinal) ||
                !string.Equals(saved.SplitPaths, fingerprint.SplitPaths, StringComparison.Ordinal))
            {
                return null;
            }
            if (string.IsNullOrEmpty(saved.Arm64ApkPath) || string.IsNullOrEmpty(saved.ContentApkPath) ||
                !File.Exists(saved.Arm64ApkPath) || !File.Exists(saved.ContentApkPath))
            {
                return null;
            }
            int splitCount = string.IsNullOrEmpty(saved.SplitPaths)
                ? 0
                : saved.SplitPaths.Split('\n', StringSplitOptions.RemoveEmptyEntries).Length;
            return new ApkProbe(package, store, fingerprint, saved.Arm64ApkPath, saved.ContentApkPath, SplitCount: splitCount);
        }
        catch
        {
            return null;
        }
    }

    private static void SaveDiskCacheAsync(ApkFingerprint fingerprint, string? arm64ApkPath, string? contentApkPath)
    {
        if (string.IsNullOrEmpty(arm64ApkPath) || string.IsNullOrEmpty(contentApkPath)) return;
        _ = Task.Run(() =>
        {
            try
            {
                var payload = new PersistedApkProbe
                {
                    PackageName = fingerprint.PackageName,
                    LastUpdateTime = fingerprint.LastUpdateTime,
                    BaseApkPath = fingerprint.BaseApkPath,
                    SplitPaths = fingerprint.SplitPaths,
                    Arm64ApkPath = arm64ApkPath,
                    ContentApkPath = contentApkPath
                };
                AtomicFile.WriteAllText(PathsConfig.ApkProbeCachePath, JsonConvert.SerializeObject(payload));
            }
            catch { }
        });
    }

    private static ApkProbe RefreshLocked() => _lastProbe = ProbeLocked(saveDiskCache: true);

    private static ApkProbe ProbeLocked(bool saveDiskCache)
    {
        var play = GetPackageInfo(PlayStorePackage);
        var package = play ?? GetPackageInfo(GalaxyStorePackage);
        string store = play != null ? "play" : (package != null ? "galaxy" : "unknown");
        var app = package?.ApplicationInfo;
        string? baseApkPath = app?.PublicSourceDir;
        if (package == null || app == null || string.IsNullOrEmpty(baseApkPath))
            return new ApkProbe(package, store, null, null, null);

        var splits = app.SplitPublicSourceDirs ?? app.SplitSourceDirs ?? Array.Empty<string>();
        var fingerprint = new ApkFingerprint(package.PackageName ?? "", package.LastUpdateTime,
            baseApkPath, string.Join('\n', splits));
        if (_lastProbe is { Arm64ApkPath: not null, ContentApkPath: not null } cached && cached.Fingerprint == fingerprint)
            return cached;

        if (TryLoadDiskCache(package, store, fingerprint) is { } diskCached)
            return diskCached;

        var candidates = new List<string> { baseApkPath };
        foreach (string split in splits)
        {
            if (!string.IsNullOrEmpty(split) && !candidates.Contains(split))
                candidates.Add(split);
        }

        string? arm64ApkPath = null;
        string? contentApkPath = null;
        bool hasArm32Assemblies = false;
        int readErrorCount = 0;
        // Probe actual ZIP contents instead of relying on fragile split filenames
        foreach (string apk in candidates)
        {
            if (!File.Exists(apk)) continue;
            try
            {
                using var zip = ZipFile.OpenRead(apk);
                foreach (var entry in zip.Entries)
                {
                    if (arm64ApkPath == null &&
                        (entry.FullName.Equals("lib/arm64-v8a/libassemblies.arm64-v8a.blob.so", StringComparison.Ordinal) ||
                         entry.FullName.Equals("assemblies/assemblies.arm64_v8a.blob", StringComparison.Ordinal)))
                    {
                        arm64ApkPath = apk;
                    }
                    else if (!hasArm32Assemblies &&
                             (entry.FullName.Equals("lib/armeabi-v7a/libassemblies.armeabi-v7a.blob.so", StringComparison.Ordinal) ||
                              entry.FullName.Equals("assemblies/assemblies.armeabi_v7a.blob", StringComparison.Ordinal)))
                    {
                        hasArm32Assemblies = true;
                    }
                    if (contentApkPath == null && entry.FullName.StartsWith("assets/Content/", StringComparison.Ordinal))
                    {
                        contentApkPath = apk;
                    }
                    if (arm64ApkPath != null && contentApkPath != null)
                        break;
                }
            }
            catch (Exception ex)
            {
                readErrorCount++;
                PathsConfig.AppendLauncherLog($"StardewApkTool probe failed for '{Path.GetFileName(apk)}': {ex.Message}");
            }
            if (arm64ApkPath != null && contentApkPath != null)
                break;
        }
        if (saveDiskCache)
            SaveDiskCacheAsync(fingerprint, arm64ApkPath, contentApkPath);
        return new ApkProbe(package, store, fingerprint, arm64ApkPath, contentApkPath,
            hasArm32Assemblies, splits.Count, readErrorCount);
    }
}
