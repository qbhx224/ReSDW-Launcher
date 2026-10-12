using Android.App;
using Android.Content;
using Android.OS;
using Android.Runtime;
using Android.Views;
using AndroidX.Core.View;
using Java.Interop;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Custom Application class bridging Java's FlutterLauncherActivity directly to our C# RpcDispatcher
/// via lightweight Java [Export] methods — zero C# Flutter binding project required!
/// </summary>
[Application]
public sealed class ReSdwApplication : Application
{
    private FlutterHostAdapter? _flutterHost;
    private RpcDispatcher? _dispatcher;

    public ReSdwApplication(IntPtr handle, JniHandleOwnership ownership) : base(handle, ownership)
    {
    }

    public override void OnCreate()
    {
        base.OnCreate();
        // Keep isolated :game process 100% pure
        string? proc = Build.VERSION.SdkInt >= BuildVersionCodes.P ? ProcessName : null;
        if (!string.IsNullOrEmpty(proc) && proc.EndsWith(":game", StringComparison.Ordinal))
            return;

        DiagnosticsService.InstallCrashHandlers("ui");
        PathsConfig.EnsureCoreDirectories();
    }

    [Export("resdwAttachFlutterHost")]
    public void ResdwAttachFlutterHost(Activity activity)
    {
        _flutterHost = new FlutterHostAdapter(activity);
        _dispatcher = new RpcDispatcher(_flutterHost);
        PathsConfig.AppendLauncherLog("Attached FlutterLauncherActivity to C# RpcDispatcher");
    }

    [Export("resdwInvoke")]
    public void ResdwInvoke(string id, string method, string payloadJson)
    {
        var dispatcher = _dispatcher;
        var host = _flutterHost;
        if (dispatcher == null || host == null) return;

        _ = Task.Run(async () =>
        {
            try
            {
                var payload = string.IsNullOrWhiteSpace(payloadJson) ? new JObject() : JObject.Parse(payloadJson);
                object? result = await dispatcher.DispatchAsync(method, payload);
                string resJson = JsonConvert.SerializeObject(result);
                host.CompleteRpc(id, ok: true, resJson, null);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Flutter RPC [{method}] failed: {ex}");
                host.CompleteRpc(id, ok: false, "null", ex.Message);
            }
        });
    }

    [Export("resdwImportUri")]
    public void ResdwImportUri(string uriString, string importKind)
    {
        if (string.IsNullOrEmpty(uriString)) return;
        var uri = Android.Net.Uri.Parse(uriString);
        if (uri != null)
            _dispatcher?.ImportFromContentUri(uri, importKind);
    }

    [Export("resdwOnHostResumed")]
    public void ResdwOnHostResumed()
    {
        _flutterHost?.EmitEvent("refresh", "{}");
    }

    [Export("resdwOnConfigChanged")]
    public void ResdwOnConfigChanged()
    {
        _dispatcher?.EmitSystemThemeChanged();
    }

    private sealed class FlutterHostAdapter : ILauncherUiHost
    {
        private readonly Activity _activity;
        private readonly Java.Lang.Reflect.Method? _completeRpcMethod;
        private readonly Java.Lang.Reflect.Method? _emitEventMethod;

        public FlutterHostAdapter(Activity activity)
        {
            _activity = activity;
            var cls = activity.Class;
            var strCls = Java.Lang.Class.FromType(typeof(Java.Lang.String));
            var boolCls = Java.Lang.Boolean.Type!;
            try
            {
                _completeRpcMethod = cls.GetMethod("completeRpc", strCls, boolCls, strCls, strCls);
                _emitEventMethod = cls.GetMethod("emitEvent", strCls, strCls);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"FlutterHostAdapter reflection warning: {ex.Message}");
            }
        }

        public Activity HostActivity => _activity;

        public void StartSafPicker(int requestCode)
        {
            _activity.RunOnUiThread(() =>
            {
                var intent = new Intent(Intent.ActionOpenDocument);
                intent.AddCategory(Intent.CategoryOpenable);
                intent.SetType("*/*");
                intent.PutExtra(Intent.ExtraMimeTypes, new[] { "application/zip", "application/x-7z-compressed", "application/octet-stream" });
                _activity.StartActivityForResult(intent, requestCode);
            });
        }

        public void RequestAllFilesPermission()
        {
            _activity.RunOnUiThread(() =>
            {
                if (Build.VERSION.SdkInt < BuildVersionCodes.R) return;
                try
                {
                    var uri = Android.Net.Uri.Parse($"package:{_activity.PackageName}");
                    var intent = new Intent(Android.Provider.Settings.ActionManageAppAllFilesAccessPermission, uri);
                    _activity.StartActivity(intent);
                }
                catch
                {
                    var fallback = new Intent(Android.Provider.Settings.ActionManageAllFilesAccessPermission);
                    _activity.StartActivity(fallback);
                }
            });
        }

        public void ApplySystemBarStyle(bool isDark, string backgroundHex)
        {
            _activity.RunOnUiThread(() =>
            {
                try
                {
                    var window = _activity.Window;
                    if (window == null) return;
                    WindowCompat.SetDecorFitsSystemWindows(window, false);
                    window.SetStatusBarColor(Android.Graphics.Color.Transparent);
                    window.SetNavigationBarColor(Android.Graphics.Color.Transparent);
                    if (Build.VERSION.SdkInt >= BuildVersionCodes.Q)
                    {
                        window.NavigationBarContrastEnforced = false;
                        window.StatusBarContrastEnforced = false;
                    }
                    var controller = WindowCompat.GetInsetsController(window, window.DecorView);
                    if (controller != null)
                    {
                        controller.AppearanceLightStatusBars = !isDark;
                        controller.AppearanceLightNavigationBars = !isDark;
                    }
                }
                catch { }
            });
        }

        public void PerformHaptic(string kind)
        {
            _activity.RunOnUiThread(() =>
            {
                try
                {
                    var feedback = kind == "confirm" ? FeedbackConstants.ContextClick : FeedbackConstants.ClockTick;
                    _activity.Window?.DecorView?.PerformHapticFeedback(feedback, FeedbackFlags.IgnoreGlobalSetting);
                }
                catch { }
            });
        }

        public void CompleteRpc(string id, bool ok, string dataJson, string? error)
        {
            try
            {
                _completeRpcMethod?.Invoke(
                    _activity,
                    new Java.Lang.String(id),
                    Java.Lang.Boolean.ValueOf(ok),
                    new Java.Lang.String(dataJson ?? "null"),
                    error != null ? new Java.Lang.String(error) : null);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"CompleteRpc invoke failed: {ex.Message}");
            }
        }

        public void EmitEvent(string eventName, string payloadJson)
        {
            try
            {
                _emitEventMethod?.Invoke(
                    _activity,
                    new Java.Lang.String(eventName),
                    new Java.Lang.String(payloadJson ?? "{}"));
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"EmitEvent invoke failed: {ex.Message}");
            }
        }
    }
}
