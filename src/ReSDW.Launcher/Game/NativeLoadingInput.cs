using Android.App;
using Android.Runtime;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// JNI bridge to embedded Java class org.qbhx.resdwlauncher.input.NativeInputGuard.
/// </summary>
public static class NativeLoadingInput
{
    public static void Install(Activity activity)
    {
        try
        {
            IntPtr cls = JNIEnv.FindClass("org/qbhx/resdwlauncher/input/NativeInputGuard");
            IntPtr mid = JNIEnv.GetStaticMethodID(cls, "install", "(Landroid/app/Activity;)V");
            JNIEnv.CallStaticVoidMethod(cls, mid, new JValue(activity));
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"NativeInputGuard.install failed: {ex.Message}");
        }
    }

    public static void SetBlocked(bool blocked)
    {
        try
        {
            IntPtr cls = JNIEnv.FindClass("org/qbhx/resdwlauncher/input/NativeInputGuard");
            IntPtr mid = JNIEnv.GetStaticMethodID(cls, "setBlocked", "(Z)V");
            JNIEnv.CallStaticVoidMethod(cls, mid, new JValue(blocked));
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"NativeInputGuard.setBlocked failed: {ex.Message}");
        }
    }
}
