using System.Net;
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

    private static readonly HttpClient DownloadHttp = new(new HttpClientHandler
    {
        AllowAutoRedirect = true,
        AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate
    })
    {
        Timeout = TimeSpan.FromMinutes(10)
    };

    private static readonly string[] ArchiveExtensions = [".zip", ".7z", ".rar"];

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
    private FrameLayout? _errorOverlay;
    private TextView? _errorDetailText;
    private Dialog? _activeDialog;
    private string _lastRequestedUrl = DefaultNexusUrl;
    private CancellationTokenSource? _downloadCts;
    private BrowserTheme _theme = null!;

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
        DismissActiveDialog();
        _downloadCts?.Cancel();
        _downloadCts?.Dispose();
        _downloadCts = null;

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

        // MD3 Top Bar matching ReSDW Launcher header style
        var toolbar = new LinearLayout(this) { Orientation = Orientation.Horizontal };
        toolbar.SetBackgroundColor(_theme.Surface);
        toolbar.SetGravity(GravityFlags.CenterVertical);
        toolbar.SetPadding(Dp(12), Dp(8), Dp(12), Dp(8));

        var closeBtn = CreateTonalIconButton(VectorIconKind.Close, HostStrings.Get("browser.close"), () => Finish());
        toolbar.AddView(closeBtn, MakeToolbarIconParams(rightMarginDp: 6));

        _backBtn = CreateTonalIconButton(VectorIconKind.Back, HostStrings.Get("browser.back"), () =>
        {
            if (_webView?.CanGoBack() == true) _webView.GoBack();
        });
        _backBtn.Alpha = 0.35f;
        toolbar.AddView(_backBtn, MakeToolbarIconParams(rightMarginDp: 8));

        // Center MD3 pill capsule (tap to jump by Nexus ID or URL; long-press to copy current URL)
        var pill = new LinearLayout(this)
        {
            Orientation = Orientation.Vertical,
            Clickable = true,
            Focusable = true,
            Background = CreatePillRipple(_theme.SurfaceContainerLow, _theme.OutlineVariant, Dp(20), Dp(1))
        };
        pill.SetPadding(Dp(13), Dp(6), Dp(13), Dp(6));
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

        _hostText = new TextView(this)
        {
            Text = ExtractHost(initialUrl),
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
        toolbar.AddView(reloadBtn, MakeToolbarIconParams(rightMarginDp: 6));

        var homeBtn = CreateTonalIconButton(VectorIconKind.Home, "Nexus Mods", () =>
        {
            HideLoadError();
            _lastRequestedUrl = DefaultNexusUrl;
            _webView?.LoadUrl(DefaultNexusUrl);
        });
        toolbar.AddView(homeBtn, MakeToolbarIconParams(rightMarginDp: 6));

        var extBtn = CreateTonalIconButton(VectorIconKind.External, HostStrings.Get("browser.openExternal"), OpenCurrentInExternalBrowser);
        toolbar.AddView(extBtn, MakeToolbarIconParams(rightMarginDp: 0));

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

    private void OpenCurrentInExternalBrowser()
    {
        string url = _webView?.Url?.Trim() ?? "";
        if (!IsAllowedHttpUrl(url)) return;
        try
        {
            var intent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(url));
            intent.AddFlags(ActivityFlags.NewTask);
            StartActivity(intent);
        }
        catch (Exception ex)
        {
            Toast.MakeText(this, ex.Message, ToastLength.Short)?.Show();
        }
    }

    private void OnPageHeaderChanged(string? title, string? url)
    {
        RunOnUiThread(() =>
        {
            if (IsDestroyed || IsFinishing) return;
            if (!string.IsNullOrWhiteSpace(title) && _titleText != null)
                _titleText.Text = title.Trim();
            if (!string.IsNullOrWhiteSpace(url) && _hostText != null)
                _hostText.Text = ExtractHost(url);
            if (_backBtn != null)
                _backBtn.Alpha = _webView?.CanGoBack() == true ? 1f : 0.35f;
        });
    }

    private void OnPageProgress(int progress)
    {
        RunOnUiThread(() =>
        {
            if (_pageProgress == null || IsDestroyed) return;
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
        _downloadCts?.Cancel();
        _downloadCts?.Dispose();
        var cts = new CancellationTokenSource();
        _downloadCts = cts;

        var body = new LinearLayout(this) { Orientation = Orientation.Vertical };

        var statusLabel = new TextView(this) { Text = HostStrings.Format("browser.downloading", fileName) };
        statusLabel.SetTextSize(ComplexUnitType.Sp, 13.5f);
        statusLabel.SetTextColor(_theme.OnSurfaceVariant);
        body.AddView(statusLabel);

        var bar = CreateMd3ProgressBar();
        bar.Indeterminate = expectedBytes <= 0;
        var barLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Dp(6)) { TopMargin = Dp(14), BottomMargin = Dp(8) };
        body.AddView(bar, barLp);

        var bytesLabel = new TextView(this)
        {
            Text = "0%",
            Typeface = Typeface.Create("sans-serif-medium", TypefaceStyle.Normal)
        };
        bytesLabel.SetTextSize(ComplexUnitType.Sp, 12f);
        bytesLabel.SetTextColor(_theme.OnSurfaceVariant);
        body.AddView(bytesLabel);

        var progressDialog = CreateMd3Dialog(
            VectorIconKind.Download,
            HostStrings.Get("browser.downloadTitle"),
            null,
            body,
            cancelable: false,
            secondaryText: HostStrings.Get("browser.cancel"),
            onSecondary: () => cts.Cancel(),
            primaryText: null,
            onPrimary: null);
        ShowTrackedDialog(progressDialog);

        string safeExt = Path.GetExtension(fileName);
        if (!ArchiveExtensions.Contains(safeExt, StringComparer.OrdinalIgnoreCase))
            safeExt = ".zip";
        Directory.CreateDirectory(PathsConfig.StagingDir);
        string tempPath = Path.Combine(PathsConfig.StagingDir, $"browser-{Guid.NewGuid():N}{safeExt}");

        Task.Run(async () =>
        {
            try
            {
                using var req = new HttpRequestMessage(HttpMethod.Get, url);
                req.Headers.TryAddWithoutValidation("User-Agent", userAgent);
                if (!string.IsNullOrEmpty(cookies))
                    req.Headers.TryAddWithoutValidation("Cookie", cookies);
                if (IsAllowedHttpUrl(referer))
                    req.Headers.TryAddWithoutValidation("Referer", referer);

                using var resp = await DownloadHttp.SendAsync(req, HttpCompletionOption.ResponseHeadersRead, cts.Token);
                resp.EnsureSuccessStatusCode();

                long total = resp.Content.Headers.ContentLength ?? expectedBytes;
                await using var netStream = await resp.Content.ReadAsStreamAsync(cts.Token);
                await using var fs = new FileStream(tempPath, FileMode.Create, FileAccess.Write, FileShare.None, 81920, true);

                byte[] buf = new byte[81920];
                long downloaded = 0;
                long lastUiTick = 0;
                int read;
                while ((read = await netStream.ReadAsync(buf, cts.Token)) > 0)
                {
                    await fs.WriteAsync(buf.AsMemory(0, read), cts.Token);
                    downloaded += read;
                    long now = Environment.TickCount64;
                    if (now - lastUiTick >= 100)
                    {
                        lastUiTick = now;
                        long dlSnap = downloaded;
                        RunOnUiThread(() =>
                        {
                            if (IsDestroyed) return;
                            if (total > 0)
                            {
                                int pct = (int)Math.Clamp(dlSnap * 100 / total, 0, 100);
                                bar.Indeterminate = false;
                                bar.Progress = pct;
                                bytesLabel.Text = $"{pct}%  ({dlSnap / 1048576.0:F2} / {total / 1048576.0:F2} MB)";
                            }
                            else
                            {
                                bar.Indeterminate = true;
                                bytesLabel.Text = $"{dlSnap / 1048576.0:F2} MB";
                            }
                        });
                    }
                }
                await fs.FlushAsync(cts.Token);

                RunOnUiThread(() =>
                {
                    DismissDialogIfMatch(progressDialog);
                    if (IsDestroyed || IsFinishing)
                    {
                        AtomicFile.TryDeleteFile(tempPath);
                        return;
                    }
                    PromptInstallDownloadedArchive(tempPath, fileName);
                });
            }
            catch (System.OperationCanceledException)
            {
                AtomicFile.TryDeleteFile(tempPath);
                RunOnUiThread(() =>
                {
                    DismissDialogIfMatch(progressDialog);
                    if (IsDestroyed || IsFinishing) return;
                    Toast.MakeText(this, HostStrings.Get("browser.downloadCancelled"), ToastLength.Short)?.Show();
                });
            }
            catch (Exception ex)
            {
                AtomicFile.TryDeleteFile(tempPath);
                PathsConfig.AppendLauncherLog($"ModBrowser download failed ({fileName}): {ex.Message}");
                RunOnUiThread(() =>
                {
                    DismissDialogIfMatch(progressDialog);
                    if (IsDestroyed || IsFinishing) return;
                    ShowTrackedDialog(CreateMd3Dialog(
                        VectorIconKind.Alert,
                        HostStrings.Get("browser.downloadFailed"),
                        ex.Message,
                        null,
                        cancelable: true,
                        secondaryText: null,
                        onSecondary: null,
                        primaryText: HostStrings.Get("browser.ok"),
                        onPrimary: null));
                });
            }
        });
    }

    private void PromptInstallDownloadedArchive(string tempPath, string fileName)
    {
        ShowTrackedDialog(CreateMd3Dialog(
            VectorIconKind.Download,
            HostStrings.Get("browser.downloadComplete"),
            HostStrings.Format("browser.installPrompt", fileName),
            null,
            cancelable: false,
            secondaryText: HostStrings.Get("browser.cancel"),
            onSecondary: () => AtomicFile.TryDeleteFile(tempPath),
            primaryText: HostStrings.Get("browser.installNow"),
            onPrimary: () => InstallDownloadedArchive(tempPath, fileName)));
    }

    private void InstallDownloadedArchive(string tempPath, string fileName)
    {
        var body = new LinearLayout(this) { Orientation = Orientation.Vertical };
        var detail = new TextView(this) { Text = HostStrings.Format("browser.installingDetail", fileName) };
        detail.SetTextSize(ComplexUnitType.Sp, 13.5f);
        detail.SetTextColor(_theme.OnSurfaceVariant);
        body.AddView(detail);

        var bar = CreateMd3ProgressBar();
        bar.Indeterminate = true;
        body.AddView(bar, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Dp(6)) { TopMargin = Dp(14) });

        var installingDialog = CreateMd3Dialog(
            VectorIconKind.Download,
            HostStrings.Get("browser.installingTitle"),
            null,
            body,
            cancelable: false,
            secondaryText: null,
            onSecondary: null,
            primaryText: null,
            onPrimary: null);
        ShowTrackedDialog(installingDialog);

        Task.Run(() =>
        {
            try
            {
                var result = ArchiveImportService.ImportSmart(tempPath, "auto", null, fileName);
                string summary = !string.IsNullOrWhiteSpace(result.Detail)
                    ? result.Detail
                    : HostStrings.Format("browser.installSuccess", fileName, result.ItemCount);
                PathsConfig.AppendLauncherLog($"ModBrowser auto-installed '{fileName}': kind={result.DetectedKind}, count={result.ItemCount}");
                RunOnUiThread(() =>
                {
                    DismissDialogIfMatch(installingDialog);
                    if (IsDestroyed || IsFinishing) return;
                    ShowTrackedDialog(CreateMd3Dialog(
                        VectorIconKind.Check,
                        HostStrings.Get("browser.installDoneTitle"),
                        summary,
                        null,
                        cancelable: true,
                        secondaryText: HostStrings.Get("browser.continueBrowse"),
                        onSecondary: null,
                        primaryText: HostStrings.Get("browser.returnLauncher"),
                        onPrimary: () => Finish()));
                });
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"ModBrowser auto-install failed ({fileName}): {ex.Message}");
                RunOnUiThread(() =>
                {
                    DismissDialogIfMatch(installingDialog);
                    if (IsDestroyed || IsFinishing) return;
                    ShowTrackedDialog(CreateMd3Dialog(
                        VectorIconKind.Alert,
                        HostStrings.Get("browser.installFailedTitle"),
                        ex.Message,
                        null,
                        cancelable: true,
                        secondaryText: null,
                        onSecondary: null,
                        primaryText: HostStrings.Get("browser.ok"),
                        onPrimary: null));
                });
            }
            finally
            {
                AtomicFile.TryDeleteFile(tempPath);
            }
        });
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

    private enum VectorIconKind { Close, Back, Reload, Home, External, Download, Check, Alert, Search }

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
                case VectorIconKind.External:
                    p.MoveTo(X(0.54f), Y(0.22f)); p.LineTo(X(0.24f), Y(0.22f));
                    p.LineTo(X(0.24f), Y(0.76f)); p.LineTo(X(0.78f), Y(0.76f));
                    p.LineTo(X(0.78f), Y(0.48f));
                    p.MoveTo(X(0.48f), Y(0.52f)); p.LineTo(X(0.80f), Y(0.20f));
                    p.MoveTo(X(0.62f), Y(0.20f)); p.LineTo(X(0.80f), Y(0.20f)); p.LineTo(X(0.80f), Y(0.38f));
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
            owner.OnPageHeaderChanged(view?.Title, url);
        }

        public override void OnPageFinished(WebView? view, string? url)
        {
            base.OnPageFinished(view, url);
            owner.OnPageHeaderChanged(view?.Title, url);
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

    private sealed class ModDownloadListener(ModBrowserActivity owner) : Java.Lang.Object, IDownloadListener
    {
        public void OnDownloadStart(string? url, string? userAgent, string? contentDisposition, string? mimetype, long contentLength)
        {
            if (string.IsNullOrWhiteSpace(url)) return;
            owner.OnDownloadRequested(url, userAgent ?? "", contentDisposition ?? "", mimetype ?? "", contentLength);
        }
    }
}
