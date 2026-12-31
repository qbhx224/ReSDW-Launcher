using System.Net;
using Android.Animation;
using Android.App;
using Android.Content;
using Android.Content.PM;
using Android.Content.Res;
using Android.Graphics;
using Android.Graphics.Drawables;
using Android.OS;
using Android.Text;
using Android.Util;
using Android.Views;
using Android.Webkit;
using Android.Widget;
using Java.Interop;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;
using ReSDW.Launcher.Services;
using Orientation = Android.Widget.Orientation;
using Path = System.IO.Path;
using Environment = System.Environment;
using AtomicFile = ReSDW.Launcher.Core.AtomicFile;
using GraphicsPath = Android.Graphics.Path;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Built-in lightweight WebView mod browser styled with ReSDW Launcher's active Material 3
/// ColorScheme, custom rounded vector icons, and MD3 rounded-card dialogs.
/// Keeps cookies for Nexus / GitHub login, intercepts archive downloads (.zip/.7z/.rar),
/// and hands downloaded files directly into ArchiveImportService.ImportSmart.
/// </summary>
[Activity(
    Name = "org.qbhx.resdwlauncher.ModBrowserActivity",
    Exported = false,
    HardwareAccelerated = true,
    ConfigurationChanges = ConfigChanges.Orientation | ConfigChanges.ScreenSize | ConfigChanges.SmallestScreenSize | ConfigChanges.KeyboardHidden | ConfigChanges.UiMode,
    WindowSoftInputMode = SoftInput.AdjustResize)]
public sealed class ModBrowserActivity : Activity
{
    public const string ExtraUrl = "mod_browser_url";
    public const string ExtraTitle = "mod_browser_title";
    public const string ExtraThemeJson = "mod_browser_theme_json";
    public const string DefaultNexusUrl = "https://www.nexusmods.com/stardewvalley/mods/";

    private static readonly string[] ArchiveExtensions = [".zip", ".7z", ".rar", ".png"];

    private sealed record BrowserTheme(
        bool IsDark,
        Color Surface,
        Color SurfaceContainerLow,
        Color SurfaceContainerHigh,
        Color Primary,
        Color OnPrimary,
        Color PrimaryContainer,
        Color OnPrimaryContainer,
        Color OnSurface,
        Color OnSurfaceVariant,
        Color OutlineVariant);

    private WebView? _webView;
    private TextView? _titleText;
    private TextView? _hostText;
    private ProgressBar? _pageProgress;
    private ImageButton? _backBtn;
    private ImageButton? _translateBtn;
    private TextView? _downloadBadge;
    private FrameLayout? _errorOverlay;
    private TextView? _errorDetailText;
    private Dialog? _activeDialog;
    private string _lastRequestedUrl = DefaultNexusUrl;
    private BrowserTheme _theme = null!;
    private bool _translateEnabled;
    private bool _translateInjectedForPage;
    private bool _translatePendingFirstBatch;
    private int _translateSessionId;
    private string _currentHost = "";
    private ObjectAnimator? _translatePulseAnim;
    private CancellationTokenSource? _translateCts;
    private readonly SemaphoreSlim _translateBatchGate = new(2, 2);

    protected override void OnCreate(Bundle? savedInstanceState)
    {
        base.OnCreate(savedInstanceState);

        bool systemDark = (Resources?.Configuration?.UiMode & UiMode.NightMask) == UiMode.NightYes;
        _theme = ResolveTheme(Intent?.GetStringExtra(ExtraThemeJson), systemDark);

        string initialUrl = Intent?.GetStringExtra(ExtraUrl)?.Trim() ?? "";
        if (!IsAllowedHttpUrl(initialUrl))
            initialUrl = DefaultNexusUrl;
        string initialTitle = Intent?.GetStringExtra(ExtraTitle)?.Trim() ?? "";

        BuildLayout(initialTitle, initialUrl);
        ApplySystemBarStyle();
        ConfigureWebView();
        ModDownloadService.ActiveCountChanged += OnActiveDownloadCountChanged;
        UpdateDownloadBadge(ModDownloadService.GetActiveCount());
        _lastRequestedUrl = initialUrl;
        _webView!.LoadUrl(initialUrl);
    }

    private void ApplySystemBarStyle()
    {
        if (Window == null) return;
        try
        {
            Window.SetStatusBarColor(_theme.Surface);
            Window.SetNavigationBarColor(_theme.Surface);
            if (Build.VERSION.SdkInt >= BuildVersionCodes.R)
            {
                _ = Window.DecorView;
                var controller = Window.InsetsController;
                if (controller != null)
                {
                    int flags = _theme.IsDark ? 0 : (int)(WindowInsetsControllerAppearance.LightStatusBars | WindowInsetsControllerAppearance.LightNavigationBars);
                    controller.SetSystemBarsAppearance(
                        flags,
                        (int)(WindowInsetsControllerAppearance.LightStatusBars | WindowInsetsControllerAppearance.LightNavigationBars));
                }
            }
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"ModBrowser ApplySystemBarStyle skipped: {ex.Message}");
        }
    }

    protected override void OnPause()
    {
        base.OnPause();
        try { CookieManager.Instance?.Flush(); } catch { }
    }

    protected override void OnDestroy()
    {
        ModDownloadService.ActiveCountChanged -= OnActiveDownloadCountChanged;
        StopTranslatePulse();
        CancelActiveTranslation();
        DismissActiveDialog();

        if (_webView != null)
        {
            try
            {
                _webView.StopLoading();
                _webView.SetWebViewClient(null!);
                _webView.SetWebChromeClient(null);
                _webView.SetDownloadListener(null);
                (_webView.Parent as ViewGroup)?.RemoveView(_webView);
                _webView.Destroy();
            }
            catch { }
            _webView = null;
        }
        base.OnDestroy();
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

    private void BuildLayout(string initialTitle, string initialUrl)
    {
        var root = new LinearLayout(this) { Orientation = Orientation.Vertical };
        root.SetBackgroundColor(_theme.Surface);

        // MD3 Top Bar: compact Close + spacious URL/Nexus-ID pill + Reload
        var toolbar = new LinearLayout(this) { Orientation = Orientation.Horizontal };
        toolbar.SetBackgroundColor(_theme.Surface);
        toolbar.SetGravity(GravityFlags.CenterVertical);
        toolbar.SetPadding(Dp(12), Dp(8), Dp(12), Dp(8));

        var closeBtn = CreateTonalIconButton(VectorIconKind.Close, HostStrings.Get("browser.close"), () => Finish());
        toolbar.AddView(closeBtn, MakeToolbarIconParams(rightMarginDp: 8));

        // Center MD3 pill capsule (tap to jump by Nexus ID or URL; long-press to copy current URL)
        var pill = new LinearLayout(this)
        {
            Orientation = Orientation.Vertical,
            Clickable = true,
            Focusable = true,
            Background = CreatePillRipple(_theme.SurfaceContainerLow, _theme.OutlineVariant, Dp(20), Dp(1))
        };
        pill.SetPadding(Dp(14), Dp(6), Dp(14), Dp(6));
        pill.Click += (_, _) => ShowQuickJumpDialog();
        pill.LongClick += (_, e) =>
        {
            CopyCurrentUrl();
            e.Handled = true;
        };

        _titleText = new TextView(this)
        {
            Text = string.IsNullOrEmpty(initialTitle) ? HostStrings.Get("browser.title") : initialTitle,
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Normal),
            Ellipsize = TextUtils.TruncateAt.End
        };
        _titleText.SetSingleLine(true);
        _titleText.SetTextSize(ComplexUnitType.Sp, 13.5f);
        _titleText.SetTextColor(_theme.OnSurface);
        pill.AddView(_titleText);

        _currentHost = ExtractHost(initialUrl);
        _hostText = new TextView(this)
        {
            Text = _currentHost,
            Ellipsize = TextUtils.TruncateAt.End
        };
        _hostText.SetSingleLine(true);
        _hostText.SetTextSize(ComplexUnitType.Sp, 10.5f);
        _hostText.SetTextColor(_theme.OnSurfaceVariant);
        pill.AddView(_hostText);

        var pillLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WrapContent, 1f)
        {
            RightMargin = Dp(8)
        };
        toolbar.AddView(pill, pillLp);

        var reloadBtn = CreateTonalIconButton(VectorIconKind.Reload, HostStrings.Get("browser.reload"), RetryCurrentPage);
        toolbar.AddView(reloadBtn, MakeToolbarIconParams(rightMarginDp: 0));

        root.AddView(toolbar, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));

        // Slim MD3 progress indicator
        _pageProgress = CreateMd3ProgressBar();
        _pageProgress.Visibility = ViewStates.Gone;
        root.AddView(_pageProgress, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Dp(2.5f)));

        var divider = new View(this);
        divider.SetBackgroundColor(WithAlpha(_theme.OutlineVariant, 95));
        root.AddView(divider, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Math.Max(1, Dp(0.6f))));

        // WebView + MD3 network error overlay
        var contentHost = new FrameLayout(this);
        _webView = new WebView(this);
        _webView.SetBackgroundColor(_theme.Surface);
        contentHost.AddView(_webView, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.MatchParent));

        _errorOverlay = BuildErrorOverlay();
        _errorOverlay.Visibility = ViewStates.Gone;
        contentHost.AddView(_errorOverlay, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.MatchParent));

        root.AddView(contentHost, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, 0, 1f));

        // Bottom Navigation / Action Bar (thumb-friendly one-handed controls)
        var bottomDivider = new View(this);
        bottomDivider.SetBackgroundColor(WithAlpha(_theme.OutlineVariant, 95));
        root.AddView(bottomDivider, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Math.Max(1, Dp(0.6f))));

        var bottomBar = new LinearLayout(this) { Orientation = Orientation.Horizontal };
        bottomBar.SetBackgroundColor(_theme.Surface);
        bottomBar.SetGravity(GravityFlags.CenterVertical);
        bottomBar.SetPadding(Dp(8), Dp(6), Dp(8), Dp(6));

        _backBtn = CreateBottomBarIconButton(VectorIconKind.Back, HostStrings.Get("browser.back"), () =>
        {
            if (_webView?.CanGoBack() == true) _webView.GoBack();
        });
        _backBtn.Alpha = 0.35f;
        bottomBar.AddView(WrapBottomBarCell(_backBtn), MakeBottomCellParams());

        var jumpBtn = CreateBottomBarIconButton(VectorIconKind.Search, HostStrings.Get("browser.jumpTitle"), ShowQuickJumpDialog);
        bottomBar.AddView(WrapBottomBarCell(jumpBtn), MakeBottomCellParams());

        var homeBtn = CreateBottomBarIconButton(VectorIconKind.Home, "Nexus Mods", () =>
        {
            HideLoadError();
            _lastRequestedUrl = DefaultNexusUrl;
            _webView?.LoadUrl(DefaultNexusUrl);
        });
        bottomBar.AddView(WrapBottomBarCell(homeBtn), MakeBottomCellParams());

        var downloadsBtn = CreateBottomBarIconButton(VectorIconKind.Download, HostStrings.Get("download.openList"), () =>
        {
            var intent = new Intent();
            intent.SetClassName(this, "org.qbhx.resdwlauncher.ModDownloadsActivity");
            StartActivity(intent);
        });
        var downloadsCell = WrapBottomBarCell(downloadsBtn);
        _downloadBadge = new TextView(this)
        {
            Gravity = GravityFlags.Center,
            Visibility = ViewStates.Gone,
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Bold)
        };
        _downloadBadge.SetSingleLine(true);
        _downloadBadge.SetTextSize(ComplexUnitType.Sp, 10f);
        _downloadBadge.SetTextColor(_theme.OnPrimary);
        _downloadBadge.SetPadding(Dp(4), 0, Dp(4), 0);
        var badgeBg = new GradientDrawable();
        badgeBg.SetColor(_theme.Primary);
        badgeBg.SetCornerRadius(DpF(9));
        _downloadBadge.Background = badgeBg;
        var badgeLp = new FrameLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, Dp(16), GravityFlags.Center)
        {
            LeftMargin = Dp(12),
            BottomMargin = Dp(11)
        };
        _downloadBadge.SetMinWidth(Dp(16));
        downloadsCell.AddView(_downloadBadge, badgeLp);
        bottomBar.AddView(downloadsCell, MakeBottomCellParams());

        if (HostLocale.Current == HostLanguage.ZhHans)
        {
            _translateBtn = CreateBottomBarIconButton(VectorIconKind.Translate, HostStrings.Get("browser.translate"), TogglePageTranslation);
            bottomBar.AddView(WrapBottomBarCell(_translateBtn), MakeBottomCellParams());
        }

        root.AddView(bottomBar, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));

        root.SetFitsSystemWindows(true);
        SetContentView(root);
    }

    private FrameLayout BuildErrorOverlay()
    {
        var overlay = new FrameLayout(this);
        overlay.SetBackgroundColor(_theme.Surface);
        overlay.SetPadding(Dp(24), Dp(24), Dp(24), Dp(24));

        var card = new LinearLayout(this) { Orientation = Orientation.Vertical };
        card.SetGravity(GravityFlags.CenterHorizontal);
        card.SetPadding(Dp(24), Dp(26), Dp(24), Dp(22));
        var cardBg = new GradientDrawable();
        cardBg.SetColor(_theme.SurfaceContainerLow);
        cardBg.SetCornerRadius(DpF(26));
        cardBg.SetStroke(Dp(1), WithAlpha(_theme.OutlineVariant, 120));
        card.Background = cardBg;

        var badge = new FrameLayout(this);
        var badgeBg = new GradientDrawable();
        badgeBg.SetColor(_theme.PrimaryContainer);
        badgeBg.SetCornerRadius(DpF(16));
        badge.Background = badgeBg;
        var badgeIcon = new ImageView(this);
        badgeIcon.SetImageDrawable(new VectorIconDrawable(VectorIconKind.Alert, _theme.OnPrimaryContainer, DpF(2f)));
        badge.AddView(badgeIcon, new FrameLayout.LayoutParams(Dp(24), Dp(24), GravityFlags.Center));
        card.AddView(badge, new LinearLayout.LayoutParams(Dp(48), Dp(48)) { BottomMargin = Dp(16) });

        var titleTv = new TextView(this)
        {
            Text = HostStrings.Get("browser.loadFailedTitle"),
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Bold),
            Gravity = GravityFlags.CenterHorizontal
        };
        titleTv.SetTextSize(ComplexUnitType.Sp, 17.5f);
        titleTv.SetTextColor(_theme.OnSurface);
        card.AddView(titleTv, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));

        var bodyTv = new TextView(this)
        {
            Text = HostStrings.Get("browser.loadFailedBody"),
            Gravity = GravityFlags.CenterHorizontal
        };
        bodyTv.SetTextSize(ComplexUnitType.Sp, 13.5f);
        bodyTv.SetTextColor(_theme.OnSurfaceVariant);
        bodyTv.SetLineSpacing(DpF(3.5f), 1.0f);
        card.AddView(bodyTv, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(10) });

        _errorDetailText = new TextView(this)
        {
            Gravity = GravityFlags.CenterHorizontal,
            Ellipsize = TextUtils.TruncateAt.End
        };
        _errorDetailText.SetSingleLine(true);
        _errorDetailText.SetTextSize(ComplexUnitType.Sp, 11.5f);
        _errorDetailText.SetTextColor(WithAlpha(_theme.OnSurfaceVariant, 170));
        card.AddView(_errorDetailText, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(8) });

        var actions = new LinearLayout(this) { Orientation = Orientation.Horizontal };
        actions.SetGravity(GravityFlags.Center);

        var backBtn = CreateMd3PillButton(HostStrings.Get("browser.returnLauncher"), isPrimary: false, () => Finish());
        actions.AddView(backBtn, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent) { RightMargin = Dp(10) });

        var retryBtn = CreateMd3PillButton(HostStrings.Get("browser.retry"), isPrimary: true, RetryCurrentPage);
        actions.AddView(retryBtn, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent));

        card.AddView(actions, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(20) });

        var cardLp = new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent, GravityFlags.Center);
        overlay.AddView(card, cardLp);
        return overlay;
    }

    private void ShowLoadError(string? failedUrl, string? reason)
    {
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing || _errorOverlay == null) return;
            if (!string.IsNullOrWhiteSpace(failedUrl) && IsAllowedHttpUrl(failedUrl))
                _lastRequestedUrl = failedUrl;
            if (_errorDetailText != null)
            {
                string host = ExtractHost(_lastRequestedUrl);
                _errorDetailText.Text = string.IsNullOrWhiteSpace(reason) ? host : $"{host} · {reason}";
            }
            _errorOverlay.Visibility = ViewStates.Visible;
        });
    }

    private void HideLoadError()
    {
        RunOnUiThread(() =>
        {
            if (_errorOverlay != null && !IsDestroyed)
                _errorOverlay.Visibility = ViewStates.Gone;
        });
    }

    private void RetryCurrentPage()
    {
        HideLoadError();
        string current = _webView?.Url?.Trim() ?? "";
        if (IsAllowedHttpUrl(current))
            _webView!.Reload();
        else
            _webView?.LoadUrl(_lastRequestedUrl);
    }

    private void ConfigureWebView()
    {
        var wv = _webView!;
        var settings = wv.Settings;
        settings.JavaScriptEnabled = true;
        settings.DomStorageEnabled = true;
        settings.DatabaseEnabled = true;
        settings.LoadWithOverviewMode = true;
        settings.UseWideViewPort = true;
        settings.SetSupportZoom(true);
        settings.BuiltInZoomControls = true;
        settings.DisplayZoomControls = false;
        settings.AllowFileAccess = false;
        settings.MixedContentMode = MixedContentHandling.CompatibilityMode;

        // Present as standard mobile Chrome (strip "; wv") so Nexus/GitHub/Cloudflare login works cleanly.
        string ua = settings.UserAgentString ?? "";
        if (ua.Contains("; wv", StringComparison.OrdinalIgnoreCase))
            settings.UserAgentString = ua.Replace("; wv", "", StringComparison.OrdinalIgnoreCase);

        var cm = CookieManager.Instance;
        if (cm != null)
        {
            cm.SetAcceptCookie(true);
            cm.SetAcceptThirdPartyCookies(wv, true);
        }

        wv.AddJavascriptInterface(new TranslateJsBridge(this), "ResdwTranslate");
        wv.SetWebViewClient(new ModBrowserClient(this));
        wv.SetWebChromeClient(new ModBrowserChromeClient(this));
        wv.SetDownloadListener(new ModDownloadListener(this));
    }

    private void ShowQuickJumpDialog()
    {
        var input = new EditText(this)
        {
            Hint = HostStrings.Get("browser.jumpHint"),
            InputType = InputTypes.ClassText | InputTypes.TextVariationUri
        };
        input.SetSingleLine(true);
        input.SetTextSize(ComplexUnitType.Sp, 14f);
        input.SetTextColor(_theme.OnSurface);
        input.SetHintTextColor(_theme.OnSurfaceVariant);
        input.SetPadding(Dp(14), Dp(12), Dp(14), Dp(12));
        var inputBg = new GradientDrawable();
        inputBg.SetColor(_theme.SurfaceContainerHigh);
        inputBg.SetCornerRadius(DpF(16));
        input.Background = inputBg;

        var dialog = CreateMd3Dialog(
            VectorIconKind.Search,
            HostStrings.Get("browser.jumpTitle"),
            null,
            input,
            cancelable: true,
            secondaryText: HostStrings.Get("browser.cancel"),
            onSecondary: null,
            primaryText: HostStrings.Get("browser.jumpGo"),
            onPrimary: () => TryJumpToInput(input.Text));
        dialog.Window?.SetSoftInputMode(SoftInput.StateVisible);
        dialog.Show();
        input.RequestFocus();
    }

    private void TryJumpToInput(string? raw)
    {
        string? target = ResolveJumpTarget(raw);
        if (target == null)
        {
            Toast.MakeText(this, HostStrings.Get("browser.jumpInvalid"), ToastLength.Short)?.Show();
            return;
        }
        HideLoadError();
        _lastRequestedUrl = target;
        _webView?.LoadUrl(target);
    }

    private static string? ResolveJumpTarget(string? raw)
    {
        string text = (raw ?? "").Trim();
        if (string.IsNullOrEmpty(text)) return null;

        // Pure numeric Nexus mod ID (also accept leading '#' e.g. "#1915")
        string idCandidate = text.StartsWith('#') ? text[1..].Trim() : text;
        if (idCandidate.Length > 0 && idCandidate.Length <= 8 && idCandidate.All(char.IsDigit) && int.TryParse(idCandidate, out int modId) && modId > 0)
            return $"https://www.nexusmods.com/stardewvalley/mods/{modId}?tab=files";

        if (!text.Contains("://", StringComparison.Ordinal) && text.Contains('.') && !text.Contains(' '))
            text = "https://" + text;

        return IsAllowedHttpUrl(text) ? text : null;
    }

    private void CopyCurrentUrl()
    {
        string url = _webView?.Url?.Trim() ?? "";
        if (!IsAllowedHttpUrl(url)) return;
        try
        {
            if (GetSystemService(ClipboardService) is Android.Content.ClipboardManager cm)
            {
                cm.PrimaryClip = ClipData.NewPlainText("URL", url);
                Toast.MakeText(this, HostStrings.Get("browser.urlCopied"), ToastLength.Short)?.Show();
            }
        }
        catch { }
    }

    private void CancelActiveTranslation()
    {
        _translateSessionId++;
        try { _translateCts?.Cancel(); } catch { }
        try { _translateCts?.Dispose(); } catch { }
        _translateCts = null;
    }

    private void OnPageNavigatedStart()
    {
        CancelActiveTranslation();
        _translateInjectedForPage = false;
        _translatePendingFirstBatch = _translateEnabled && HostLocale.Current == HostLanguage.ZhHans;
        RunOnUiThread(() =>
        {
            UpdateTranslateButtonVisual();
            RefreshHostSubtitle();
        });
    }

    private void OnPageNavigatedFinish()
    {
        if (!_translateEnabled || HostLocale.Current != HostLanguage.ZhHans)
            return;

        if (!_translateInjectedForPage)
        {
            _translateInjectedForPage = true;
            StartImmersiveTranslationOnCurrentPage();
        }
        else
        {
            RunOnUiThread(() =>
            {
                if (IsDestroyed || IsFinishing || _webView == null) return;
                _webView.EvaluateJavascript("if(window.__resdwTx&&window.__resdwTx.rescan){window.__resdwTx.rescan();}", null);
            });
        }

        // If the page has no English text to translate, clear the pulsing state gracefully after 2.5s.
        int sessionSnapshot = _translateSessionId;
        _ = Task.Run(async () =>
        {
            await Task.Delay(2500);
            if (sessionSnapshot == _translateSessionId && _translatePendingFirstBatch)
            {
                _translatePendingFirstBatch = false;
                RunOnUiThread(() =>
                {
                    UpdateTranslateButtonVisual();
                    RefreshHostSubtitle();
                });
            }
        });
    }

    private void RefreshHostSubtitle()
    {
        if (IsDestroyed || IsFinishing || _hostText == null) return;
        _hostText.Text = _translatePendingFirstBatch
            ? _currentHost + HostStrings.Get("browser.autoTranslatingSuffix")
            : _currentHost;
    }

    private void StartTranslatePulse()
    {
        if (_translateBtn == null || IsDestroyed || IsFinishing) return;
        if (_translatePulseAnim != null && _translatePulseAnim.IsRunning) return;
        StopTranslatePulse();
        _translatePulseAnim = ObjectAnimator.OfFloat(_translateBtn, "alpha", 1f, 0.42f);
        if (_translatePulseAnim != null)
        {
            _translatePulseAnim.SetDuration(650);
            _translatePulseAnim.RepeatMode = ValueAnimatorRepeatMode.Reverse;
            _translatePulseAnim.RepeatCount = ValueAnimator.Infinite;
            _translatePulseAnim.Start();
        }
    }

    private void StopTranslatePulse()
    {
        try
        {
            _translatePulseAnim?.Cancel();
            _translatePulseAnim?.Dispose();
        }
        catch { }
        _translatePulseAnim = null;
        if (_translateBtn != null && !IsDestroyed)
            _translateBtn.Alpha = 1f;
    }

    private void UpdateTranslateButtonVisual()
    {
        if (IsDestroyed || IsFinishing || _translateBtn == null) return;
        _translateBtn.Background = CreateCircleRipple(_translateEnabled ? _theme.PrimaryContainer : Color.Transparent);
        _translateBtn.SetImageDrawable(new VectorIconDrawable(
            VectorIconKind.Translate,
            _translateEnabled ? _theme.OnPrimaryContainer : _theme.OnSurface,
            DpF(1.9f)));
        if (_translateEnabled && _translatePendingFirstBatch)
            StartTranslatePulse();
        else
            StopTranslatePulse();
        _translateBtn.ContentDescription = _translateEnabled
            ? HostStrings.Get("browser.translateOriginal")
            : HostStrings.Get("browser.translate");
    }

    private void TogglePageTranslation()
    {
        if (_webView == null || IsDestroyed || IsFinishing) return;

        if (_translateEnabled)
        {
            _translateEnabled = false;
            _translateInjectedForPage = false;
            _translatePendingFirstBatch = false;
            CancelActiveTranslation();
            UpdateTranslateButtonVisual();
            RefreshHostSubtitle();
            _webView.EvaluateJavascript("if(window.__resdwTx){window.__resdwTx.stop();}", null);
            Toast.MakeText(this, HostStrings.Get("browser.translateRestored"), ToastLength.Short)?.Show();
            return;
        }

        _translateEnabled = true;
        _translateInjectedForPage = true;
        _translatePendingFirstBatch = true;
        UpdateTranslateButtonVisual();
        RefreshHostSubtitle();
        StartImmersiveTranslationOnCurrentPage();
    }

    private void StartImmersiveTranslationOnCurrentPage()
    {
        if (_webView == null || IsDestroyed || IsFinishing) return;
        CancelActiveTranslation();
        int session = _translateSessionId;
        _translateCts = new CancellationTokenSource();
        string primaryHex = $"#{_theme.Primary.R:X2}{_theme.Primary.G:X2}{_theme.Primary.B:X2}";
        string js = BuildImmersiveTranslateScript(session, primaryHex);
        RunOnUiThread(() =>
        {
            if (session != _translateSessionId || IsDestroyed || IsFinishing || _webView == null) return;
            _webView.EvaluateJavascript(js, null);
        });
    }

    /// <summary>
    /// Immersive Translate-style runtime:
    /// - Structured blocks (p/li/h1-h6/blockquote/td) and long bare text nodes (e.g. Nexus BBCode br-separated paragraphs):
    ///   appends a bilingual Chinese block directly after the original text.
    /// - Short UI controls (buttons/tabs/nav labels): replaces text inline to keep layout compact.
    /// - Uses IntersectionObserver (400px lookahead) and MutationObserver for seamless scroll and SPA tab translation.
    /// </summary>
    private static string BuildImmersiveTranslateScript(int session, string accentHex) => $$"""
        (function(){
          if(window.__resdwTx){
            window.__resdwTx.stop();
          }
          var styleId='resdw-tx-style';
          var existingStyle=document.getElementById(styleId);
          if(existingStyle&&existingStyle.parentNode) existingStyle.parentNode.removeChild(existingStyle);
          var st=document.createElement('style');
          st.id=styleId;
          st.textContent=
            '@keyframes resdwTxIn{from{opacity:0;transform:translateY(2px);}to{opacity:1;transform:translateY(0);} }'+
            '.resdw-tx-block{'+
              'display:block;'+
              'margin:6px 0 10px 0;'+
              'padding:6px 10px;'+
              'border-left:2.5px solid {{accentHex}};'+
              'border-radius:0 6px 6px 0;'+
              'background:rgba(127,127,127,0.09);'+
              'font-family:-apple-system,"MiSans","HarmonyOS Sans SC","PingFang SC","Noto Sans CJK SC",sans-serif;'+
              'font-size:0.93em;'+
              'font-style:normal;'+
              'font-weight:400;'+
              'line-height:1.65;'+
              'letter-spacing:0.01em;'+
              'word-break:break-word;'+
              'white-space:normal;'+
              'text-align:left;'+
              'animation:resdwTxIn 180ms ease-out both;'+
            '}'+
            '.resdw-tx-heading{'+
              'display:block;'+
              'margin:3px 0 4px 0;'+
              'padding:0;'+
              'border:none;'+
              'background:transparent;'+
              'opacity:0.82;'+
              'font-family:-apple-system,"MiSans","HarmonyOS Sans SC","PingFang SC","Noto Sans CJK SC",sans-serif;'+
              'font-size:0.78em;'+
              'font-weight:500;'+
              'line-height:1.45;'+
              'word-break:break-word;'+
              'white-space:normal;'+
              'animation:resdwTxIn 180ms ease-out both;'+
            '}';
          (document.head||document.documentElement).appendChild(st);

          var SKIP={SCRIPT:1,STYLE:1,NOSCRIPT:1,CODE:1,PRE:1,TEXTAREA:1,INPUT:1,SELECT:1,OPTION:1,SVG:1,IFRAME:1,CANVAS:1,VIDEO:1,AUDIO:1};
          var HEADINGS={H1:1,H2:1,H3:1,H4:1,H5:1,H6:1};
          var BLOCK_SEL='p,li,h1,h2,h3,h4,h5,h6,blockquote,dt,dd,figcaption,summary,td,th';
          var LEAF_DIV_SEL='div,section,article';
          var session={{session}};
          var items={};
          var elToBlockId=new WeakMap();
          var elToPendingIds=new WeakMap();
          var textSeen=new WeakSet();
          var nextId=1;
          var pendingQueue=[];
          var flushTimer=null;
          var mutTimer=null;
          var io=null;
          var mo=null;
          var active=true;

          function isGoodEnglish(s){
            if(!s) return false;
            var tr=s.trim();
            if(tr.length<2||tr.length>1200) return false;
            if(!/[A-Za-z]{2,}/.test(tr)) return false;
            if(/^https?:\/\//i.test(tr)||/^v?\d+(\.\d+)+[a-z0-9\-]*$/i.test(tr)) return false;
            var zh=(tr.match(/[\u4e00-\u9fff]/g)||[]).length;
            if(zh>tr.length*0.35) return false;
            return true;
          }

          function wordCount(s){
            var m=s.match(/[A-Za-z]+/g);
            return m?m.length:0;
          }

          function enqueue(id){
            var it=items[id];
            if(!it||it.queued||it.done) return;
            it.queued=true;
            pendingQueue.push(id);
            if(!flushTimer){
              flushTimer=setTimeout(flushQueue,140);
            }
          }

          function observeTarget(el,id){
            if(!io||!el){
              enqueue(id);
              return;
            }
            var arr=elToPendingIds.get(el);
            if(!arr){
              arr=[];
              elToPendingIds.set(el,arr);
              io.observe(el);
            }
            arr.push(id);
            var r=el.getBoundingClientRect();
            var vh=window.innerHeight||800;
            if(r.width>0&&r.height>0&&r.bottom>=-100&&r.top<=vh+400){
              enqueue(id);
            }
          }

          function flushQueue(){
            flushTimer=null;
            if(!active||pendingQueue.length===0) return;
            var batchIds=[];
            var batchTexts=[];
            var charBudget=0;
            while(pendingQueue.length>0&&batchIds.length<12&&charBudget<950){
              var id=pendingQueue.shift();
              var it=items[id];
              if(!it||it.done) continue;
              batchIds.push(id);
              batchTexts.push(it.text);
              charBudget+=it.text.length;
            }
            if(batchIds.length>0&&window.ResdwTranslate){
              window.ResdwTranslate.onCollected(session,JSON.stringify({ids:batchIds,texts:batchTexts}));
            }
            if(pendingQueue.length>0){
              flushTimer=setTimeout(flushQueue,160);
            }
          }

          function registerBlock(el,isLeafDiv){
            if(!el||elToBlockId.has(el)) return;
            if(el.classList&&(el.classList.contains('resdw-tx-block')||el.classList.contains('resdw-tx-heading'))) return;
            if(el.closest&&el.closest('.resdw-tx-block,.resdw-tx-heading,code,pre,script,style,svg,nav,header,button')) return;
            if(el.querySelector(':scope > .resdw-tx-block, :scope > .resdw-tx-heading')) return;
            if(isLeafDiv){
              // Only treat as a single cohesive paragraph if it has no child block elements or <br>
              if(el.querySelector('div,p,ul,ol,li,table,blockquote,section,article,br,h1,h2,h3,h4,h5,h6')) return;
            } else {
              var nested=el.querySelector(BLOCK_SEL);
              if(nested&&nested!==el) return;
            }
            var txt=(el.innerText||el.textContent||'').replace(/\s+/g,' ').trim();
            var isHeading=!!HEADINGS[el.tagName];
            var minLen=isHeading?4:18;
            if(txt.length<minLen||txt.length>1200||!isGoodEnglish(txt)) return;
            var rect=el.getBoundingClientRect();
            if(rect.width===0&&rect.height===0) return;

            var id='b'+(nextId++);
            elToBlockId.set(el,id);
            items[id]={mode:'block',el:el,isHeading:isHeading,text:txt,queued:false,done:false};
            observeTarget(el,id);
          }

          function registerTextNode(node){
            if(!node||textSeen.has(node)) return;
            var p=node.parentElement;
            if(!p||SKIP[p.tagName]) return;
            if(p.closest&&p.closest('.resdw-tx-block,.resdw-tx-heading,code,pre,script,style,svg')) return;
            var anc=p;
            while(anc){
              if(elToBlockId.has(anc)) return;
              anc=anc.parentElement;
            }
            var raw=node.nodeValue;
            if(!raw) return;
            var tr=raw.replace(/\s+/g,' ').trim();
            if(!isGoodEnglish(tr)) return;
            var rect=p.getBoundingClientRect();
            if(rect.width===0&&rect.height===0) return;

            textSeen.add(node);
            var isLongSentence=(tr.length>=28||wordCount(tr)>=5);
            var inButton=!!(p.closest&&p.closest('button,a.btn,nav,header,[role="button"],[role="tab"]'));
            var mode=(isLongSentence&&!inButton)?'textblock':'inline';

            var id=(mode==='textblock'?'tb':'t')+(nextId++);
            items[id]={mode:mode,node:node,el:p,orig:raw,text:mode==='textblock'?tr:raw,queued:false,done:false};
            observeTarget(p,id);
          }

          function scanRoot(rootEl){
            if(!active||!rootEl) return;
            // 1. Register structured blocks (p, li, h1-h6, blockquote, td, ...)
            var blocks=rootEl.querySelectorAll(BLOCK_SEL);
            for(var i=0;i<blocks.length;i++){
              registerBlock(blocks[i],false);
            }
            // 2. Register cohesive leaf divs (paragraphs wrapped in <div> with inline <a>/<b>/<span>)
            var divs=rootEl.querySelectorAll(LEAF_DIV_SEL);
            for(var j=0;j<divs.length;j++){
              registerBlock(divs[j],true);
            }
            // 3. Walk ALL remaining text nodes (handles Nexus BBCode <br>-separated paragraphs & UI controls)
            var walker=document.createTreeWalker(rootEl,NodeFilter.SHOW_TEXT,null,false);
            var n;
            while((n=walker.nextNode())){
              registerTextNode(n);
            }
          }

          if(typeof IntersectionObserver!=='undefined'){
            io=new IntersectionObserver(function(entries){
              if(!active) return;
              for(var i=0;i<entries.length;i++){
                var e=entries[i];
                if(!e.isIntersecting) continue;
                var target=e.target;
                var arr=elToPendingIds.get(target);
                if(arr){
                  for(var j=0;j<arr.length;j++){
                    enqueue(arr[j]);
                  }
                }
                io.unobserve(target);
              }
            },{rootMargin:'400px 0px'});
          }

          if(typeof MutationObserver!=='undefined'&&document.body){
            mo=new MutationObserver(function(muts){
              if(!active) return;
              var hasExternal=false;
              for(var i=0;i<muts.length;i++){
                var m=muts[i];
                if(m.target&&m.target.classList&&(m.target.classList.contains('resdw-tx-block')||m.target.classList.contains('resdw-tx-heading'))) continue;
                if(m.addedNodes&&m.addedNodes.length===1&&m.addedNodes[0].classList&&(m.addedNodes[0].classList.contains('resdw-tx-block')||m.addedNodes[0].classList.contains('resdw-tx-heading'))) continue;
                hasExternal=true;
                break;
              }
              if(!hasExternal) return;
              if(mutTimer) clearTimeout(mutTimer);
              mutTimer=setTimeout(function(){
                mutTimer=null;
                scanRoot(document.body);
              },450);
            });
            mo.observe(document.body,{childList:true,subtree:true});
          }

          window.__resdwTx={
            rescan:function(){
              if(!active) return;
              scanRoot(document.body||document.documentElement);
            },
            apply:function(ids,texts){
              if(!active) return;
              for(var i=0;i<ids.length;i++){
                var it=items[ids[i]];
                var tx=texts[i];
                if(!it||typeof tx!=='string'||!tx.trim()) continue;
                it.done=true;
                if(it.mode==='block'&&it.el&&it.el.isConnected){
                  if(tx.trim().toLowerCase()===it.text.trim().toLowerCase()) continue;
                  var cls=it.isHeading?'resdw-tx-heading':'resdw-tx-block';
                  var existing=it.el.querySelector(':scope > .'+cls);
                  if(!existing){
                    var span=document.createElement('span');
                    span.className=cls;
                    span.setAttribute('data-resdw-tx','1');
                    span.textContent=tx.trim();
                    it.el.appendChild(span);
                  } else {
                    existing.textContent=tx.trim();
                  }
                } else if(it.mode==='textblock'&&it.node&&it.node.parentNode){
                  if(tx.trim().toLowerCase()===it.text.trim().toLowerCase()) continue;
                  var next=it.node.nextSibling;
                  if(next&&next.classList&&next.classList.contains('resdw-tx-block')){
                    next.textContent=tx.trim();
                  } else {
                    var span2=document.createElement('span');
                    span2.className='resdw-tx-block';
                    span2.setAttribute('data-resdw-tx','1');
                    span2.textContent=tx.trim();
                    it.node.parentNode.insertBefore(span2,it.node.nextSibling);
                  }
                } else if(it.mode==='inline'&&it.node){
                  it.node.nodeValue=tx;
                }
              }
            },
            stop:function(){
              active=false;
              if(flushTimer){clearTimeout(flushTimer);flushTimer=null;}
              if(mutTimer){clearTimeout(mutTimer);mutTimer=null;}
              if(io){try{io.disconnect();}catch(e){} io=null;}
              if(mo){try{mo.disconnect();}catch(e){} mo=null;}
              var added=document.querySelectorAll('.resdw-tx-block,.resdw-tx-heading');
              for(var i=0;i<added.length;i++){
                if(added[i].parentNode) added[i].parentNode.removeChild(added[i]);
              }
              for(var k in items){
                var it=items[k];
                if(it&&it.mode==='inline'&&it.node){
                  it.node.nodeValue=it.orig;
                }
              }
              items={};
              pendingQueue=[];
            }
          };

          scanRoot(document.body||document.documentElement);
        })();
        """;

    private void OnTranslationNodesCollected(int session, string payloadJson)
    {
        if (session != _translateSessionId || !_translateEnabled) return;

        List<string> ids;
        List<string> texts;
        try
        {
            var obj = JObject.Parse(payloadJson);
            ids = obj["ids"]?.ToObject<List<string>>() ?? [];
            texts = obj["texts"]?.ToObject<List<string>>() ?? [];
        }
        catch
        {
            return;
        }

        if (ids.Count == 0 || ids.Count != texts.Count)
            return;

        var ct = _translateCts?.Token ?? CancellationToken.None;
        _ = Task.Run(async () =>
        {
            bool acquired = false;
            try
            {
                await _translateBatchGate.WaitAsync(ct);
                acquired = true;

                if (ct.IsCancellationRequested || session != _translateSessionId || !_translateEnabled || IsDestroyed || IsFinishing)
                    return;

                var result = await WebPageTranslationService.TranslateBatchAsync(texts, ct);
                if (ct.IsCancellationRequested || session != _translateSessionId || !_translateEnabled || IsDestroyed || IsFinishing)
                    return;

                string idsJson = JsonConvert.SerializeObject(ids);
                string resJson = JsonConvert.SerializeObject(result);

                RunOnUiThread(() =>
                {
                    if (session != _translateSessionId || !_translateEnabled || IsDestroyed || IsFinishing || _webView == null) return;
                    if (_translatePendingFirstBatch)
                    {
                        _translatePendingFirstBatch = false;
                        UpdateTranslateButtonVisual();
                        RefreshHostSubtitle();
                    }
                    _webView.EvaluateJavascript($"if(window.__resdwTx){{window.__resdwTx.apply({idsJson},{resJson});}}", null);
                });
            }
            catch (System.OperationCanceledException)
            {
                // Ignored on navigation or user toggle-off
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Immersive translate batch error: {ex.Message}");
            }
            finally
            {
                if (acquired)
                    _translateBatchGate.Release();
            }
        });
    }

    private void OnPageHeaderChanged(string? title, string? url)
    {
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing) return;
            if (!string.IsNullOrWhiteSpace(title) && _titleText != null)
                _titleText.Text = title.Trim();
            if (!string.IsNullOrWhiteSpace(url) && _hostText != null)
            {
                _currentHost = ExtractHost(url);
                RefreshHostSubtitle();
            }
            if (_backBtn != null)
                _backBtn.Alpha = _webView?.CanGoBack() == true ? 1f : 0.35f;
        });
    }

    private void OnActiveDownloadCountChanged(int activeCount)
    {
        RunOnUiThread(() => UpdateDownloadBadge(activeCount));
    }

    private void UpdateDownloadBadge(int activeCount)
    {
        if (IsDestroyed || IsFinishing || _downloadBadge == null) return;
        if (activeCount > 0)
        {
            _downloadBadge.Text = activeCount > 9 ? "9+" : activeCount.ToString();
            _downloadBadge.Visibility = ViewStates.Visible;
        }
        else
        {
            _downloadBadge.Visibility = ViewStates.Gone;
        }
    }

    private void OnPageProgress(int progress)
    {
        RunOnUiThread(() =>
        {
            if (_pageProgress == null || IsDestroyed) return;
            if (progress >= 60 && _translateEnabled && !_translateInjectedForPage && HostLocale.Current == HostLanguage.ZhHans)
            {
                _translateInjectedForPage = true;
                StartImmersiveTranslationOnCurrentPage();
            }

            if (progress >= 100)
            {
                _pageProgress.Visibility = ViewStates.Gone;
            }
            else
            {
                _pageProgress.Visibility = ViewStates.Visible;
                _pageProgress.Progress = progress;
            }
        });
    }

    private void OnDownloadRequested(string url, string userAgent, string contentDisposition, string mimetype, long contentLength)
    {
        if (!IsAllowedHttpUrl(url)) return;

        string? guessed = URLUtil.GuessFileName(url, contentDisposition, mimetype);
        if (string.IsNullOrWhiteSpace(guessed))
            guessed = "mod-download.zip";

        bool isArchive = ArchiveExtensions.Any(ext => guessed.EndsWith(ext, StringComparison.OrdinalIgnoreCase))
            || (mimetype?.Contains("zip", StringComparison.OrdinalIgnoreCase) ?? false)
            || (mimetype?.Contains("7z", StringComparison.OrdinalIgnoreCase) ?? false)
            || (mimetype?.Contains("rar", StringComparison.OrdinalIgnoreCase) ?? false)
            || (mimetype?.Equals("image/png", StringComparison.OrdinalIgnoreCase) ?? false)
            || (mimetype?.Equals("application/octet-stream", StringComparison.OrdinalIgnoreCase) ?? false);

        if (!isArchive)
        {
            try
            {
                var intent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(url));
                intent.AddFlags(ActivityFlags.NewTask);
                StartActivity(intent);
            }
            catch { }
            return;
        }

        string cookies = "";
        try { cookies = CookieManager.Instance?.GetCookie(url) ?? ""; } catch { }
        string referer = _webView?.Url ?? "";
        string effectiveUa = !string.IsNullOrWhiteSpace(userAgent) ? userAgent : (_webView?.Settings?.UserAgentString ?? "Mozilla/5.0");

        StartInterceptedDownload(url, guessed, cookies, effectiveUa, referer, contentLength);
    }

    private void StartInterceptedDownload(string url, string fileName, string cookies, string userAgent, string referer, long expectedBytes)
    {
        DownloadKeepAliveService.EnsureNotificationPermissionRequested(this);
        var (task, alreadyQueued) = ModDownloadService.EnqueueDownload(url, fileName, cookies, userAgent, referer, expectedBytes);
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing) return;
            string msg = alreadyQueued
                ? HostStrings.Format("download.alreadyQueuedToast", task.FileName)
                : HostStrings.Format("download.queuedToast", task.FileName, ModDownloadService.GetCurrentDirectoryDisplay());
            Toast.MakeText(this, msg, ToastLength.Long)?.Show();
        });
    }

    public override void OnRequestPermissionsResult(int requestCode, string[] permissions, Permission[] grantResults)
    {
        base.OnRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == DownloadKeepAliveService.NotificationPermissionRequestCode
            && grantResults.Length > 0
            && grantResults[0] == Permission.Granted)
        {
            DownloadKeepAliveService.RefreshActiveNotification();
        }
    }

    private void ShowTrackedDialog(Dialog dialog)
    {
        if (IsDestroyed || IsFinishing) return;
        DismissActiveDialog();
        _activeDialog = dialog;
        dialog.DismissEvent += (_, _) =>
        {
            if (ReferenceEquals(_activeDialog, dialog))
                _activeDialog = null;
        };
        dialog.Show();
    }

    private void DismissDialogIfMatch(Dialog dialog)
    {
        try { if (dialog.IsShowing) dialog.Dismiss(); } catch { }
        if (ReferenceEquals(_activeDialog, dialog))
            _activeDialog = null;
    }

    private void DismissActiveDialog()
    {
        var d = _activeDialog;
        _activeDialog = null;
        if (d != null)
        {
            try { if (d.IsShowing) d.Dismiss(); } catch { }
        }
    }

    // ─── MD3 Dialog & Widget Helpers ──────────────────────────────────────────

    private Dialog CreateMd3Dialog(
        VectorIconKind iconKind,
        string title,
        string? message,
        View? customBody,
        bool cancelable,
        string? secondaryText,
        Action? onSecondary,
        string? primaryText,
        Action? onPrimary)
    {
        var dialog = new Dialog(this);
        dialog.RequestWindowFeature((int)WindowFeatures.NoTitle);
        dialog.SetCancelable(cancelable);
        dialog.SetCanceledOnTouchOutside(cancelable);

        var card = new LinearLayout(this) { Orientation = Orientation.Vertical };
        card.SetPadding(Dp(22), Dp(22), Dp(22), Dp(20));
        var cardBg = new GradientDrawable();
        cardBg.SetColor(_theme.SurfaceContainerLow);
        cardBg.SetCornerRadius(DpF(26));
        cardBg.SetStroke(Dp(1), WithAlpha(_theme.OutlineVariant, 120));
        card.Background = cardBg;

        // Header row: icon badge + title
        var header = new LinearLayout(this) { Orientation = Orientation.Horizontal };
        header.SetGravity(GravityFlags.CenterVertical);

        var badge = new FrameLayout(this);
        var badgeBg = new GradientDrawable();
        badgeBg.SetColor(_theme.PrimaryContainer);
        badgeBg.SetCornerRadius(DpF(12));
        badge.Background = badgeBg;

        var badgeIcon = new ImageView(this);
        badgeIcon.SetImageDrawable(new VectorIconDrawable(iconKind, _theme.OnPrimaryContainer, DpF(2f)));
        var badgeIconLp = new FrameLayout.LayoutParams(Dp(20), Dp(20), GravityFlags.Center);
        badge.AddView(badgeIcon, badgeIconLp);
        header.AddView(badge, new LinearLayout.LayoutParams(Dp(38), Dp(38)) { RightMargin = Dp(12) });

        var titleTv = new TextView(this)
        {
            Text = title,
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Bold)
        };
        titleTv.SetTextSize(ComplexUnitType.Sp, 17.5f);
        titleTv.SetTextColor(_theme.OnSurface);
        header.AddView(titleTv, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WrapContent, 1f));
        card.AddView(header, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));

        if (!string.IsNullOrWhiteSpace(message))
        {
            var msgTv = new TextView(this) { Text = message };
            msgTv.SetTextSize(ComplexUnitType.Sp, 13.5f);
            msgTv.SetTextColor(_theme.OnSurfaceVariant);
            msgTv.SetLineSpacing(DpF(3), 1.0f);
            card.AddView(msgTv, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(14) });
        }

        if (customBody != null)
        {
            card.AddView(customBody, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(14) });
        }

        if (!string.IsNullOrEmpty(secondaryText) || !string.IsNullOrEmpty(primaryText))
        {
            var actions = new LinearLayout(this) { Orientation = Orientation.Horizontal };
            actions.SetGravity(GravityFlags.End | GravityFlags.CenterVertical);

            if (!string.IsNullOrEmpty(secondaryText))
            {
                var btn = CreateMd3PillButton(secondaryText, isPrimary: false, () =>
                {
                    try { dialog.Dismiss(); } catch { }
                    onSecondary?.Invoke();
                });
                actions.AddView(btn, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent)
                {
                    RightMargin = !string.IsNullOrEmpty(primaryText) ? Dp(10) : 0
                });
            }

            if (!string.IsNullOrEmpty(primaryText))
            {
                var btn = CreateMd3PillButton(primaryText, isPrimary: true, () =>
                {
                    try { dialog.Dismiss(); } catch { }
                    onPrimary?.Invoke();
                });
                actions.AddView(btn, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent));
            }

            card.AddView(actions, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { TopMargin = Dp(18) });
        }

        var container = new FrameLayout(this);
        container.SetPadding(Dp(20), Dp(16), Dp(20), Dp(16));
        container.AddView(card, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));
        dialog.SetContentView(container);

        if (dialog.Window != null)
        {
            dialog.Window.SetBackgroundDrawable(new ColorDrawable(Color.Transparent));
            int screenW = Resources?.DisplayMetrics?.WidthPixels ?? Dp(360);
            int targetW = Math.Min(screenW, Dp(420));
            dialog.Window.SetLayout(targetW, ViewGroup.LayoutParams.WrapContent);
        }

        return dialog;
    }

    private TextView CreateMd3PillButton(string text, bool isPrimary, Action onClick)
    {
        var tv = new TextView(this)
        {
            Text = text,
            Clickable = true,
            Focusable = true,
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Normal),
            Background = CreatePillRipple(
                isPrimary ? _theme.Primary : _theme.SurfaceContainerHigh,
                Color.Transparent,
                Dp(20),
                0)
        };
        tv.SetTextSize(ComplexUnitType.Sp, 13.5f);
        tv.SetTextColor(isPrimary ? _theme.OnPrimary : _theme.OnSurface);
        tv.SetPadding(Dp(18), Dp(10), Dp(18), Dp(10));
        tv.Gravity = GravityFlags.Center;
        tv.Click += (_, _) => onClick();
        return tv;
    }

    private ImageButton CreateTonalIconButton(VectorIconKind iconKind, string contentDesc, Action onClick)
    {
        var btn = new ImageButton(this)
        {
            ContentDescription = contentDesc,
            Background = CreateCircleRipple(_theme.SurfaceContainerHigh)
        };
        btn.SetImageDrawable(new VectorIconDrawable(iconKind, _theme.OnSurface, DpF(1.9f)));
        btn.SetScaleType(ImageView.ScaleType.CenterInside);
        btn.SetPadding(Dp(9), Dp(9), Dp(9), Dp(9));
        btn.Click += (_, _) => onClick();
        return btn;
    }

    private ImageButton CreateBottomBarIconButton(VectorIconKind iconKind, string contentDesc, Action onClick)
    {
        var btn = new ImageButton(this)
        {
            ContentDescription = contentDesc,
            Background = CreateCircleRipple(Color.Transparent)
        };
        btn.SetImageDrawable(new VectorIconDrawable(iconKind, _theme.OnSurface, DpF(1.9f)));
        btn.SetScaleType(ImageView.ScaleType.CenterInside);
        btn.SetPadding(Dp(10), Dp(10), Dp(10), Dp(10));
        btn.Click += (_, _) => onClick();
        return btn;
    }

    private FrameLayout WrapBottomBarCell(View child)
    {
        var cell = new FrameLayout(this);
        cell.AddView(child, new FrameLayout.LayoutParams(Dp(42), Dp(42), GravityFlags.Center));
        return cell;
    }

    private LinearLayout.LayoutParams MakeBottomCellParams() =>
        new(0, Dp(44), 1f);

    private LinearLayout.LayoutParams MakeToolbarIconParams(int rightMarginDp) =>
        new(Dp(38), Dp(38)) { RightMargin = Dp(rightMarginDp) };

    private ProgressBar CreateMd3ProgressBar()
    {
        var bar = new ProgressBar(this, null, Android.Resource.Attribute.ProgressBarStyleHorizontal)
        {
            Max = 100,
            Progress = 0
        };
        var track = new GradientDrawable();
        track.SetColor(_theme.PrimaryContainer);
        track.SetCornerRadius(DpF(4));

        var fill = new GradientDrawable();
        fill.SetColor(_theme.Primary);
        fill.SetCornerRadius(DpF(4));

        var layers = new LayerDrawable([track, new ClipDrawable(fill, GravityFlags.Start, ClipDrawableOrientation.Horizontal)]);
        layers.SetId(0, Android.Resource.Id.Background);
        layers.SetId(1, Android.Resource.Id.Progress);
        bar.ProgressDrawable = layers;
        bar.IndeterminateTintList = ColorStateList.ValueOf(_theme.Primary);
        return bar;
    }

    private Drawable CreateCircleRipple(Color fillColor)
    {
        var content = new GradientDrawable();
        content.SetShape(ShapeType.Oval);
        content.SetColor(fillColor);

        var mask = new GradientDrawable();
        mask.SetShape(ShapeType.Oval);
        mask.SetColor(Color.White);

        return new RippleDrawable(ColorStateList.ValueOf(WithAlpha(_theme.Primary, 45)), content, mask);
    }

    private Drawable CreatePillRipple(Color fillColor, Color strokeColor, int radiusPx, int strokePx)
    {
        var content = new GradientDrawable();
        content.SetColor(fillColor);
        content.SetCornerRadius(radiusPx);
        if (strokePx > 0 && strokeColor.A > 0)
            content.SetStroke(strokePx, WithAlpha(strokeColor, 130));

        var mask = new GradientDrawable();
        mask.SetColor(Color.White);
        mask.SetCornerRadius(radiusPx);

        return new RippleDrawable(ColorStateList.ValueOf(WithAlpha(_theme.Primary, 40)), content, mask);
    }

    private static BrowserTheme ResolveTheme(string? json, bool fallbackDark)
    {
        // Exact bayLight / bayDark defaults from src/flutter-ui/lib/theme/palettes.dart
        var def = fallbackDark
            ? new BrowserTheme(
                IsDark: true,
                Surface: Color.ParseColor("#101418"),
                SurfaceContainerLow: Color.ParseColor("#181C21"),
                SurfaceContainerHigh: Color.ParseColor("#262B30"),
                Primary: Color.ParseColor("#94CCFF"),
                OnPrimary: Color.ParseColor("#003352"),
                PrimaryContainer: Color.ParseColor("#004A75"),
                OnPrimaryContainer: Color.ParseColor("#CDE5FF"),
                OnSurface: Color.ParseColor("#DFE2E8"),
                OnSurfaceVariant: Color.ParseColor("#C1C7CE"),
                OutlineVariant: Color.ParseColor("#41484E"))
            : new BrowserTheme(
                IsDark: false,
                Surface: Color.ParseColor("#F5FAFF"),
                SurfaceContainerLow: Color.ParseColor("#EFF4FA"),
                SurfaceContainerHigh: Color.ParseColor("#E3E9EF"),
                Primary: Color.ParseColor("#2E6FA8"),
                OnPrimary: Color.ParseColor("#FFFFFF"),
                PrimaryContainer: Color.ParseColor("#CDE5FF"),
                OnPrimaryContainer: Color.ParseColor("#001E33"),
                OnSurface: Color.ParseColor("#171C21"),
                OnSurfaceVariant: Color.ParseColor("#41484E"),
                OutlineVariant: Color.ParseColor("#C1C7CE"));

        if (string.IsNullOrWhiteSpace(json)) return def;
        try
        {
            var obj = JObject.Parse(json);
            bool isDark = obj["isDark"]?.Value<bool>() ?? def.IsDark;
            return new BrowserTheme(
                IsDark: isDark,
                Surface: ParseColorOr(obj["surface"], def.Surface),
                SurfaceContainerLow: ParseColorOr(obj["surfaceContainerLow"], def.SurfaceContainerLow),
                SurfaceContainerHigh: ParseColorOr(obj["surfaceContainerHigh"], def.SurfaceContainerHigh),
                Primary: ParseColorOr(obj["primary"], def.Primary),
                OnPrimary: ParseColorOr(obj["onPrimary"], def.OnPrimary),
                PrimaryContainer: ParseColorOr(obj["primaryContainer"], def.PrimaryContainer),
                OnPrimaryContainer: ParseColorOr(obj["onPrimaryContainer"], def.OnPrimaryContainer),
                OnSurface: ParseColorOr(obj["onSurface"], def.OnSurface),
                OnSurfaceVariant: ParseColorOr(obj["onSurfaceVariant"], def.OnSurfaceVariant),
                OutlineVariant: ParseColorOr(obj["outlineVariant"], def.OutlineVariant));
        }
        catch
        {
            return def;
        }
    }

    private static Color ParseColorOr(JToken? token, Color fallback)
    {
        string? hex = token?.ToString();
        if (string.IsNullOrWhiteSpace(hex)) return fallback;
        try { return Color.ParseColor(hex); }
        catch { return fallback; }
    }

    private static Color WithAlpha(Color c, int alpha) => Color.Argb(Math.Clamp(alpha, 0, 255), c.R, c.G, c.B);

    private int Dp(float dp) => (int)MathF.Round(dp * (Resources?.DisplayMetrics?.Density ?? 2.5f));
    private float DpF(float dp) => dp * (Resources?.DisplayMetrics?.Density ?? 2.5f);

    private static bool IsAllowedHttpUrl(string? url) =>
        Uri.TryCreate(url, UriKind.Absolute, out var uri) &&
        (uri.Scheme == Uri.UriSchemeHttp || uri.Scheme == Uri.UriSchemeHttps);

    private static string ExtractHost(string url) =>
        Uri.TryCreate(url, UriKind.Absolute, out var uri) ? uri.Host : url;

    // ─── Crisp Material-Style Rounded Vector Icons ────────────────────────────

    private enum VectorIconKind { Close, Back, Reload, Home, Translate, Download, Check, Alert, Search }

    private sealed class VectorIconDrawable : Drawable
    {
        private readonly VectorIconKind _kind;
        private readonly Paint _paint;

        public VectorIconDrawable(VectorIconKind kind, Color color, float strokeWidth)
        {
            _kind = kind;
            _paint = new Paint(PaintFlags.AntiAlias)
            {
                Color = color,
                StrokeWidth = strokeWidth,
                StrokeCap = Paint.Cap.Round,
                StrokeJoin = Paint.Join.Round
            };
            _paint.SetStyle(Paint.Style.Stroke);
        }

        public override void Draw(Canvas canvas)
        {
            var b = Bounds;
            float w = b.Width();
            float h = b.Height();
            if (w <= 0 || h <= 0) return;

            float s = Math.Min(w, h);
            float ox = b.Left + (w - s) * 0.5f;
            float oy = b.Top + (h - s) * 0.5f;
            float X(float u) => ox + u * s;
            float Y(float v) => oy + v * s;

            using var p = new GraphicsPath();
            switch (_kind)
            {
                case VectorIconKind.Close:
                    p.MoveTo(X(0.22f), Y(0.22f)); p.LineTo(X(0.78f), Y(0.78f));
                    p.MoveTo(X(0.78f), Y(0.22f)); p.LineTo(X(0.22f), Y(0.78f));
                    break;
                case VectorIconKind.Back:
                    p.MoveTo(X(0.78f), Y(0.50f)); p.LineTo(X(0.22f), Y(0.50f));
                    p.MoveTo(X(0.46f), Y(0.24f)); p.LineTo(X(0.20f), Y(0.50f)); p.LineTo(X(0.46f), Y(0.76f));
                    break;
                case VectorIconKind.Reload:
                    var oval = new RectF(X(0.18f), Y(0.18f), X(0.82f), Y(0.82f));
                    p.AddArc(oval, -50f, 300f);
                    p.MoveTo(X(0.68f), Y(0.16f)); p.LineTo(X(0.80f), Y(0.28f)); p.LineTo(X(0.64f), Y(0.32f));
                    break;
                case VectorIconKind.Home:
                    p.MoveTo(X(0.16f), Y(0.48f));
                    p.LineTo(X(0.50f), Y(0.18f));
                    p.LineTo(X(0.84f), Y(0.48f));
                    p.MoveTo(X(0.26f), Y(0.42f));
                    p.LineTo(X(0.26f), Y(0.82f));
                    p.LineTo(X(0.74f), Y(0.82f));
                    p.LineTo(X(0.74f), Y(0.42f));
                    break;
                case VectorIconKind.Translate:
                    // Left-top "文" glyph + right-bottom "A" glyph
                    p.MoveTo(X(0.28f), Y(0.16f)); p.LineTo(X(0.28f), Y(0.25f));
                    p.MoveTo(X(0.14f), Y(0.26f)); p.LineTo(X(0.46f), Y(0.26f));
                    p.MoveTo(X(0.39f), Y(0.26f)); p.QuadTo(X(0.34f), Y(0.45f), X(0.16f), Y(0.56f));
                    p.MoveTo(X(0.22f), Y(0.33f)); p.QuadTo(X(0.30f), Y(0.45f), X(0.44f), Y(0.54f));
                    p.MoveTo(X(0.52f), Y(0.84f)); p.LineTo(X(0.68f), Y(0.44f)); p.LineTo(X(0.84f), Y(0.84f));
                    p.MoveTo(X(0.57f), Y(0.72f)); p.LineTo(X(0.79f), Y(0.72f));
                    break;
                case VectorIconKind.Download:
                    p.MoveTo(X(0.50f), Y(0.18f)); p.LineTo(X(0.50f), Y(0.66f));
                    p.MoveTo(X(0.30f), Y(0.48f)); p.LineTo(X(0.50f), Y(0.68f)); p.LineTo(X(0.70f), Y(0.48f));
                    p.MoveTo(X(0.22f), Y(0.80f)); p.LineTo(X(0.78f), Y(0.80f));
                    break;
                case VectorIconKind.Check:
                    p.MoveTo(X(0.20f), Y(0.52f)); p.LineTo(X(0.42f), Y(0.74f)); p.LineTo(X(0.80f), Y(0.28f));
                    break;
                case VectorIconKind.Alert:
                    p.MoveTo(X(0.50f), Y(0.16f)); p.LineTo(X(0.84f), Y(0.80f)); p.LineTo(X(0.16f), Y(0.80f)); p.Close();
                    p.MoveTo(X(0.50f), Y(0.38f)); p.LineTo(X(0.50f), Y(0.58f));
                    p.MoveTo(X(0.50f), Y(0.69f)); p.LineTo(X(0.50f), Y(0.70f));
                    break;
                case VectorIconKind.Search:
                    p.AddCircle(X(0.44f), Y(0.44f), s * 0.25f, GraphicsPath.Direction.Cw!);
                    p.MoveTo(X(0.63f), Y(0.63f)); p.LineTo(X(0.82f), Y(0.82f));
                    break;
            }
            canvas.DrawPath(p, _paint);
        }

        public override void SetAlpha(int alpha) => _paint.Alpha = alpha;
        public override void SetColorFilter(ColorFilter? colorFilter) => _paint.SetColorFilter(colorFilter);
        public override int Opacity => (int)Format.Translucent;
    }

    // ─── WebView Clients ──────────────────────────────────────────────────────

    private sealed class ModBrowserClient(ModBrowserActivity owner) : WebViewClient
    {
        public override bool ShouldOverrideUrlLoading(WebView? view, IWebResourceRequest? request)
        {
            string? url = request?.Url?.ToString();
            if (string.IsNullOrWhiteSpace(url)) return false;
            if (IsAllowedHttpUrl(url)) return false;
            try
            {
                var intent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(url));
                intent.AddFlags(ActivityFlags.NewTask);
                owner.StartActivity(intent);
            }
            catch { }
            return true;
        }

        public override void OnPageStarted(WebView? view, string? url, Bitmap? favicon)
        {
            base.OnPageStarted(view, url, favicon);
            if (!string.IsNullOrWhiteSpace(url) && IsAllowedHttpUrl(url))
                owner._lastRequestedUrl = url;
            owner.HideLoadError();
            owner.OnPageNavigatedStart();
            owner.OnPageHeaderChanged(view?.Title, url);
        }

        public override void OnPageFinished(WebView? view, string? url)
        {
            base.OnPageFinished(view, url);
            owner.OnPageHeaderChanged(view?.Title, url);
            owner.OnPageNavigatedFinish();
        }

        public override void OnReceivedError(WebView? view, IWebResourceRequest? request, WebResourceError? error)
        {
            base.OnReceivedError(view, request, error);
            if (request?.IsForMainFrame != true) return;
            string? desc = error?.Description?.ToString();
            if (string.Equals(desc, "net::ERR_ABORTED", StringComparison.OrdinalIgnoreCase)) return;
            owner.ShowLoadError(request.Url?.ToString(), desc);
        }
    }

    private sealed class ModBrowserChromeClient(ModBrowserActivity owner) : WebChromeClient
    {
        public override void OnProgressChanged(WebView? view, int newProgress)
        {
            base.OnProgressChanged(view, newProgress);
            owner.OnPageProgress(newProgress);
        }

        public override void OnReceivedTitle(WebView? view, string? title)
        {
            base.OnReceivedTitle(view, title);
            owner.OnPageHeaderChanged(title, view?.Url);
        }
    }

    private sealed class TranslateJsBridge(ModBrowserActivity owner) : Java.Lang.Object
    {
        [JavascriptInterface]
        [Export("onCollected")]
        public void OnCollected(int session, string? payloadJson)
        {
            if (string.IsNullOrWhiteSpace(payloadJson)) return;
            owner.OnTranslationNodesCollected(session, payloadJson);
        }
    }

    private sealed class ModDownloadListener(ModBrowserActivity owner) : Java.Lang.Object, IDownloadListener
    {
        public void OnDownloadStart(string? url, string? userAgent, string? contentDisposition, string? mimetype, long contentLength)
        {
            if (string.IsNullOrWhiteSpace(url)) return;
            owner.OnDownloadRequested(url, userAgent ?? "", contentDisposition ?? "", mimetype ?? "", contentLength);
        }
    }
}
