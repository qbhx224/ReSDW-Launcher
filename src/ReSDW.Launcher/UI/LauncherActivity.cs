using Android.App;
using Android.Content;
using Android.OS;
using Android.Views;
using Android.Webkit;
using Android.Widget;
using AndroidX.AppCompat.App;
using AndroidX.Core.View;
using AndroidX.WebKit;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Main UI process Activity: hosts the offline Vite/React/Tailwind Web UI via WebViewAssetLoader
/// (https://appassets.androidplatform.net/assets/web/index.html) and bridges RPC calls to C#/Rust services.
/// </summary>
[Activity(
    Name = "com.resdw.launcher.LauncherActivity",
    MainLauncher = false,
    Exported = false,
    LaunchMode = Android.Content.PM.LaunchMode.SingleTop,
    Theme = "@style/AppTheme",
    WindowSoftInputMode = Android.Views.SoftInput.AdjustResize,
    ConfigurationChanges = Android.Content.PM.ConfigChanges.Orientation | Android.Content.PM.ConfigChanges.ScreenSize |
                           Android.Content.PM.ConfigChanges.SmallestScreenSize | Android.Content.PM.ConfigChanges.KeyboardHidden |
                           Android.Content.PM.ConfigChanges.UiMode)]
public class LauncherActivity : AppCompatActivity
{
    public const int RequestPickModArchive = 4001;
    public const int RequestPickSaveArchive = 4002;
    public const int RequestPickModFixArchive = 4003;

    private WebView? _webView;
    private JsBridge? _bridge;
    private FrameLayout? _rootLayout;

    protected override void OnCreate(Bundle? savedInstanceState)
    {
        DiagnosticsService.InstallCrashHandlers("ui");
        base.OnCreate(savedInstanceState);

        PathsConfig.EnsureCoreDirectories();

        _webView = new WebView(this);
        _webView.SetBackgroundColor(Android.Graphics.Color.Transparent);
        var ws = _webView.Settings;
        ws.JavaScriptEnabled = true;
        ws.DomStorageEnabled = true;
        ws.AllowFileAccess = false;
        ws.AllowContentAccess = false;
        ws.MixedContentMode = MixedContentHandling.NeverAllow;
        ws.SetSupportZoom(false);

        var assetLoader = new WebViewAssetLoader.Builder()
            .AddPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
            .Build();

        _webView.SetWebViewClient(new LocalAssetWebViewClient(assetLoader));
        _bridge = new JsBridge(this, _webView);
        _webView.AddJavascriptInterface(_bridge, "ReSDWBridge");

        _rootLayout = new FrameLayout(this);
        bool initDark = DynamicColorExtractor.IsSystemDarkMode(this);
        ApplySystemBarStyle(initDark, initDark ? "#121411" : "#F7F4EC");
        _rootLayout.AddView(_webView, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.MatchParent));
        ViewCompat.SetOnApplyWindowInsetsListener(_rootLayout, new EdgeToEdgeInsetListener());
        SetContentView(_rootLayout);
        _webView.LoadUrl("https://appassets.androidplatform.net/assets/web/index.html");

        HandleExternalImportIntent(Intent);
    }

    public void ApplySystemBarStyle(bool isDark, string backgroundHex)
    {
        RunOnUiThread(() =>
        {
            try
            {
                var bg = Android.Graphics.Color.ParseColor(backgroundHex);
                _rootLayout?.SetBackgroundColor(bg);
                if (Window != null)
                {
                    Window.SetStatusBarColor(bg);
                    Window.SetNavigationBarColor(bg);
                    var controller = WindowCompat.GetInsetsController(Window, Window.DecorView);
                    if (controller != null)
                    {
                        controller.AppearanceLightStatusBars = !isDark;
                        controller.AppearanceLightNavigationBars = !isDark;
                    }
                }
            }
            catch { }
        });
    }

    public void PerformHaptic(string kind)
    {
        RunOnUiThread(() =>
        {
            try
            {
                var feedback = kind == "confirm"
                    ? FeedbackConstants.ContextClick
                    : FeedbackConstants.ClockTick;
                _webView?.PerformHapticFeedback(feedback, FeedbackFlags.IgnoreGlobalSetting);
            }
            catch { }
        });
    }

    public override void OnConfigurationChanged(Android.Content.Res.Configuration newConfig)
    {
        base.OnConfigurationChanged(newConfig);
        _bridge?.EmitSystemThemeChanged();
    }

    protected override void OnNewIntent(Intent? intent)
    {
        base.OnNewIntent(intent);
        HandleExternalImportIntent(intent);
    }

    protected override void OnResume()
    {
        base.OnResume();
        _bridge?.EmitEvent("refresh", "{}");
    }

    public void StartSafPicker(int requestCode)
    {
        RunOnUiThread(() =>
        {
            var intent = new Intent(Intent.ActionOpenDocument);
            intent.AddCategory(Intent.CategoryOpenable);
            intent.SetType("*/*");
            intent.PutExtra(Intent.ExtraMimeTypes, new[] { "application/zip", "application/x-7z-compressed", "application/octet-stream" });
            StartActivityForResult(intent, requestCode);
        });
    }

    public void RequestAllFilesPermission()
    {
        RunOnUiThread(() =>
        {
            if (Build.VERSION.SdkInt < BuildVersionCodes.R) return;
            try
            {
                var uri = Android.Net.Uri.Parse($"package:{PackageName}");
                var intent = new Intent(Android.Provider.Settings.ActionManageAppAllFilesAccessPermission, uri);
                StartActivity(intent);
            }
            catch
            {
                var fallback = new Intent(Android.Provider.Settings.ActionManageAllFilesAccessPermission);
                StartActivity(fallback);
            }
        });
    }

    protected override void OnActivityResult(int requestCode, Result resultCode, Intent? data)
    {
        base.OnActivityResult(requestCode, resultCode, data);
        if (resultCode != Result.Ok || data?.Data == null) return;

        var uri = data.Data;
        if (requestCode == RequestPickModArchive)
        {
            _bridge?.ImportFromContentUri(uri, importKind: "mod");
        }
        else if (requestCode == RequestPickSaveArchive)
        {
            _bridge?.ImportFromContentUri(uri, importKind: "save");
        }
        else if (requestCode == RequestPickModFixArchive)
        {
            _bridge?.ImportFromContentUri(uri, importKind: "modfix");
        }
    }

    private void HandleExternalImportIntent(Intent? intent)
    {
        string? sharedUriStr = intent?.GetStringExtra("shared_archive_uri");
        if (string.IsNullOrEmpty(sharedUriStr)) return;
        intent?.RemoveExtra("shared_archive_uri");
        var uri = Android.Net.Uri.Parse(sharedUriStr);
        if (uri != null)
        {
            _bridge?.ImportFromContentUri(uri, importKind: "mod");
        }
    }

    public override void OnBackPressed()
    {
        if (_webView != null && _webView.CanGoBack())
        {
            _webView.GoBack();
            return;
        }
        base.OnBackPressed();
    }

    protected override void OnDestroy()
    {
        _webView?.RemoveJavascriptInterface("ReSDWBridge");
        _webView?.Destroy();
        _webView = null;
        base.OnDestroy();
    }

    private sealed class LocalAssetWebViewClient : WebViewClient
    {
        private readonly WebViewAssetLoader _loader;
        public LocalAssetWebViewClient(WebViewAssetLoader loader) => _loader = loader;

        public override WebResourceResponse? ShouldInterceptRequest(WebView? view, IWebResourceRequest? request)
        {
            if (request?.Url != null)
                return _loader.ShouldInterceptRequest(request.Url);
            return base.ShouldInterceptRequest(view, request);
        }

        public override bool ShouldOverrideUrlLoading(WebView? view, IWebResourceRequest? request)
        {
            string? host = request?.Url?.Host;
            return !string.Equals(host, "appassets.androidplatform.net", StringComparison.OrdinalIgnoreCase);
        }
    }

    private sealed class EdgeToEdgeInsetListener : Java.Lang.Object, IOnApplyWindowInsetsListener
    {
        public WindowInsetsCompat OnApplyWindowInsets(View v, WindowInsetsCompat insets)
        {
            var bars = insets.GetInsets(WindowInsetsCompat.Type.SystemBars());
            v.SetPadding(bars.Left, bars.Top, bars.Right, bars.Bottom);
            return WindowInsetsCompat.Consumed;
        }
    }
}
