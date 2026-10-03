using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using Android.App;
using Android.Content;
using Android.OS;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Detects HarmonyOS NEXT Droitong (卓易通) / Huawei Android containers and applies
/// MonoMod PlatformDetection + ScreenReceiver unlock safety fixes.
/// </summary>
public static class DroitongCompatibility
{
    public static (bool IsDroitong, string Reason) Detect()
    {
        try
        {
            string buildText = $"{Build.Display} {Build.Fingerprint} {Build.Model} {Build.Manufacturer} {Build.Brand}";
            if (ContainsContainerMarker(buildText))
                return (true, "branded-build");

            string cgroup = ReadProcLimited("/proc/self/cgroup", 16384);
            string mountinfo = ReadProcLimited("/proc/self/mountinfo", 65536);
            string procAll = cgroup + "\n" + mountinfo;

            if (ContainsContainerMarker(procAll))
                return (true, "branded-container");

            string? installer = GetInstallerPackage();
            if (string.Equals(installer, "com.zhuoyi.appstore.lite", StringComparison.OrdinalIgnoreCase))
                return (true, "droitong-installer");

            bool isHuawei = string.Equals(Build.Manufacturer, "HUAWEI", StringComparison.OrdinalIgnoreCase)
                            || string.Equals(Build.Brand, "HUAWEI", StringComparison.OrdinalIgnoreCase);
            if (isHuawei && (procAll.Contains("isulad", StringComparison.OrdinalIgnoreCase) ||
                             procAll.Contains("lxc", StringComparison.OrdinalIgnoreCase) ||
                             procAll.Contains("anco", StringComparison.OrdinalIgnoreCase)))
            {
                return (true, "huawei-container");
            }
        }
        catch
        {
            // Ignore detection errors
        }

        return (false, "standard-android");
    }

    public static void ApplyMonoModFixIfNeeded()
    {
        var (isDroitong, reason) = Detect();
        if (!isDroitong || RuntimeInformation.ProcessArchitecture != Architecture.Arm64)
            return;

        try
        {
            var pdType = Type.GetType("MonoMod.Utils.PlatformDetection, MonoMod.Utils");
            if (pdType == null) return;

            var osField = pdType.GetField("os", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);
            var archField = pdType.GetField("arch", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);

            if (osField != null && osField.FieldType.IsEnum)
            {
                object androidVal = Enum.Parse(osField.FieldType, "Android");
                osField.SetValue(null, androidVal);
            }
            if (archField != null && archField.FieldType.IsEnum)
            {
                object arm64Val = Enum.Parse(archField.FieldType, "Arm64");
                archField.SetValue(null, arm64Val);
            }
            Thread.MemoryBarrier();
            PathsConfig.AppendLauncherLog($"Applied Droitong MonoMod PlatformDetection fix ({reason})");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Droitong MonoMod fix warning: {ex.Message}");
        }
    }

    private static bool ContainsContainerMarker(string text)
    {
        return text.Contains("zhuoyi", StringComparison.OrdinalIgnoreCase)
            || text.Contains("droitong", StringComparison.OrdinalIgnoreCase)
            || text.Contains("EasyAbroad", StringComparison.OrdinalIgnoreCase);
    }

    private static string? GetInstallerPackage()
    {
        try
        {
            var pm = Application.Context.PackageManager;
            string pkg = Application.Context.PackageName!;
            if (Build.VERSION.SdkInt >= BuildVersionCodes.R)
                return pm?.GetInstallSourceInfo(pkg)?.InstallingPackageName;
            return pm?.GetInstallerPackageName(pkg);
        }
        catch
        {
            return null;
        }
    }

    private static string ReadProcLimited(string path, int maxBytes)
    {
        try
        {
            if (!File.Exists(path)) return string.Empty;
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            byte[] buf = new byte[maxBytes];
            int n = fs.Read(buf, 0, buf.Length);
            return n > 0 ? Encoding.UTF8.GetString(buf, 0, n) : string.Empty;
        }
        catch
        {
            return string.Empty;
        }
    }
}

/// <summary>
/// Guards MonoGame's ScreenReceiver on unlock to avoid null/disposed GameView crashes in container environments.
/// </summary>
public sealed class SafeScreenReceiver : BroadcastReceiver
{
    private readonly BroadcastReceiver _inner;

    public SafeScreenReceiver(BroadcastReceiver inner)
    {
        _inner = inner;
    }

    public override void OnReceive(Context? context, Intent? intent)
    {
        try
        {
            string? action = intent?.Action;
            if (action == Intent.ActionScreenOn || action == Intent.ActionUserPresent)
            {
                var km = context?.GetSystemService(Context.KeyguardService) as KeyguardManager;
                if (km != null && km.InKeyguardRestrictedInputMode())
                    return;
            }
            _inner.OnReceive(context, intent);
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SafeScreenReceiver suppressed crash: {ex.Message}");
        }
    }
}
