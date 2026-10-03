using System.Reflection;
using System.Runtime.InteropServices;
using Android.App;
using Android.Graphics;
using Android.OS;
using Android.Views;
using Android.Widget;
using HarmonyLib;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Zero-permission in-window FPS + PSS/GC memory overlay mounted into android.R.id.content
/// with one-tap native heap trimming via libc malloc_trim(0).
/// </summary>
public sealed class MemoryMonitorOverlay
{
    private static int _frameCounter;
    private static double _currentFps;
    private static long _lastFpsTickMs = System.Environment.TickCount64;

    private readonly Activity _activity;
    private readonly Handler _handler = new(Looper.MainLooper!);
    private TextView? _label;
    private bool _running;

    [DllImport("c", EntryPoint = "malloc_trim")]
    private static extern int MallocTrim(IntPtr pad);

    public MemoryMonitorOverlay(Activity activity)
    {
        _activity = activity;
    }

    public static void PatchGameRunnerDraw(Assembly gameAssembly, Harmony harmony)
    {
        try
        {
            var grType = gameAssembly.GetType("StardewValley.GameRunner");
            var drawMethod = grType?.GetMethod("Draw", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            if (drawMethod != null)
            {
                harmony.Patch(drawMethod, postfix: new HarmonyMethod(typeof(MemoryMonitorOverlay), nameof(PostfixReportFrame)));
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"FPS hook skipped: {ex.Message}");
        }
    }

    private static void PostfixReportFrame()
    {
        int count = Interlocked.Increment(ref _frameCounter);
        long now = System.Environment.TickCount64;
        long elapsed = now - Volatile.Read(ref _lastFpsTickMs);
        if (elapsed >= 1000)
        {
            Volatile.Write(ref _lastFpsTickMs, now);
            Interlocked.Exchange(ref _frameCounter, 0);
            _currentFps = count * 1000.0 / Math.Max(1, elapsed);
        }
    }

    public static void TrimMemory()
    {
        try
        {
            GC.Collect(GC.MaxGeneration, GCCollectionMode.Forced, blocking: false);
            Java.Lang.JavaSystem.Gc();
            try { MallocTrim(IntPtr.Zero); } catch { }
        }
        catch { }
    }

    public void Attach()
    {
        _activity.RunOnUiThread(() =>
        {
            if (_activity.IsDestroyed || _activity.IsFinishing) return;
            var root = _activity.FindViewById<FrameLayout>(Android.Resource.Id.Content);
            if (root == null) return;

            if (_label == null)
            {
                _label = new TextView(_activity)
                {
                    Text = "FPS -- | PSS -- MB",
                    TextSize = 11f
                };
                _label.SetTextColor(Color.ParseColor("#F0B443"));
                _label.SetBackgroundColor(Color.Argb(165, 15, 18, 24));
                _label.SetPadding(18, 8, 18, 8);
                _label.Click += (_, _) =>
                {
                    TrimMemory();
                    Toast.MakeText(_activity, "已触发 GC + malloc_trim(0) 内存修剪", ToastLength.Short)?.Show();
                };

                var lp = new FrameLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent)
                {
                    Gravity = GravityFlags.Top | GravityFlags.End,
                    TopMargin = 24,
                    RightMargin = 24
                };
                root.AddView(_label, lp);
            }

            if (!_running)
            {
                _running = true;
                ScheduleTick();
            }
        });
    }

    public void Stop()
    {
        _running = false;
        _handler.RemoveCallbacksAndMessages(null);
    }

    private void ScheduleTick()
    {
        if (!_running || _activity.IsDestroyed) return;
        _handler.PostDelayed(() =>
        {
            if (!_running || _label == null || _activity.IsDestroyed) return;
            try
            {
                var memInfo = new Android.OS.Debug.MemoryInfo();
                Android.OS.Debug.GetMemoryInfo(memInfo);
                double pssMb = memInfo.TotalPss / 1024.0;
                double gcMb = GC.GetTotalMemory(false) / (1024.0 * 1024.0);
                _label.Text = $"FPS {_currentFps:0} | PSS {pssMb:0}MB | GC {gcMb:0}MB";
            }
            catch { }
            ScheduleTick();
        }, 1000);
    }
}
