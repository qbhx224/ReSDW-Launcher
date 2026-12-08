using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using Android.App;
using Android.Content;
using Android.OS;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Detects HarmonyOS NEXT / Android container environments (e.g. Droitong / 卓易通)
/// and unconditionally validates MonoMod's PlatformDetection before Harmony patching,
/// plus provides a null-safe BroadcastReceiver wrapper for MonoGame's ScreenReceiver.
/// </summary>
public static class DroitongCompatibility
{
    public static (bool IsContainer, string Reason) Detect()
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
            if (isHuawei && (procAll.Contains("isulad", StringComparison.OrdinalIgnoreCase)
                             || procAll.Contains("lxc", StringComparison.OrdinalIgnoreCase)
                             || procAll.Contains("anco", StringComparison.OrdinalIgnoreCase)))
            {
                return (true, "huawei-container");
            }
        }
        catch
        {
            // Ignore container probe errors
        }

        return (false, "standard-android");
    }

    /// <summary>
    /// Verifies MonoMod.Utils.PlatformDetection.OS and .Architecture before any Harmony / PlatformTriple
    /// initialization. Triggers MonoMod's internal initialization first (so platInitState becomes 1 and
    /// won't overwrite our fix later), then overrides os/arch only if they disagree with Android + process arch.
    /// </summary>
    public static void EnsureMonoModPlatformDetection()
    {
        try
        {
            var pdType = Type.GetType("MonoMod.Utils.PlatformDetection, MonoMod.Utils");
            if (pdType == null)
            {
                PathsConfig.AppendLauncherLog("PlatformDetection check skipped: MonoMod.Utils.PlatformDetection not found");
                return;
            }

            // Trigger EnsurePlatformInfoInitialized() first so platInitState transitions to initialized (1)
            // and subsequent reads of PlatformDetection.OS / .Architecture won't clobber our override.
            object? detectedOs = pdType.GetProperty("OS", BindingFlags.Static | BindingFlags.Public)?.GetValue(null);
            object? detectedArch = pdType.GetProperty("Architecture", BindingFlags.Static | BindingFlags.Public)?.GetValue(null);

            var osField = pdType.GetField("os", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);
            var archField = pdType.GetField("arch", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);
            var initStateField = pdType.GetField("platInitState", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public);

            if (osField == null || archField == null || !osField.FieldType.IsEnum || !archField.FieldType.IsEnum)
            {
                PathsConfig.AppendLauncherLog("PlatformDetection check skipped: expected os/arch enum fields not found");
                return;
            }

            object expectedOs = Enum.Parse(osField.FieldType, "Android");
            string? expectedArchName = RuntimeInformation.ProcessArchitecture switch
            {
                Architecture.Arm64 => "Arm64",
                Architecture.Arm => "Arm",
                Architecture.X64 => "x86_64",
                Architecture.X86 => "x86",
                _ => null
            };
            object? expectedArch = expectedArchName != null && Enum.TryParse(archField.FieldType, expectedArchName, ignoreCase: true, out object? parsedArch)
                ? parsedArch
                : null;

            bool osMismatch = !Equals(detectedOs, expectedOs);
            bool archMismatch = expectedArch != null && !Equals(detectedArch, expectedArch);

            if (!osMismatch && !archMismatch)
                return;

            if (osMismatch)
                osField.SetValue(null, expectedOs);
            if (archMismatch && expectedArch != null)
                archField.SetValue(null, expectedArch);
            if (initStateField != null && initStateField.FieldType == typeof(int))
                initStateField.SetValue(null, 1);

            Thread.MemoryBarrier();

            var (_, envReason) = Detect();
            PathsConfig.AppendLauncherLog(
                $"MonoMod PlatformDetection corrected: os={detectedOs}->{expectedOs}, arch={detectedArch}->{expectedArch ?? detectedArch} (env={envReason})");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"MonoMod PlatformDetection check warning: {ex.Message}");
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
/// Guards MonoGame's ScreenReceiver on screen-on / unlock broadcasts so null or disposed
/// GameView / Game.Instance states (e.g. during startup fatal dialogs or container resumes) never crash :game.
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
            PathsConfig.AppendLauncherLog($"SafeScreenReceiver suppressed crash: {ex.GetType().Name}: {ex.Message}");
        }
    }
}
