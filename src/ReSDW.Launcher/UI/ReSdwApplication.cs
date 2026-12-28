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
using ReSDW.Launcher.UI.Rpc;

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
        try
        {
            SmapiCoreManager.RecoverPendingUpdateIfNeeded();
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"SMAPI update recovery failed: {ex}");
        }
        PathsConfig.EnsureCoreDirectories();
        SystemRpcHandler.StartStartupPrewarm();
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
                host.CompleteRpc(id, ok: true, resJson, "", "");
            }
            catch (Exception ex)
            {
                if (!method.StartsWith("coop.", StringComparison.Ordinal))
                    PathsConfig.AppendLauncherLog($"Flutter RPC [{method}] failed: {ex}");
                string code = RpcException.MapErrorCode(ex);
                host.CompleteRpc(id, ok: false, "null", ex.Message, code);
            }
        });
    }

    [Export("resdwImportUri")]
    public void ResdwImportUri(string uriOrJsonArray, string importKind)
    {
        if (string.IsNullOrWhiteSpace(uriOrJsonArray)) return;
        var uris = new List<Android.Net.Uri>();
        string trimmed = uriOrJsonArray.Trim();
        if (trimmed.StartsWith("["))
        {
            try
            {
                var arr = JArray.Parse(trimmed);
                foreach (var tok in arr)
                {
                    var u = Android.Net.Uri.Parse(tok.ToString());
                    if (u != null) uris.Add(u);
                }
            }
            catch { }
        }
        else
        {
            var u = Android.Net.Uri.Parse(trimmed);
            if (u != null) uris.Add(u);
        }
        if (uris.Count > 0)
            _dispatcher?.ImportFromContentUris(uris, importKind);
    }

    [Export("resdwOnHostResumed")]
    public void ResdwOnHostResumed()
    {
        SystemRpcHandler.InvalidateStartupPrewarm();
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
                _completeRpcMethod = cls.GetMethod("completeRpc", strCls, boolCls, strCls, strCls, strCls);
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
                if (requestCode == AndroidPlatformBridge.RequestPickDownloadDir)
                {
                    var treeIntent = new Intent(Intent.ActionOpenDocumentTree);
                    treeIntent.AddFlags(
                        ActivityFlags.GrantReadUriPermission
                        | ActivityFlags.GrantWriteUriPermission
                        | ActivityFlags.GrantPersistableUriPermission
                        | ActivityFlags.GrantPrefixUriPermission);
                    _activity.StartActivityForResult(treeIntent, requestCode);
                    return;
                }

                var intent = new Intent(Intent.ActionOpenDocument);
                intent.AddCategory(Intent.CategoryOpenable);
                intent.SetType("*/*");
                if (requestCode == AndroidPlatformBridge.RequestPickModProfile)
                {
                    intent.PutExtra(Intent.ExtraMimeTypes, new[] { "application/json", "text/plain", "application/zip", "application/vnd.rar", "application/x-rar-compressed", "application/octet-stream" });
                }
                else
                {
                    intent.PutExtra(Intent.ExtraMimeTypes, new[] { "application/zip", "application/x-7z-compressed", "application/vnd.rar", "application/x-rar-compressed", "application/rar", "image/png", "application/json", "application/octet-stream" });
                }
                if (requestCode != AndroidPlatformBridge.RequestPickSmapiArchive &&
                    requestCode != AndroidPlatformBridge.RequestPickModProfile)
                {
                    intent.PutExtra(Intent.ExtraAllowMultiple, true);
                }
                _activity.StartActivityForResult(intent, requestCode);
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

        public void CompleteRpc(string id, bool ok, string dataJson, string error, string errorCode)
        {
            try
            {
                _completeRpcMethod?.Invoke(
                    _activity,
                    new Java.Lang.String(id),
                    Java.Lang.Boolean.ValueOf(ok),
                    new Java.Lang.String(dataJson ?? "null"),
                    new Java.Lang.String(error ?? ""),
                    new Java.Lang.String(errorCode ?? ""));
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
