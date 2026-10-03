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

namespace ReSDW.Launcher.Game;

/// <summary>
/// Isolated (:game process) AndroidGameActivity host for Stardew Valley 1.6.15.3 + SMAPI 4.5.2.
/// Implements the complete StardewValley.MainActivity host contract required by ActivityMemberRewriter
/// as well as SMAPI 4.5.2 mobile hooks (ReportStartupProgress, SetLoadingInputBlocked).
/// </summary>
[Activity(
    Name = "com.resdw.launcher.SMAPIActivity",
    Process = ":game",
    Label = "@string/app_name",
    Icon = "@drawable/icon",
    Theme = "@style/Theme.Splash",
    AlwaysRetainTaskState = true,
    LaunchMode = LaunchMode.SingleInstance,
    ScreenOrientation = ScreenOrientation.SensorLandscape,
    ConfigurationChanges = ConfigChanges.Keyboard | ConfigChanges.KeyboardHidden | ConfigChanges.Orientation |
                           ConfigChanges.ScreenLayout | ConfigChanges.ScreenSize | ConfigChanges.SmallestScreenSize | ConfigChanges.UiMode)]
public class SMAPIActivity : AndroidGameActivity
{
    public static SMAPIActivity? Instance { get; private set; }

    // --- StardewValley.MainActivity contract members (rewritten by ActivityMemberRewriter) ---
    public bool IsDoingStorageMigration;

    private readonly Dictionary<BroadcastReceiver, SafeScreenReceiver> _safeReceivers = new();
    private Assembly? _gameAssembly;
    private StartupOverlay? _startupOverlay;
    private MemoryMonitorOverlay? _memoryOverlay;
    private LauncherSettings _settings = new();
    private Action? _pendingPermissionCallback;
    private bool _droitongActive;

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
        DiagnosticsService.InstallCrashHandlers("game");
        // Use DynamicMethod (skipVisibility: true) instead of MonoMod's Cecil generator,
        // avoiding .NET 9.0.10+ Mono rejection of MonoMod's malformed IgnoresAccessChecksTo attribute.
        System.Environment.SetEnvironmentVariable("MONOMOD_DMDType", "dm");
        MonoMod.Switches.SetSwitchValue(MonoMod.Switches.DMDType, "dm");
        InstallConsoleLogBridge();
        _settings = LauncherSettings.Load();

        base.OnCreate(savedInstanceState);
        Instance = this;

        if (_settings.EnableDroitongFix)
        {
            var (isDroitong, _) = DroitongCompatibility.Detect();
            _droitongActive = isDroitong;
            DroitongCompatibility.ApplyMonoModFixIfNeeded();
        }

        NativeLoadingInput.Install(this);
        _startupOverlay = new StartupOverlay(this);
        _startupOverlay.Attach();

        try
        {
            BootStardewAndSmapi();
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SMAPIActivity fatal boot error: {ex}");
            _startupOverlay?.Dismiss();
            ShowFatalDialog("启动星露谷失败", ex.ToString());
        }
    }

    private void BootStardewAndSmapi()
    {
        // 1. Ensure cloned game + bundled SMAPI core are ready
        GameCloner.EnsureReady((msg, _) => _startupOverlay?.Report(msg, 0, false));
        BundledCoreManager.InstallAssemblyResolver();

        // 2. Load MonoGame & register Harmony patches (TitleContainer.OpenStream + GameThreadOrientation)
        GameAssemblyManager.LoadAssembly("MonoGame.Framework.dll");
        var harmony = new Harmony("ReSDW.GameHost");
        harmony.PatchAll(typeof(GameAssetManager).Assembly);

        if (_settings.EnableGameThreadOrientation)
            GameThreadOrientation.Install(harmony);

        // 3. Load Cecil-rewritten StardewValley.dll and bind MainActivity.instance = this
        _gameAssembly = GameAssemblyManager.LoadAssembly("StardewValley.dll");
        var mainActivityType = _gameAssembly.GetType("StardewValley.MainActivity")
            ?? throw new InvalidOperationException("StardewValley.MainActivity type not found");
        mainActivityType.GetField("instance", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
            ?.SetValue(null, this);

        // Patch CheckStorageMigration as belt-and-suspenders safety
        var checkMig = mainActivityType.GetMethod("CheckStorageMigration", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
        if (checkMig != null)
        {
            harmony.Patch(checkMig, prefix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PrefixSkipMigration)));
        }

        // 3b. Optional Shared Storage (/sdcard/ReSDW/) save path redirection (must patch before Game1 static init)
        if (PathsConfig.IsSharedStorageActive)
        {
            PatchSharedSavePaths(_gameAssembly, harmony);
        }

        // 4. Verify native libs & configure immersive fullscreen display
        NativeLibManager.VerifyNativeLibraries();
        ConfigureGameWindow();
        SetupDisplaySettings();
        SetPaddingForMenus();

        // 5. Optional FPS & memory overlay
        if (_settings.EnableMemoryOverlay)
        {
            MemoryMonitorOverlay.PatchGameRunnerDraw(_gameAssembly, harmony);
            _memoryOverlay = new MemoryMonitorOverlay(this);
        }

        // 6. Load self-compiled SMAPI-Android 4.5.2, apply hooks & performance patchers, and invoke Program.Main
        var smapiAssembly = Assembly.LoadFrom(PathsConfig.SmapiDllPath);
        PatchCecilReadModuleForIsolatedProcess(harmony);
        PatchNet9AndroidConsoleColor(smapiAssembly, harmony);
        PatchSmapiAndroidStartupBridge(smapiAssembly, harmony);
        SmapiPerformancePatcher.Apply(smapiAssembly, _settings.Enable8msBudgetPatch, _settings.EnableAdbLogThrottle);

        var programType = smapiAssembly.GetType("StardewModdingAPI.Program")
            ?? throw new InvalidOperationException("StardewModdingAPI.Program not found");
        var mainMethod = programType.GetMethod("Main", BindingFlags.Static | BindingFlags.Public)
            ?? throw new InvalidOperationException("StardewModdingAPI.Program.Main not found");

        string modsPath = Intent?.GetStringExtra("mods-path") ?? PathsConfig.ModsDir;
        PathsConfig.AppendLauncherLog(
            $"Handing off to StardewModdingAPI.Program.Main(--mods-path {modsPath}) [Storage={(PathsConfig.IsSharedStorageActive ? "Shared" : "Private")}]");
        mainMethod.Invoke(null, new object[] { new[] { "--mods-path", modsPath } });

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
                var loaderType = smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidModLoaderManager");
                var contentType = smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidContentLoaderManager");
                var modStatus = loaderType?.GetProperty("CurrentStatus", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)?.GetValue(null);
                var contentState = contentType?.GetProperty("LoadState", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)?.GetValue(null);

                var runner = _gameAssembly?.GetType("StardewValley.GameRunner")
                    ?.GetField("instance", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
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

    /// <summary>
    /// Redirects Game1.savesPath and Game1.hiddenSavesPath when Shared Storage (/sdcard/ReSDW/) is active.
    /// Verified via StardewValley.dll IL: Game1.InitializeRunner assigns both static fields once at boot.
    /// </summary>
    private static void PatchSharedSavePaths(Assembly gameAssembly, Harmony harmony)
    {
        try
        {
            var game1Type = gameAssembly.GetType("StardewValley.Game1");
            var initRunner = game1Type?.GetMethod("InitializeRunner", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic);
            if (initRunner != null)
            {
                harmony.Patch(initRunner, postfix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PostfixRedirectSavePaths)));
                PathsConfig.AppendLauncherLog($"Installed Game1.InitializeRunner save redirect -> {PathsConfig.SavesDir}");
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Shared save redirect patch warning: {ex.Message}");
        }
    }

    private static void PostfixRedirectSavePaths()
    {
        try
        {
            var game1Type = Instance?._gameAssembly?.GetType("StardewValley.Game1");
            if (game1Type == null) return;

            string savesDir = PathsConfig.SavesDir;
            string hiddenDir = PathsConfig.HiddenSavesDir;
            Directory.CreateDirectory(savesDir);
            Directory.CreateDirectory(hiddenDir);

            game1Type.GetField("savesPath", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
                ?.SetValue(null, savesDir);
            game1Type.GetField("hiddenSavesPath", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
                ?.SetValue(null, hiddenDir);

            PathsConfig.AppendLauncherLog($"Redirected Game1.savesPath='{savesDir}', hiddenSavesPath='{hiddenDir}'");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Redirect save paths runtime warning: {ex.Message}");
        }
    }

    /// <summary>
    /// On .NET 9 for Android, System.Console.BackgroundColor throws PlatformNotSupportedException,
    /// which crashes SMAPI's ColorfulConsoleWriter.GetConsoleColorScheme during LogManager construction.
    /// Bypass console color probing cleanly on Android.
    /// </summary>
    private static void PatchNet9AndroidConsoleColor(Assembly smapiAssembly, Harmony harmony)
    {
        try
        {
            var writerType = smapiAssembly.GetType("StardewModdingAPI.Internal.ConsoleWriting.ColorfulConsoleWriter");
            var setColors = writerType?.GetMethod("SetColors", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            if (setColors != null)
            {
                harmony.Patch(setColors, prefix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PrefixSkipConsoleColors)));
                PathsConfig.AppendLauncherLog("Installed .NET 9 Android ColorfulConsoleWriter.SetColors compatibility guard");
            }

            var bgGetter = typeof(Console).GetProperty(nameof(Console.BackgroundColor))?.GetGetMethod();
            if (bgGetter != null)
            {
                harmony.Patch(bgGetter, prefix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PrefixConsoleBackgroundColor)));
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"ConsoleColor compat patch warning: {ex.Message}");
        }
    }

    private static bool PrefixSkipConsoleColors() => false;

    private static bool PrefixConsoleBackgroundColor(ref ConsoleColor __result)
    {
        __result = ConsoleColor.Black;
        return false;
    }

    /// <summary>
    /// Bridges self-compiled SMAPI-Android's AndroidModLoaderManager screen logger lifecycle
    /// into ReSDW's native StartupOverlay and NativeLoadingInput guard so the overlay automatically
    /// displays live mod loading status and dismisses the instant Game1 reaches the title screen.
    /// </summary>
    private static void PatchSmapiAndroidStartupBridge(Assembly smapiAssembly, Harmony harmony)
    {
        try
        {
            var loaderType = smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidModLoaderManager");
            if (loaderType == null) return;

            var startMethod = loaderType.GetMethod("StartLoggerToScreen", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic);
            if (startMethod != null)
                harmony.Patch(startMethod, postfix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PostfixSmapiStartLogger)));

            var logMethod = loaderType.GetMethod("OnLogImpl", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic);
            if (logMethod != null)
                harmony.Patch(logMethod, postfix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PostfixSmapiLogLine)));

            var stopMethod = loaderType.GetMethod("StopLoggerToScreen", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic);
            if (stopMethod != null)
                harmony.Patch(stopMethod, postfix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PostfixSmapiStopLogger)));

            PathsConfig.AppendLauncherLog("Installed SMAPI-Android StartupOverlay lifecycle bridge");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SMAPI-Android startup bridge warning: {ex.Message}");
        }
    }

    private static void PostfixSmapiStartLogger()
    {
        Instance?.SetLoadingInputBlocked(true);
        Instance?.ReportStartupProgress("正在加载 SMAPI 模组与游戏内容...", 0, false);
    }

    private static void PostfixSmapiLogLine(object? logLevel, string? msg)
    {
        if (string.IsNullOrWhiteSpace(msg)) return;
        string firstLine = msg.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault()?.Trim() ?? string.Empty;
        if (string.IsNullOrEmpty(firstLine)) return;
        if (firstLine.Length > 100) firstLine = firstLine[..100] + "…";

        string lvl = logLevel?.ToString() ?? string.Empty;
        int severity = lvl.Equals("Error", StringComparison.OrdinalIgnoreCase) || lvl.Equals("Alert", StringComparison.OrdinalIgnoreCase)
            ? 2
            : lvl.Equals("Warn", StringComparison.OrdinalIgnoreCase) ? 1 : 0;

        Instance?.ReportStartupProgress(firstLine, severity, false);
    }

    private static void PostfixSmapiStopLogger()
    {
        PathsConfig.AppendLauncherLog("SMAPI-Android StopLoggerToScreen reached -> dismissing StartupOverlay");
        Instance?.SetLoadingInputBlocked(false);
        Instance?.ReportStartupProgress("启动完成", 0, true);
    }

    /// <summary>
    /// In an isolated :game process, SMAPIActivity inherits AndroidGameActivity so MonoGame.Framework.dll
    /// is loaded from the in-memory XABA bundle before OnCreate runs. Its Module.FullyQualifiedName may
    /// be "/MonoGame.Framework.dll" or "&lt;Unknown&gt;", causing SMAPI's PlatformAssemblyMap to pass a
    /// non-existent path to Mono.Cecil.ModuleDefinition.ReadModule. Redirect cleanly to AssembliesDir.
    /// </summary>
    private static void PatchCecilReadModuleForIsolatedProcess(Harmony harmony)
    {
        try
        {
            // Patch Mono.Cecil.ModuleDefinition.ReadModule across all loaded Mono.Cecil assemblies
            // (and preload smapi-internal/Mono.Cecil.dll if distinct).
            var cecilTypes = new HashSet<Type> { typeof(Mono.Cecil.ModuleDefinition) };
            foreach (var asm in AppDomain.CurrentDomain.GetAssemblies())
            {
                if (string.Equals(asm.GetName().Name, "Mono.Cecil", StringComparison.OrdinalIgnoreCase))
                {
                    var t = asm.GetType("Mono.Cecil.ModuleDefinition");
                    if (t != null) cecilTypes.Add(t);
                }
            }
            foreach (var mdType in cecilTypes)
            {
                foreach (var m in mdType.GetMethods(BindingFlags.Static | BindingFlags.Public))
                {
                    if (m.Name != "ReadModule") continue;
                    var ps = m.GetParameters();
                    if (ps.Length >= 1 && ps[0].ParameterType == typeof(string))
                    {
                        harmony.Patch(m, prefix: new HarmonyMethod(typeof(SMAPIActivity), nameof(PrefixCecilReadModule)));
                    }
                }
            }
            PathsConfig.AppendLauncherLog($"Installed isolated-process Cecil ReadModule path redirect ({cecilTypes.Count} type(s))");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Cecil ReadModule patch warning: {ex.Message}");
        }
    }

    private static void PrefixCecilReadModule(ref string fileName)
    {
        if (string.IsNullOrEmpty(fileName) || File.Exists(fileName)) return;

        // XABA in-memory modules report FullyQualifiedName without ".dll" (e.g. "MonoGame.Framework")
        if (File.Exists(fileName + ".dll"))
        {
            PathsConfig.AppendLauncherLog($"Redirected Cecil ReadModule: '{fileName}' -> '{fileName}.dll'");
            fileName += ".dll";
            return;
        }

        string leaf = Path.GetFileName(fileName);
        if (leaf == "<Unknown>") leaf = "MonoGame.Framework.dll";
        else if (!leaf.EndsWith(".dll", StringComparison.OrdinalIgnoreCase)) leaf += ".dll";

        string candidate = Path.Combine(PathsConfig.AssembliesDir, leaf);
        if (File.Exists(candidate))
        {
            PathsConfig.AppendLauncherLog($"Redirected Cecil ReadModule: '{fileName}' -> '{candidate}'");
            fileName = candidate;
            return;
        }

        string internalCandidate = Path.Combine(PathsConfig.AssembliesDir, "smapi-internal", leaf);
        if (File.Exists(internalCandidate))
        {
            PathsConfig.AppendLauncherLog($"Redirected Cecil ReadModule: '{fileName}' -> '{internalCandidate}'");
            fileName = internalCandidate;
        }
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

    // --- SMAPI 4.5.2 Mobile Reflection Hooks ---
    public void ReportStartupProgress(string message, int severity, bool ready)
    {
        _startupOverlay?.Report(message, severity, ready);
        if (ready) _memoryOverlay?.Attach();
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
            builder.SetTitle("存储空间不足");
            builder.SetMessage("设备剩余空间不足，无法保存星露谷存档，请清理空间后重试。");
            builder.SetPositiveButton("确定", (_, _) => { });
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
        if (_droitongActive && receiver != null && receiver.GetType().Name.Contains("ScreenReceiver", StringComparison.Ordinal))
        {
            var wrapped = new SafeScreenReceiver(receiver);
            _safeReceivers[receiver] = wrapped;
            return base.RegisterReceiver(wrapped, filter);
        }
        return base.RegisterReceiver(receiver, filter);
    }

    public override void UnregisterReceiver(BroadcastReceiver? receiver)
    {
        if (receiver == null) return;
        try
        {
            if (_safeReceivers.Remove(receiver, out var wrapped))
            {
                base.UnregisterReceiver(wrapped);
                return;
            }
            base.UnregisterReceiver(receiver);
        }
        catch (Java.Lang.IllegalArgumentException ex)
        {
            // ColorOS / OplusScrollToTopManager$ unregister crash guard
            string name = receiver.Class?.Name ?? string.Empty;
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
        if (_settings.EnableGameThreadOrientation)
            GameThreadOrientation.Resume(this);
        DispatchGameLifecycle(resume: true);
        RequestedOrientation = ScreenOrientation.SensorLandscape;
        SetImmersive();
    }

    protected override void OnPause()
    {
        GameThreadOrientation.Pause();
        DispatchGameLifecycle(resume: false);
        base.OnPause();
    }

    public override void OnConfigurationChanged(Configuration newConfig)
    {
        base.OnConfigurationChanged(newConfig);
        GameThreadOrientation.MarkDirty();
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
            MemoryMonitorOverlay.TrimMemory();
    }

    protected override void OnDestroy()
    {
        _memoryOverlay?.Stop();
        _startupOverlay?.Dismiss();
        GameThreadOrientation.Pause();
        base.OnDestroy();
        // Cleanly exit isolated :game process so memory is returned 100% to Android
        Android.OS.Process.KillProcess(Android.OS.Process.MyPid());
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
                game1Type?.GetMethod("OnAppResume", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic)?.Invoke(game1, null);
            }
            else
            {
                game1Type?.GetMethod("OnAppPause", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic)?.Invoke(game1, null);
                game1Type?.GetMethod("emergencyBackup", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)?.Invoke(null, null);
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Game lifecycle dispatch error: {ex.Message}");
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
            builder.SetPositiveButton("返回启动器", (_, _) => Finish());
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
        public override System.Text.Encoding Encoding => System.Text.Encoding.UTF8;
        public override void WriteLine(string? value)
        {
            if (string.IsNullOrWhiteSpace(value)) return;
            Android.Util.Log.Info("ReSDW-Console", value);
            if (value.Contains("Exception", StringComparison.OrdinalIgnoreCase) ||
                value.Contains("Error", StringComparison.OrdinalIgnoreCase) ||
                value.Contains("Android", StringComparison.OrdinalIgnoreCase))
            {
                PathsConfig.AppendLauncherLog("[Console] " + value);
            }
        }
        public override void WriteLine(object? value) => WriteLine(value?.ToString());
    }
}
