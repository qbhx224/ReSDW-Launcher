using System.Diagnostics;
using System.Reflection;
using Android.App;
using Android.Content;
using Android.Content.PM;
using Android.Content.Res;
using Android.OS;
using Android.Util;
using Android.Views;
using Android.Widget;
using HarmonyLib;
using Microsoft.Xna.Framework;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Pure Android host shell (:game isolated process) for Stardew Valley 1.6.15.3 + SMAPI-Android.
/// Responsibilities are strictly bounded to:
/// - AndroidGameActivity lifecycle, immersive display cutout, permissions, and input/startup overlays;
/// - StardewValley.MainActivity host contract required by ActivityMemberRewriter;
/// - Passing standard CLI options (--mods-path, --task-budget-ms, --adb-log-limit, --[no-]game-thread-orientation)
///   to StardewModdingAPI.Program.Main without monkey-patching SMAPI internals.
/// </summary>
[Activity(
    Name = "org.qbhx.resdwlauncher.SMAPIActivity",
    Process = ":game",
    Label = "@string/app_name",
    Icon = "@mipmap/ic_launcher",
    Theme = "@style/Theme.Splash",
    AlwaysRetainTaskState = true,
    LaunchMode = LaunchMode.SingleInstance,
    ScreenOrientation = ScreenOrientation.SensorLandscape,
    ConfigurationChanges = ConfigChanges.ColorMode | ConfigChanges.Density | ConfigChanges.FontScale |
                           ConfigChanges.Keyboard | ConfigChanges.KeyboardHidden | ConfigChanges.LayoutDirection |
                           ConfigChanges.Locale | ConfigChanges.Mcc | ConfigChanges.Mnc | ConfigChanges.Navigation |
                           ConfigChanges.Orientation | ConfigChanges.ScreenLayout | ConfigChanges.ScreenSize |
                           ConfigChanges.SmallestScreenSize | ConfigChanges.Touchscreen | ConfigChanges.UiMode)]
public class SMAPIActivity : AndroidGameActivity
{
    public static SMAPIActivity? Instance { get; private set; }
    private static int _bootedInProcess;

    // --- StardewValley.MainActivity contract members (rewritten by ActivityMemberRewriter) ---
    public bool IsDoingStorageMigration;

    private readonly Dictionary<BroadcastReceiver, SafeScreenReceiver> _safeReceivers = new();
    private Assembly? _gameAssembly;
    private StartupOverlay? _startupOverlay;
    private MemoryMonitorOverlay? _memoryOverlay;
    private LauncherSettings _settings = new();
    private Action? _pendingPermissionCallback;
    private volatile bool _startupReadyReported;

    private static readonly string[] RequiredPermissions =
    {
        "android.permission.ACCESS_NETWORK_STATE",
        "android.permission.ACCESS_WIFI_STATE",
        "android.permission.INTERNET",
        "android.permission.VIBRATE"
    };

    public bool HasPermissions =>
        RequiredPermissions.All(p => PackageManager?.CheckPermission(p, PackageName ?? string.Empty) == Permission.Granted);

    public bool IsAiClient => false;

    protected override void OnCreate(Bundle? savedInstanceState)
    {
        if (Interlocked.Exchange(ref _bootedInProcess, 1) != 0)
        {
            PathsConfig.AppendLauncherLog(
                $"SMAPIActivity.OnCreate re-entered in dirty :game process (PID={Android.OS.Process.MyPid()}); terminating cleanly to prevent duplicate SMAPI boot.");
            base.OnCreate(savedInstanceState);
            Finish();
            Android.OS.Process.KillProcess(Android.OS.Process.MyPid());
            return;
        }

        DiagnosticsService.InstallCrashHandlers("game");
        RenderOnUIThread = false;
        // Use DynamicMethod (skipVisibility: true) instead of MonoMod's Cecil generator,
        // avoiding .NET 9.0.10+ Mono rejection of MonoMod's malformed IgnoresAccessChecksTo attribute.
        System.Environment.SetEnvironmentVariable("MONOMOD_DMDType", "dm");
        MonoMod.Switches.SetSwitchValue(MonoMod.Switches.DMDType, "dm");
        DroitongCompatibility.EnsureMonoModPlatformDetection();
        InstallConsoleLogBridge();
        PathsConfig.AppendLauncherLog(
            $"SMAPIActivity.OnCreate: RenderOnUIThread={RenderOnUIThread}, MONO_GC_PARAMS={System.Environment.GetEnvironmentVariable("MONO_GC_PARAMS") ?? "(unset)"}");
        _settings = LauncherSettings.Load();
        HostLocale.RefreshFromSettings(_settings);
        // Pass the launcher preference to SMAPI and plugins without changing the game's culture.
        System.AppContext.SetData("ReSDW.Language", HostLocale.Code(HostLocale.Current));
        System.AppContext.SetData("ReSDW.RemoteCoopSessionPath", CoopSessionStore.SessionFilePath);
        System.AppContext.SetData("ReSDW.Startup.Loading", HostStrings.Get("launch.loadingMods"));
        System.AppContext.SetData("ReSDW.Startup.Ready", HostStrings.Get("launch.startupReady"));

        base.OnCreate(savedInstanceState);
        Instance = this;

        NativeLoadingInput.Install(this);
        try
        {
            SmapiCoreManager.HoldGameProcessLock();
            BootStardewAndSmapi();
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SMAPIActivity fatal boot error: {ex}");
            _startupOverlay?.Dismiss();
            ShowFatalDialog(HostStrings.Get("launch.failed"), ex.ToString());
        }
    }

    private void BootStardewAndSmapi()
    {
        SmapiCoreManager.RecoverPendingUpdateIfNeeded();
        _startupOverlay = new StartupOverlay(this);
        _startupOverlay.Attach();

        // 1. Ensure cloned game + SMAPI core are ready
        GameCloner.EnsureReady((msg, _) => _startupOverlay?.Report(msg, 0, false));
        using var assembliesLock = SmapiCoreManager.LockAssemblies();
        SmapiCoreManager.InstallAssemblyResolver();

        // 2. Load MonoGame & register host TitleContainer.OpenStream asset redirect
        GameAssemblyManager.LoadAssembly("MonoGame.Framework.dll");
        var harmony = new Harmony("ReSDW.GameHost");
        harmony.CreateClassProcessor(typeof(GameAssetManager)).Patch();

        // 3. Load Cecil-rewritten StardewValley.dll and bind MainActivity.instance = this
        _gameAssembly = GameAssemblyManager.LoadAssembly("StardewValley.dll");
        var mainActivityType = _gameAssembly.GetType("StardewValley.MainActivity")
            ?? throw new InvalidOperationException(HostStrings.Get("launch.activityMissing"));
        mainActivityType.GetField("instance", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
            ?.SetValue(null, this);

        var checkMig = mainActivityType.GetMethod("CheckStorageMigration", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
        if (checkMig != null)
        {
            harmony.Patch(checkMig, prefix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PrefixSkipMigration)));
        }

        // 4. Verify native libs & configure immersive fullscreen display
        NativeLibManager.VerifyNativeLibraries();
        ConfigureGameWindow();
        SetupDisplaySettings();
        SetPaddingForMenus();

        // 5. Optional host FPS & memory overlay
        if (_settings.EnableMemoryOverlay)
        {
            MemoryMonitorOverlay.PatchGameRunnerDraw(_gameAssembly, harmony);
            _memoryOverlay = new MemoryMonitorOverlay(this);
        }

        // 6. Hand off cleanly to SMAPI-Android via standard CLI arguments (zero SMAPI monkey-patching)
        RotatePreviousSmapiLog();
        var smapiAssembly = Assembly.LoadFrom(PathsConfig.SmapiDllPath);
        var programType = smapiAssembly.GetType("StardewModdingAPI.Program")
            ?? throw new InvalidOperationException(HostStrings.Get("launch.programMissing"));
        var mainMethod = programType.GetMethod("Main", BindingFlags.Static | BindingFlags.Public)
            ?? throw new InvalidOperationException(HostStrings.Get("launch.mainMissing"));

        string modsPath = Intent?.GetStringExtra("mods-path") ?? PathsConfig.ModsDir;
        var smapiArgs = new List<string>
        {
            "--mods-path", modsPath,
            "--task-budget-ms", _settings.Enable8msBudgetPatch ? "8" : "32",
            "--adb-log-limit", _settings.EnableAdbLogThrottle ? "24" : "0",
            _settings.EnableGameThreadOrientation ? "--game-thread-orientation" : "--no-game-thread-orientation"
        };

        PathsConfig.AppendLauncherLog(
            $"Handing off to StardewModdingAPI.Program.Main({string.Join(' ', smapiArgs)}) [Storage=Private]");
        mainMethod.Invoke(null, new object[] { smapiArgs.ToArray() });

        _memoryOverlay?.Attach();
        StartBootWatchdog(smapiAssembly);
    }

    private void StartBootWatchdog(Assembly smapiAssembly)
    {
        _ = Task.Run(async () =>
        {
            await Task.Delay(5000);
            try
            {
                const BindingFlags StaticMembers = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic;
                var loaderType = smapiAssembly.GetType("StardewModdingAPI.AndroidRuntime.Loading.AndroidModBootCoordinator")
                    ?? smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidModLoaderManager");
                var contentType = smapiAssembly.GetType("StardewModdingAPI.AndroidRuntime.Loading.AndroidContentBootGate")
                    ?? smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidContentLoaderManager");
                var modStatusProperty = loaderType?.GetProperty("Phase", StaticMembers)
                    ?? loaderType?.GetProperty("CurrentStatus", StaticMembers);
                var contentStateField = contentType?.GetField("LoadState", StaticMembers);
                var contentStateProperty = contentStateField == null
                    ? (contentType?.GetProperty("State", StaticMembers) ?? contentType?.GetProperty("LoadState", StaticMembers))
                    : null;
                object? ReadContentState() => contentStateField?.GetValue(null) ?? contentStateProperty?.GetValue(null);

                var modStatus = modStatusProperty?.GetValue(null);
                var contentState = ReadContentState();

                var runner = _gameAssembly?.GetType("StardewValley.GameRunner")
                    ?.GetField("instance", StaticMembers)
                    ?.GetValue(null) as Microsoft.Xna.Framework.Game;
                var view = runner?.Services.GetService(typeof(View)) as View;
                string viewInfo = "null";
                if (view != null)
                {
                    const BindingFlags F = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;
                    var vt = view.GetType();
                    var st = vt.GetField("_internalState", F)?.GetValue(view);
                    var sf = vt.GetField("androidSurfaceAvailable", F)?.GetValue(view);
                    var gl = vt.GetField("glContextAvailable", F)?.GetValue(view);
                    viewInfo = $"state={st}, surface={sf}, gl={gl}, attached={view.IsAttachedToWindow}, size={view.Width}x{view.Height}";
                }
                PathsConfig.AppendLauncherLog($"BootWatchdog(5s): ModLoader={modStatus}, ContentLoader={contentState}, View=({viewInfo})");

                var activityTool = smapiAssembly.GetType("StardewModdingAPI.AndroidRuntime.Host.AndroidHostActivity")
                    ?? smapiAssembly.GetType("StardewModdingAPI.Mobile.SMAPIActivityTool");
                if (_startupReadyReported || activityTool?.GetMethod("ReportStartupProgress", StaticMembers) != null)
                    return;

                var activeMenuProperty = _gameAssembly?.GetType("StardewValley.Game1")
                    ?.GetProperty("activeClickableMenu", StaticMembers);
                if (modStatusProperty == null || (contentStateField == null && contentStateProperty == null) || activeMenuProperty == null)
                    return;

                // Older SMAPI builds may still be loading when the watchdog first runs.
                while (!_startupReadyReported && !IsDestroyed && !IsFinishing)
                {
                    if (string.Equals(modStatus?.ToString(), "LoadedConfirm", StringComparison.OrdinalIgnoreCase)
                        && string.Equals(contentState?.ToString(), "Loaded", StringComparison.OrdinalIgnoreCase)
                        && activeMenuProperty.GetValue(null) != null)
                    {
                        SetLoadingInputBlocked(false);
                        ReportStartupProgress(HostStrings.Get("launch.complete"), 0, true);
                        return;
                    }

                    await Task.Delay(500);
                    modStatus = modStatusProperty.GetValue(null);
                    contentState = ReadContentState();
                }
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"BootWatchdog warning: {ex.Message}");
            }
        });
    }

    private static bool PrefixSkipMigration(ref bool __result)
    {
        __result = false;
        return false;
    }

    private void ConfigureGameWindow()
    {
        try
        {
            if (Build.VERSION.SdkInt >= BuildVersionCodes.P && Window?.Attributes != null)
            {
                Window.Attributes.LayoutInDisplayCutoutMode = LayoutInDisplayCutoutMode.ShortEdges;
            }
            Window?.AddFlags(WindowManagerFlags.Fullscreen | WindowManagerFlags.KeepScreenOn);
            SetImmersive();
        }
        catch { }
    }

    private void SetImmersive()
    {
        if (Window?.DecorView != null)
        {
            Window.DecorView.SystemUiVisibility = (StatusBarVisibility)5894;
        }
    }

    // --- SMAPI-Android Host Callback Contract (invoked optionally by SMAPIActivityTool) ---
    public void ReportStartupProgress(string message, int severity, bool ready)
    {
        // Older SMAPI builds send the original built-in progress labels.
        if (message == HostStrings.Get(HostLanguage.ZhHans, "launch.loadingMods"))
            message = HostStrings.Get("launch.loadingMods");
        else if (message == HostStrings.Get(HostLanguage.ZhHans, "launch.startupReady"))
            message = HostStrings.Get("launch.startupReady");
        if (ready)
        {
            _startupReadyReported = true;
            AndroidConsoleWriter.SuppressFileLogging = true;
            PathsConfig.AppendLauncherLog("SMAPI host callback reported startup ready -> dismissing StartupOverlay");
        }
        _startupOverlay?.Report(message, severity, ready);
        if (ready) _memoryOverlay?.Attach();
    }

    public void ReportStartupMetrics(int phase, int completed, int total, int contentPacks, string detail)
    {
        _startupOverlay?.ReportMetrics(phase, completed, total, contentPacks, detail);
    }

    public void SetLoadingInputBlocked(bool blocked)
    {
        NativeLoadingInput.SetBlocked(blocked);
    }

    // --- StardewValley.MainActivity Contract Methods ---
    public bool CheckStorageMigration() => false;

    public void LogPermissions()
    {
        PathsConfig.AppendLauncherLog($"LogPermissions: HasPermissions={HasPermissions}");
    }

    public void CheckAppPermissions()
    {
        LogPermissions();
        if (!HasPermissions) PromptForPermissions();
    }

    public void PromptForPermissionsIfNecessary(Action? callback)
    {
        if (HasPermissions)
        {
            callback?.Invoke();
            return;
        }
        _pendingPermissionCallback = callback;
        RunOnUiThread(PromptForPermissions);
    }

    public void PromptForPermissions()
    {
        string pkg = PackageName ?? string.Empty;
        string[] denied = RequiredPermissions
            .Where(p => PackageManager?.CheckPermission(p, pkg) != Permission.Granted)
            .ToArray();
        if (denied.Length > 0) RequestPermissions(denied, 1001);
    }

    public void ShowDiskFullDialogue()
    {
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing) return;
            var builder = new AlertDialog.Builder(this);
            builder.SetTitle(HostStrings.Get("launch.storage"));
            builder.SetMessage(HostStrings.Get("launch.clearSpace"));
            builder.SetPositiveButton(HostStrings.Get("launch.ok"), (_, _) => { });
            builder.Show();
        });
    }

    public int GetBuild() => (int)StardewApkTool.GetLauncherVersionCode();

    public void SetPaddingForMenus()
    {
        try
        {
            var game1Type = _gameAssembly?.GetType("StardewValley.Game1");
            if (game1Type == null) return;

            var toolbarPad = game1Type.GetField("toolbarPaddingX", BindingFlags.Static | BindingFlags.Public);
            var xEdge = game1Type.GetField("xEdge", BindingFlags.Static | BindingFlags.Public);
            toolbarPad?.SetValue(null, 20);

            if (Build.VERSION.SdkInt >= BuildVersionCodes.P &&
                Window?.DecorView?.RootWindowInsets?.DisplayCutout is DisplayCutout cutout &&
                (cutout.SafeInsetLeft > 0 || cutout.SafeInsetRight > 0))
            {
                int edge = Math.Min(90, Math.Max(cutout.SafeInsetLeft, cutout.SafeInsetRight));
                xEdge?.SetValue(null, edge);
                return;
            }

            var metrics = new DisplayMetrics();
            WindowManager?.DefaultDisplay?.GetRealMetrics(metrics);
            if (metrics.HeightPixels >= 1920 || metrics.WidthPixels >= 1920)
                xEdge?.SetValue(null, 20);
        }
        catch { }
    }

    public void SetupDisplaySettings()
    {
        try
        {
            _gameAssembly?.GetType("StardewValley.Mobile.MobileDisplay")
                ?.GetMethod("SetupDisplaySettings", BindingFlags.Static | BindingFlags.Public)
                ?.Invoke(null, null);
        }
        catch { }
    }

    public override void OnContentChanged()
    {
        base.OnContentChanged();
        _startupOverlay?.Attach();
    }

    public override Intent? RegisterReceiver(BroadcastReceiver? receiver, IntentFilter? filter)
    {
        if (receiver != null && ShouldWrapScreenReceiver(receiver))
        {
            var wrapped = WrapScreenReceiver(receiver);
            return base.RegisterReceiver(wrapped, filter);
        }
        return base.RegisterReceiver(receiver, filter);
    }

    private static bool ShouldWrapScreenReceiver(BroadcastReceiver receiver) =>
        receiver is not SafeScreenReceiver
        && receiver.GetType().Name.Contains("ScreenReceiver", StringComparison.Ordinal);

    private SafeScreenReceiver WrapScreenReceiver(BroadcastReceiver receiver)
    {
        lock (_safeReceivers)
        {
            if (_safeReceivers.TryGetValue(receiver, out var existing))
                return existing;
            var wrapped = new SafeScreenReceiver(receiver);
            _safeReceivers[receiver] = wrapped;
            return wrapped;
        }
    }

    public override void UnregisterReceiver(BroadcastReceiver? receiver)
    {
        if (receiver == null) return;
        BroadcastReceiver target = receiver;
        lock (_safeReceivers)
        {
            if (_safeReceivers.Remove(receiver, out var wrapped))
                target = wrapped;
        }
        try
        {
            base.UnregisterReceiver(target);
        }
        catch (Java.Lang.IllegalArgumentException ex)
        {
            // ColorOS / OplusScrollToTopManager$ unregister crash guard
            string name = target.Class?.Name ?? string.Empty;
            if (name.StartsWith("android.view.OplusScrollToTopManager$", StringComparison.Ordinal))
            {
                PathsConfig.AppendLauncherLog($"Suppressed ColorOS UnregisterReceiver crash: {name}");
                return;
            }
            PathsConfig.AppendLauncherLog($"UnregisterReceiver warning: {ex.Message}");
        }
    }

    protected override void OnResume()
    {
        base.OnResume();
        DispatchGameLifecycle(resume: true);
        RequestedOrientation = ScreenOrientation.SensorLandscape;
        SetImmersive();
    }

    protected override void OnPause()
    {
        DispatchGameLifecycle(resume: false);
        base.OnPause();
    }

    public override void OnWindowFocusChanged(bool hasFocus)
    {
        base.OnWindowFocusChanged(hasFocus);
        if (hasFocus)
        {
            RequestedOrientation = ScreenOrientation.SensorLandscape;
            SetImmersive();
        }
    }

    public override void OnRequestPermissionsResult(int requestCode, string[] permissions, Permission[] grantResults)
    {
        base.OnRequestPermissionsResult(requestCode, permissions, grantResults);
        if (HasPermissions)
        {
            var cb = _pendingPermissionCallback;
            _pendingPermissionCallback = null;
            cb?.Invoke();
        }
    }

    public override void OnTrimMemory(TrimMemory level)
    {
        base.OnTrimMemory(level);
        if (level >= TrimMemory.RunningLow)
        {
            PathsConfig.AppendLauncherLog($"SMAPIActivity.OnTrimMemory: level={level} ({(int)level})");
            MemoryMonitorOverlay.TrimMemoryAsync();
        }
    }

    protected override void OnDestroy()
    {
        try
        {
            _memoryOverlay?.Stop();
            _startupOverlay?.Dismiss();
            if (!IsChangingConfigurations && CoopSessionStore.Read() is { } session)
                CoopKeepAliveService.RequestDisconnect(this, session.SessionId);
            base.OnDestroy();
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SMAPIActivity.OnDestroy cleanup error: {ex.Message}");
        }
        finally
        {
            // Cleanly exit isolated :game process so memory is returned 100% to Android
            // and a subsequent launch never re-enters a dirty process with stale static game state.
            Android.OS.Process.KillProcess(Android.OS.Process.MyPid());
        }
    }

    private void DispatchGameLifecycle(bool resume)
    {
        try
        {
            var game1Type = _gameAssembly?.GetType("StardewValley.Game1");
            object? game1 = game1Type?.GetField("game1", BindingFlags.Static | BindingFlags.Public)?.GetValue(null);
            if (game1 == null) return;

            if (resume)
            {
                var resumeMethod = game1Type?.GetMethod("OnAppResume", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
                if (resumeMethod != null && !TryPostToGameMainThread(() => resumeMethod.Invoke(game1, null), "SMAPIActivity.OnAppResume"))
                {
                    resumeMethod.Invoke(game1, null);
                }
            }
            else
            {
                var sw = Stopwatch.StartNew();
                game1Type?.GetMethod("OnAppPause", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic)?.Invoke(game1, null);
                long pauseMs = sw.ElapsedMilliseconds;
                game1Type?.GetMethod("emergencyBackup", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)?.Invoke(null, null);
                long totalMs = sw.ElapsedMilliseconds;
                long backupMs = totalMs - pauseMs;
                if (totalMs >= 300)
                {
                    PathsConfig.AppendLauncherLog(
                        $"SMAPIActivity.OnPause slow: total={totalMs}ms (onAppPause={pauseMs}ms, emergencyBackup={backupMs}ms)");
                }
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Game lifecycle dispatch error: {ex.Message}");
        }
    }

    private static bool TryPostToGameMainThread(Action callback, string taskName)
    {
        try
        {
            var smapiAsm = AppDomain.CurrentDomain.GetAssemblies()
                .FirstOrDefault(a => string.Equals(a.GetName().Name, "StardewModdingAPI", StringComparison.OrdinalIgnoreCase));
            var hooksType = smapiAsm?.GetType("StardewModdingAPI.AndroidRuntime.Loop.AndroidModHooks", throwOnError: false);
            var enqueueMethod = hooksType?.GetMethod(
                "TryEnqueueOnGameThread",
                BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic,
                binder: null,
                types: new[] { typeof(Action), typeof(string) },
                modifiers: null);
            return enqueueMethod?.Invoke(null, new object?[] { callback, taskName }) is true;
        }
        catch
        {
            return false;
        }
    }

    private static void RotatePreviousSmapiLog()
    {
        try
        {
            string latest = PathsConfig.LatestSmapiLogPath;
            if (!File.Exists(latest))
                return;

            var info = new FileInfo(latest);
            if (info.Length <= 0)
                return;

            Directory.CreateDirectory(PathsConfig.ErrorLogsDir);
            File.Copy(latest, PathsConfig.PreviousSmapiLogPath, overwrite: true);
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"RotatePreviousSmapiLog skipped: {ex.Message}");
        }
    }

    private void ShowFatalDialog(string title, string details)
    {
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing) return;
            var builder = new AlertDialog.Builder(this);
            builder.SetTitle(title);
            builder.SetMessage(details.Length > 1500 ? details[..1500] : details);
            builder.SetPositiveButton(HostStrings.Get("launch.back"), (_, _) => Finish());
            builder.Show();
        });
    }

    private static void InstallConsoleLogBridge()
    {
        try
        {
            var writer = new AndroidConsoleWriter();
            Console.SetOut(writer);
            Console.SetError(writer);
        }
        catch { }
    }

    private sealed class AndroidConsoleWriter : TextWriter
    {
        public static volatile bool SuppressFileLogging;
        public override System.Text.Encoding Encoding => System.Text.Encoding.UTF8;
        public override void WriteLine(string? value)
        {
            if (string.IsNullOrWhiteSpace(value)) return;
            Android.Util.Log.Info("ReSDW-Console", value);
            if (!SuppressFileLogging &&
                (value.Contains("Exception", StringComparison.OrdinalIgnoreCase) ||
                 value.Contains("Error", StringComparison.OrdinalIgnoreCase) ||
                 value.Contains("Android", StringComparison.OrdinalIgnoreCase)))
            {
                PathsConfig.AppendLauncherLog("[Console] " + value);
            }
        }
        public override void WriteLine(object? value) => WriteLine(value?.ToString());
    }
}
