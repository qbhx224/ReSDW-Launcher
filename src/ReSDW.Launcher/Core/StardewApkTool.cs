using System.IO.Compression;
using Android.App;
using Android.Content.PM;
using Android.OS;
using Newtonsoft.Json;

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
    public static readonly Version RecommendedVersion = new(1, 6, 15, 3);

    private static readonly object RefreshLock = new();
    private static volatile ApkProbe? _lastProbe;

    private readonly record struct ApkFingerprint(string PackageName, long LastUpdateTime, string BaseApkPath, string SplitPaths);

    private sealed record ApkProbe(PackageInfo? PackageInfo, string StoreKind, ApkFingerprint? Fingerprint,
        string? Arm64ApkPath, string? ContentApkPath)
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

    public static Version? CurrentGameVersion => ParseGameVersion(CurrentVersionString);

    private static Version? ParseGameVersion(string version)
    {
        if (string.IsNullOrWhiteSpace(version)) return null;
        string clean = version.Split('-', ' ')[0];
        return Version.TryParse(clean, out var parsed) ? parsed : null;
    }

    public static bool IsGameVersionSupported => IsSupported(CurrentProbe);

    private static bool IsSupported(ApkProbe probe) =>
        Is64BitProcess
        && probe.Arm64ApkPath != null
        && probe.ContentApkPath != null
        && ParseGameVersion(probe.VersionString) is { } version
        && version >= MinSupportedVersion;

    internal static void ValidateGameForLaunch()
    {
        ApkProbe probe;
        lock (RefreshLock)
            probe = _lastProbe = ProbeLocked(saveDiskCache: false);

        if (probe.BaseApkPath == null)
            throw new InvalidOperationException("未检测到《星露谷物语》，请先安装游戏本体");
        if (!IsSupported(probe))
            throw new InvalidOperationException($"当前星露谷版本 ({probe.VersionString}) 不受支持或缺少 ARM64/Content 分包（需要 >= {MinSupportedVersion}）");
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
            return new ApkProbe(package, store, fingerprint, saved.Arm64ApkPath, saved.ContentApkPath);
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
                    if (contentApkPath == null && entry.FullName.StartsWith("assets/Content/", StringComparison.Ordinal))
                    {
                        contentApkPath = apk;
                    }
                    if (arm64ApkPath != null && contentApkPath != null)
                        break;
                }
            }
            catch
            {
                // Ignore unreadable split
            }
            if (arm64ApkPath != null && contentApkPath != null)
                break;
        }
        if (saveDiskCache)
            SaveDiskCacheAsync(fingerprint, arm64ApkPath, contentApkPath);
        return new ApkProbe(package, store, fingerprint, arm64ApkPath, contentApkPath);
    }
}
