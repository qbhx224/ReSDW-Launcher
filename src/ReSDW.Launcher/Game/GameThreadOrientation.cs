using System.Reflection;
using Android.App;
using Android.Views;
using HarmonyLib;
using Microsoft.Xna.Framework;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Lock-free game-thread orientation poller (modeled on SMAPI-Mobile):
/// disables MonoGame's UI-thread orientation listener and polls safely inside Game.DoUpdate every 250ms.
/// </summary>
public static class GameThreadOrientation
{
    private static WeakReference<Activity>? _activityRef;
    private static int _active;
    private static int _dirty = 1;
    private static long _lastTickMs;
    private static SurfaceOrientation _lastRotation = (SurfaceOrientation)(-1);

    public static void Install(Harmony harmony)
    {
        try
        {
            var doUpdate = AccessTools.Method(typeof(Microsoft.Xna.Framework.Game), "DoUpdate");
            if (doUpdate != null)
            {
                harmony.Patch(doUpdate, prefix: new HarmonyMethod(typeof(GameThreadOrientation), nameof(PrefixDoUpdate)));
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"GameThreadOrientation patch warning: {ex.Message}");
        }
    }

    public static void Resume(Activity activity)
    {
        _activityRef = new WeakReference<Activity>(activity);
        DisableUiOrientationListener(activity);
        Interlocked.Exchange(ref _dirty, 1);
        Interlocked.Exchange(ref _active, 1);
    }

    public static void Pause()
    {
        Interlocked.Exchange(ref _active, 0);
    }

    public static void MarkDirty()
    {
        Interlocked.Exchange(ref _dirty, 1);
    }

    private static void DisableUiOrientationListener(Activity activity)
    {
        try
        {
            var field = typeof(AndroidGameActivity).GetField("_orientationListener", BindingFlags.Instance | BindingFlags.NonPublic);
            if (field?.GetValue(activity) is OrientationEventListener listener)
            {
                listener.Disable();
            }
        }
        catch { }
    }

    private static void PrefixDoUpdate(Microsoft.Xna.Framework.Game __instance)
    {
        if (Volatile.Read(ref _active) == 0) return;

        long now = Environment.TickCount64;
        bool forced = Interlocked.Exchange(ref _dirty, 0) == 1;
        if (!forced && now - Volatile.Read(ref _lastTickMs) < 250) return;
        Volatile.Write(ref _lastTickMs, now);

        if (_activityRef == null || !_activityRef.TryGetTarget(out var activity) || activity.IsDestroyed)
            return;

        try
        {
            var display = activity.WindowManager?.DefaultDisplay;
            if (display == null) return;
            var rot = display.Rotation;
            if (!forced && rot == _lastRotation) return;
            _lastRotation = rot;

            var dispOrientation = rot switch
            {
                SurfaceOrientation.Rotation90 => DisplayOrientation.LandscapeLeft,
                SurfaceOrientation.Rotation270 => DisplayOrientation.LandscapeRight,
                _ => DisplayOrientation.LandscapeLeft
            };

            var setOrient = __instance.Window?.GetType().GetMethod("SetOrientation", BindingFlags.Instance | BindingFlags.NonPublic | BindingFlags.Public);
            setOrient?.Invoke(__instance.Window, new object[] { dispOrientation, false });
        }
        catch { }
    }
}
