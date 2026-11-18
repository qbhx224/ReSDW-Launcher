using System.IO.Compression;
using Android.App;
using Android.Content.PM;
using Android.OS;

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

    public static PackageInfo? CurrentPackageInfo { get; private set; }
    public static string StoreKind { get; private set; } = "unknown";
    public static string? BaseApkPath { get; private set; }
    public static string? Arm64ApkPath { get; private set; }
    public static string? ContentApkPath { get; private set; }

    public static bool Is64BitProcess => IntPtr.Size == 8;
    public static bool IsInstalled => CurrentPackageInfo != null && !string.IsNullOrEmpty(BaseApkPath);
    public static string CurrentVersionString => CurrentPackageInfo?.VersionName ?? string.Empty;
    public static long GameLastUpdateTime => CurrentPackageInfo?.LastUpdateTime ?? 0;

    public static Version? CurrentGameVersion
    {
        get
        {
            if (string.IsNullOrWhiteSpace(CurrentVersionString)) return null;
            string clean = CurrentVersionString.Split('-', ' ')[0];
            return Version.TryParse(clean, out var v) ? v : null;
        }
    }

    public static bool IsGameVersionSupported =>
        Is64BitProcess
        && IsInstalled
        && CurrentGameVersion != null
        && CurrentGameVersion >= MinSupportedVersion
        && !string.IsNullOrEmpty(Arm64ApkPath)
        && !string.IsNullOrEmpty(ContentApkPath);

    static StardewApkTool()
    {
        Refresh();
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
        var galaxy = GetPackageInfo(GalaxyStorePackage);
        var play = GetPackageInfo(PlayStorePackage);
        CurrentPackageInfo = play ?? galaxy;
        StoreKind = play != null ? "play" : (galaxy != null ? "galaxy" : "unknown");

        BaseApkPath = CurrentPackageInfo?.ApplicationInfo?.PublicSourceDir;
        Arm64ApkPath = null;
        ContentApkPath = null;

        if (CurrentPackageInfo?.ApplicationInfo == null || string.IsNullOrEmpty(BaseApkPath))
            return;

        var candidates = new List<string> { BaseApkPath };
        var splits = CurrentPackageInfo.ApplicationInfo.SplitPublicSourceDirs
                     ?? CurrentPackageInfo.ApplicationInfo.SplitSourceDirs;
        if (splits != null)
        {
            foreach (string s in splits)
            {
                if (!string.IsNullOrEmpty(s) && !candidates.Contains(s))
                    candidates.Add(s);
            }
        }

        // Probe actual ZIP contents instead of relying on fragile split filenames
        foreach (string apk in candidates)
        {
            if (!File.Exists(apk)) continue;
            try
            {
                using var zip = ZipFile.OpenRead(apk);
                foreach (var entry in zip.Entries)
                {
                    if (Arm64ApkPath == null &&
                        (entry.FullName.Equals("lib/arm64-v8a/libassemblies.arm64-v8a.blob.so", StringComparison.Ordinal) ||
                         entry.FullName.Equals("assemblies/assemblies.arm64_v8a.blob", StringComparison.Ordinal)))
                    {
                        Arm64ApkPath = apk;
                    }
                    if (ContentApkPath == null && entry.FullName.StartsWith("assets/Content/", StringComparison.Ordinal))
                    {
                        ContentApkPath = apk;
                    }
                    if (Arm64ApkPath != null && ContentApkPath != null)
                        return;
                }
            }
            catch
            {
                // Ignore unreadable split
            }
        }
    }
}
