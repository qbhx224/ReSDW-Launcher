using System.Reflection;
using System.Runtime.InteropServices;
using Android.App;
using Android.Graphics;
using Android.Views;
using Android.Widget;
using HarmonyLib;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Lightweight in-window FPS + RSS/GC memory overlay mounted into android.R.id.content
/// with one-tap native heap trimming via libc malloc_trim(0).
/// Samples /proc/self/statm (never /proc/self/smaps) on a low-priority background loop every 3s
/// to avoid holding Linux mmap_lock or triggering unnecessary UI thread / SurfaceFlinger work.
/// </summary>
public sealed class MemoryMonitorOverlay
{
    private const int SampleIntervalMs = 3000;

    private static int _frameCounter;
    private static double _currentFps;
    private static long _lastFpsTickMs = System.Environment.TickCount64;
    private static int _trimInProgress;
    private static readonly long PageSizeBytes = ResolvePageSize();

    private readonly Activity _activity;
    private TextView? _label;
    private CancellationTokenSource? _cts;
    private string _lastDisplayedText = string.Empty;
    private int _lastColorArgb = Color.ParseColor("#F0B443");

    private static readonly int ColorNormal = Color.ParseColor("#F0B443");
    private static readonly int ColorWarn = Color.ParseColor("#FF9800");
    private static readonly int ColorHigh = Color.ParseColor("#FF5252");

    [DllImport("c", EntryPoint = "malloc_trim")]
    private static extern int MallocTrim(IntPtr pad);

    public MemoryMonitorOverlay(Activity activity)
    {
        _activity = activity;
    }

    private static long ResolvePageSize()
    {
        return System.Environment.SystemPageSize > 0 ? System.Environment.SystemPageSize : 4096;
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
            Volatile.Write(ref _currentFps, count * 1000.0 / Math.Max(1, elapsed));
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

    public static void TrimMemoryAsync()
    {
        if (Interlocked.CompareExchange(ref _trimInProgress, 1, 0) != 0)
            return;

        _ = Task.Run(() =>
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            try
            {
                TrimMemory();
                long elapsed = sw.ElapsedMilliseconds;
                if (elapsed >= 200)
                    PathsConfig.AppendLauncherLog($"TrimMemoryAsync completed in {elapsed}ms");
            }
            finally
            {
                Interlocked.Exchange(ref _trimInProgress, 0);
            }
        });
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
                    Text = "FPS -- | RSS --MB | GC --MB",
                    TextSize = 11f
                };
                _label.SetTextColor(Color.ParseColor("#F0B443"));
                _label.SetBackgroundColor(Color.Argb(165, 15, 18, 24));
                _label.SetPadding(18, 8, 18, 8);
                _label.Click += (_, _) =>
                {
                    TrimMemoryAsync();
                    Toast.MakeText(_activity, HostStrings.Get("game.trim"), ToastLength.Short)?.Show();
                };

                var lp = new FrameLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent)
                {
                    Gravity = GravityFlags.Top | GravityFlags.CenterHorizontal,
                    TopMargin = 16
                };
                root.AddView(_label, lp);
            }

            StartSamplingLoop();
        });
    }

    public void Stop()
    {
        var cts = Interlocked.Exchange(ref _cts, null);
        if (cts != null)
        {
            try { cts.Cancel(); } catch { }
            cts.Dispose();
        }
    }

    private void StartSamplingLoop()
    {
        if (_cts != null) return;
        var cts = new CancellationTokenSource();
        if (Interlocked.CompareExchange(ref _cts, cts, null) != null)
        {
            cts.Dispose();
            return;
        }

        _ = Task.Run(async () =>
        {
            using var timer = new PeriodicTimer(TimeSpan.FromMilliseconds(SampleIntervalMs));
            try
            {
                while (await timer.WaitForNextTickAsync(cts.Token).ConfigureAwait(false))
                {
                    if (_activity.IsDestroyed || _activity.IsFinishing) break;

                    double fps = Volatile.Read(ref _currentFps);
                    double rssMb = ReadRssMegabytes();
                    long heapBytes = GC.GetGCMemoryInfo().HeapSizeBytes;
                    double gcMb = heapBytes > 0 ? heapBytes / (1024.0 * 1024.0) : 0.0;

                    string nextText = $"FPS {fps:0} | RSS {rssMb:0}MB | GC {gcMb:0}MB";
                    int nextColor = rssMb >= 2000 ? ColorHigh : (rssMb >= 1500 ? ColorWarn : ColorNormal);
                    if (string.Equals(nextText, _lastDisplayedText, StringComparison.Ordinal) && nextColor == _lastColorArgb)
                        continue;

                    _lastDisplayedText = nextText;
                    _lastColorArgb = nextColor;
                    _activity.RunOnUiThread(() =>
                    {
                        if (!cts.IsCancellationRequested && _label != null && !_activity.IsDestroyed && !_activity.IsFinishing)
                        {
                            _label.Text = nextText;
                            _label.SetTextColor(new Color(nextColor));
                        }
                    });
                }
            }
            catch (OperationCanceledException) { }
            catch { }
        }, cts.Token);
    }

    /// <summary>
    /// Reads resident set size directly from /proc/self/statm (&lt;0.1ms single read, zero mmap_lock contention).
    /// </summary>
    private static double ReadRssMegabytes()
    {
        try
        {
            string line = File.ReadAllText("/proc/self/statm");
            int firstSpace = line.IndexOf(' ');
            if (firstSpace < 0) return 0;
            int secondSpace = line.IndexOf(' ', firstSpace + 1);
            ReadOnlySpan<char> rssPagesSpan = secondSpace > firstSpace
                ? line.AsSpan(firstSpace + 1, secondSpace - firstSpace - 1)
                : line.AsSpan(firstSpace + 1).Trim();

            if (long.TryParse(rssPagesSpan, out long rssPages) && rssPages > 0)
            {
                return rssPages * (double)PageSizeBytes / (1024.0 * 1024.0);
            }
        }
        catch { }
        return 0;
    }
}
