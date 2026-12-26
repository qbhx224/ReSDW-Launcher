using Android.App;
using Android.Graphics;
using Android.Graphics.Drawables;
using Android.OS;
using Android.Text;
using Android.Text.Style;
using Android.Util;
using Android.Views;
using Android.Widget;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Full-screen native loading dashboard shown while SMAPI prepares and initializes mods.
/// Displays phase status, determinate/indeterminate progress, elapsed time, warning/error counters,
/// and a live color-coded SMAPI console log stream, then fades out smoothly when ready.
/// </summary>
public sealed class StartupOverlay
{
    private const int MaxLogLines = 100;
    private const int ProgressMax = 1000;

    private readonly Activity _activity;
    private readonly System.Diagnostics.Stopwatch _stopwatch = System.Diagnostics.Stopwatch.StartNew();
    private readonly Handler _uiHandler = new(Looper.MainLooper!);
    private readonly object _logLock = new();
    private readonly Queue<(string Time, int Severity, string Text)> _logRing = new();

    private FrameLayout? _overlay;
    private LinearLayout? _safeRoot;
    private TextView? _phaseBadge;
    private TextView? _headlineText;
    private TextView? _subStatusText;
    private TextView? _percentText;
    private ProgressBar? _progressBar;
    private TextView? _elapsedPill;
    private TextView? _warnPill;
    private TextView? _errorPill;
    private TextView? _consoleText;
    private ScrollView? _consoleScroll;

    private volatile bool _dismissed;
    private bool _consoleFlushScheduled;
    private bool _timerRunning;
    private int _warnCount;
    private int _errorCount;
    private int _phase; // 0=Preparing, 1=Mods, 2=Content, 3=Ready
    private int _completedMods;
    private int _totalMods;
    private int _contentPacks;
    private string _currentDetail = string.Empty;

    private Java.Lang.Runnable? _timerTickRunnable;
    private Java.Lang.Runnable? _consoleFlushRunnable;

    public StartupOverlay(Activity activity)
    {
        _activity = activity;
    }

    public void Attach()
    {
        if (_dismissed) return;
        _activity.RunOnUiThread(() =>
        {
            if (_dismissed || _activity.IsDestroyed || _activity.IsFinishing) return;
            var root = _activity.FindViewById<FrameLayout>(Android.Resource.Id.Content);
            if (root == null) return;

            if (_overlay == null)
                BuildUi();

            if (_overlay!.Parent is ViewGroup vg && vg != root)
                vg.RemoveView(_overlay);
            if (_overlay.Parent == null)
                root.AddView(_overlay, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MatchParent,
                    ViewGroup.LayoutParams.MatchParent));
            _overlay.Alpha = 1f;
            _overlay.BringToFront();
            StartElapsedTimer();
        });
    }

    public void Report(string message, int severity, bool ready)
    {
        if (_dismissed) return;

        if (!string.IsNullOrWhiteSpace(message))
        {
            string trimmed = message.Trim();
            string stamp = DateTime.Now.ToString("HH:mm:ss");
            lock (_logLock)
            {
                _logRing.Enqueue((stamp, severity, trimmed));
                while (_logRing.Count > MaxLogLines)
                    _logRing.Dequeue();
            }
        }

        _activity.RunOnUiThread(() =>
        {
            if (_dismissed || _activity.IsDestroyed) return;

            if (severity == 1) _warnCount++;
            else if (severity >= 2) _errorCount++;

            UpdateCountersUi();
            ScheduleConsoleFlush();

            if (ready)
            {
                _phase = 3;
                UpdateProgressUi();
                Dismiss();
                return;
            }

            if (_phase == 0 && !string.IsNullOrWhiteSpace(message) && _headlineText != null)
            {
                _headlineText.Text = message.Trim();
            }
        });
    }

    public void ReportMetrics(int phase, int completed, int total, int contentPacks, string detail)
    {
        if (_dismissed) return;
        _activity.RunOnUiThread(() =>
        {
            if (_dismissed || _activity.IsDestroyed) return;

            _phase = Math.Clamp(phase, 0, 3);
            _completedMods = Math.Max(0, completed);
            _totalMods = Math.Max(0, total);
            _contentPacks = Math.Max(0, contentPacks);
            if (!string.IsNullOrWhiteSpace(detail))
                _currentDetail = detail.Trim();

            UpdateProgressUi();
        });
    }

    public void Dismiss()
    {
        if (_dismissed) return;
        _dismissed = true;
        _activity.RunOnUiThread(() =>
        {
            StopTimers();
            NativeLoadingInput.SetBlocked(false);

            lock (_logLock)
                _logRing.Clear();

            var view = _overlay;
            ReleaseViewReferences();
            if (view == null) return;

            view.Animate()?
                .Alpha(0f)
                .SetDuration(280)
                .WithEndAction(new Java.Lang.Runnable(() =>
                {
                    if (view.Parent is ViewGroup vg)
                        vg.RemoveView(view);
                }))
                .Start();
        });
    }

    private void ReleaseViewReferences()
    {
        _overlay = null;
        _safeRoot = null;
        _phaseBadge = null;
        _headlineText = null;
        _subStatusText = null;
        _percentText = null;
        _progressBar = null;
        _elapsedPill = null;
        _warnPill = null;
        _errorPill = null;
        _consoleText = null;
        _consoleScroll = null;
        _timerTickRunnable = null;
        _consoleFlushRunnable = null;
    }

    private sealed record OverlayPalette(
        string BgTop,
        string BgBottom,
        string CardBg,
        string CardBorder,
        string ConsoleBg,
        string ConsoleBorder,
        string Accent,
        string AccentEnd,
        string AccentPillBg,
        string AccentPillBorder,
        string VersionPillBg,
        string VersionPillText,
        string VersionPillBorder);

    private OverlayPalette _palette = null!;

    private static OverlayPalette ResolvePalette()
    {
        string theme = "bay";
        try { theme = Services.LauncherSettings.Load().Theme ?? "bay"; } catch { }
        return theme.ToLowerInvariant() switch
        {
            "lava" => new OverlayPalette(
                BgTop: "#140F0E", BgBottom: "#1E1614",
                CardBg: "#241A18", CardBorder: "#44302A",
                ConsoleBg: "#130E0D", ConsoleBorder: "#362622",
                Accent: "#FFB59D", AccentEnd: "#F58B5B",
                AccentPillBg: "#38221A", AccentPillBorder: "#663B2C",
                VersionPillBg: "#2E1E19", VersionPillText: "#FFD2C2", VersionPillBorder: "#4F342C"),
            "md3" => new OverlayPalette(
                BgTop: "#110F18", BgBottom: "#1A1726",
                CardBg: "#201C2E", CardBorder: "#3B3454",
                ConsoleBg: "#100E17", ConsoleBorder: "#2E2842",
                Accent: "#D0BCFF", AccentEnd: "#A98CFA",
                AccentPillBg: "#2B2242", AccentPillBorder: "#53447A",
                VersionPillBg: "#241E36", VersionPillText: "#EADDFF", VersionPillBorder: "#443963"),
            _ => new OverlayPalette(
                BgTop: "#0E131A", BgBottom: "#151D28",
                CardBg: "#1A222E", CardBorder: "#2D3C4E",
                ConsoleBg: "#0D1219", ConsoleBorder: "#243140",
                Accent: "#94CCFF", AccentEnd: "#5AA9FA",
                AccentPillBg: "#13293D", AccentPillBorder: "#264D73",
                VersionPillBg: "#162638", VersionPillText: "#CDE5FF", VersionPillBorder: "#2A435E")
        };
    }

    private void BuildUi()
    {
        _palette = ResolvePalette();
        bool isLandscape = _activity.Resources?.DisplayMetrics is { } dm && dm.WidthPixels >= dm.HeightPixels;

        _overlay = new FrameLayout(_activity)
        {
            Clickable = true,
            Focusable = true
        };
        var bg = new GradientDrawable(
            GradientDrawable.Orientation.TopBottom,
            [Color.ParseColor(_palette.BgTop).ToArgb(), Color.ParseColor(_palette.BgBottom).ToArgb()]);
        _overlay.Background = bg;

        _safeRoot = new LinearLayout(_activity)
        {
            Orientation = Orientation.Vertical
        };
        int baseH = Dp(20);
        int baseV = Dp(14);
        _safeRoot.SetPadding(baseH, baseV, baseH, baseV);

        _overlay.SetOnApplyWindowInsetsListener(new SafeInsetListener(_safeRoot, baseH, baseV));

        // --- Header row ---
        var header = new LinearLayout(_activity)
        {
            Orientation = Orientation.Horizontal
        };
        header.SetGravity(GravityFlags.CenterVertical);

        var iconView = new ImageView(_activity);
        try
        {
            var appIcon = _activity.ApplicationInfo?.LoadIcon(_activity.PackageManager!);
            if (appIcon != null) iconView.SetImageDrawable(appIcon);
        }
        catch { }
        var iconLp = new LinearLayout.LayoutParams(Dp(28), Dp(28)) { RightMargin = Dp(10) };
        header.AddView(iconView, iconLp);

        var brand = new TextView(_activity)
        {
            Text = "ReSDW Launcher",
            Typeface = Typeface.DefaultBold
        };
        brand.SetTextSize(ComplexUnitType.Sp, 16f);
        brand.SetTextColor(Color.ParseColor("#F8FAFC"));
        header.AddView(brand, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WrapContent, 1f));

        string smapiVer = Core.SmapiCoreManager.GetInstalledSmapiVersion();
        string gameVer = Core.StardewApkTool.CurrentVersionString;
        if (string.IsNullOrWhiteSpace(gameVer))
            gameVer = Core.StardewApkTool.MinSupportedVersion.ToString();
        string versionLabel = string.IsNullOrEmpty(smapiVer)
            ? $"SMAPI · SDV {gameVer}"
            : $"SMAPI {smapiVer} · SDV {gameVer}";
        var versionPill = CreatePill(versionLabel, _palette.VersionPillBg, _palette.VersionPillText, _palette.VersionPillBorder, 11f);
        header.AddView(versionPill);

        var headerLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(12)
        };
        _safeRoot.AddView(header, headerLp);

        // --- Main content split (2 columns landscape, 2 rows portrait) ---
        var body = new LinearLayout(_activity)
        {
            Orientation = isLandscape ? Orientation.Horizontal : Orientation.Vertical
        };

        var leftCard = BuildDashboardCard();
        var rightCard = BuildConsoleCard();

        if (isLandscape)
        {
            var leftLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MatchParent, 1.0f) { RightMargin = Dp(12) };
            var rightLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MatchParent, 1.18f);
            body.AddView(leftCard, leftLp);
            body.AddView(rightCard, rightLp);
        }
        else
        {
            var leftLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent) { BottomMargin = Dp(12) };
            var rightLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, 0, 1f);
            body.AddView(leftCard, leftLp);
            body.AddView(rightCard, rightLp);
        }

        _safeRoot.AddView(body, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, 0, 1f));
        _overlay.AddView(_safeRoot, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.MatchParent));

        UpdateProgressUi();
        UpdateCountersUi();
    }

    private LinearLayout BuildDashboardCard()
    {
        var card = new LinearLayout(_activity)
        {
            Orientation = Orientation.Vertical,
            Background = CreateCardDrawable(_palette.CardBg, _palette.CardBorder, 18)
        };
        card.SetPadding(Dp(18), Dp(16), Dp(18), Dp(16));

        // Phase pill
        _phaseBadge = CreatePill($"●  {HostStrings.Get("launch.phasePreparing")}", _palette.AccentPillBg, _palette.Accent, _palette.AccentPillBorder, 11.5f);
        var badgeLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(12)
        };
        card.AddView(_phaseBadge, badgeLp);

        // Current headline (mod name or status)
        _headlineText = new TextView(_activity)
        {
            Text = HostStrings.Get("launch.starting"),
            Typeface = Typeface.DefaultBold,
            Ellipsize = TextUtils.TruncateAt.End
        };
        _headlineText.SetSingleLine(true);
        _headlineText.SetTextSize(ComplexUnitType.Sp, 17f);
        _headlineText.SetTextColor(Color.ParseColor("#F8FAFC"));
        card.AddView(_headlineText, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(14)
        });

        // Progress row (sleek bar + percentage)
        var progressRow = new LinearLayout(_activity)
        {
            Orientation = Orientation.Horizontal
        };
        progressRow.SetGravity(GravityFlags.CenterVertical);

        _progressBar = new ProgressBar(_activity, null, Android.Resource.Attribute.ProgressBarStyleHorizontal)
        {
            Max = ProgressMax,
            Indeterminate = true
        };
        _progressBar.ProgressDrawable = CreateProgressDrawable();
        if (BlendMode.SrcIn != null)
            _progressBar.IndeterminateDrawable?.SetColorFilter(new BlendModeColorFilter(Color.ParseColor(_palette.Accent), BlendMode.SrcIn));
        progressRow.AddView(_progressBar, new LinearLayout.LayoutParams(0, Dp(8), 1f) { RightMargin = Dp(10) });

        _percentText = new TextView(_activity)
        {
            Text = "…",
            Typeface = Typeface.Monospace
        };
        _percentText.SetTextSize(ComplexUnitType.Sp, 12f);
        _percentText.SetTextColor(Color.ParseColor(_palette.Accent));
        progressRow.AddView(_percentText);

        card.AddView(progressRow, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(8)
        });

        // Sub-status counter
        _subStatusText = new TextView(_activity)
        {
            Text = HostStrings.Get("launch.isolated"),
            Ellipsize = TextUtils.TruncateAt.End
        };
        _subStatusText.SetSingleLine(true);
        _subStatusText.SetTextSize(ComplexUnitType.Sp, 12f);
        _subStatusText.SetTextColor(Color.ParseColor("#94A3B8"));
        card.AddView(_subStatusText, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(14)
        });

        // Metric pills row (elapsed / warnings / errors)
        var metricsRow = new LinearLayout(_activity)
        {
            Orientation = Orientation.Horizontal
        };
        _elapsedPill = CreatePill("00:00", "#1E293B", "#CBD5E1", "#334155", 11f);
        _warnPill = CreatePill(HostStrings.Format("launch.warnCount", 0), "#1E293B", "#94A3B8", "#334155", 11f);
        _errorPill = CreatePill(HostStrings.Format("launch.errorCount", 0), "#1E293B", "#94A3B8", "#334155", 11f);

        metricsRow.AddView(_elapsedPill, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent) { RightMargin = Dp(8) });
        metricsRow.AddView(_warnPill, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WrapContent, ViewGroup.LayoutParams.WrapContent) { RightMargin = Dp(8) });
        metricsRow.AddView(_errorPill);
        card.AddView(metricsRow);

        // Spacer pushes footer tip to bottom in landscape
        card.AddView(new View(_activity), new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, 0, 1f));

        var tip = new TextView(_activity)
        {
            Text = HostStrings.Get("launch.tipColdStart")
        };
        tip.SetTextSize(ComplexUnitType.Sp, 11f);
        tip.SetTextColor(Color.ParseColor("#64748B"));
        tip.SetPadding(0, Dp(10), 0, 0);
        card.AddView(tip);

        return card;
    }

    private LinearLayout BuildConsoleCard()
    {
        var card = new LinearLayout(_activity)
        {
            Orientation = Orientation.Vertical,
            Background = CreateCardDrawable(_palette.ConsoleBg, _palette.ConsoleBorder, 18)
        };
        card.SetPadding(Dp(14), Dp(12), Dp(14), Dp(12));

        var header = new LinearLayout(_activity)
        {
            Orientation = Orientation.Horizontal
        };
        header.SetGravity(GravityFlags.CenterVertical);

        var title = new TextView(_activity)
        {
            Text = HostStrings.Get("launch.consoleTitle"),
            Typeface = Typeface.DefaultBold
        };
        title.SetTextSize(ComplexUnitType.Sp, 12.5f);
        title.SetTextColor(Color.ParseColor("#CBD5E1"));
        header.AddView(title, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WrapContent, 1f));

        var livePill = CreatePill($"● {HostStrings.Get("launch.consoleRunning")}", "#102A1E", "#4ADE80", "#1B4332", 10.5f);
        header.AddView(livePill);
        card.AddView(header, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent)
        {
            BottomMargin = Dp(8)
        });

        var divider = new View(_activity);
        divider.SetBackgroundColor(Color.ParseColor("#1E2B45"));
        card.AddView(divider, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, Dp(1))
        {
            BottomMargin = Dp(8)
        });

        _consoleScroll = new ScrollView(_activity)
        {
            VerticalScrollBarEnabled = true
        };
        _consoleText = new TextView(_activity)
        {
            Typeface = Typeface.Monospace
        };
        _consoleText.SetTextSize(ComplexUnitType.Sp, 10.5f);
        _consoleText.SetTextColor(Color.ParseColor("#CBD5E1"));
        _consoleText.SetLineSpacing(Dp(2), 1.12f);
        _consoleScroll.AddView(_consoleText, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MatchParent, ViewGroup.LayoutParams.WrapContent));

        card.AddView(_consoleScroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MatchParent, 0, 1f));
        return card;
    }

    private void UpdateProgressUi()
    {
        if (_phaseBadge == null || _headlineText == null || _subStatusText == null || _progressBar == null || _percentText == null)
            return;

        string phaseLabel = _phase switch
        {
            1 => HostStrings.Get("launch.phaseMods"),
            2 => HostStrings.Get("launch.phaseContent"),
            3 => HostStrings.Get("launch.phaseReady"),
            _ => HostStrings.Get("launch.phasePreparing")
        };
        _phaseBadge.Text = $"●  {phaseLabel}";

        if (_phase == 1 && _totalMods > 0)
        {
            float ratio = Math.Clamp((float)_completedMods / _totalMods, 0f, 1f);
            // Mod init spans 15%..85% so content/audio has clean room to finish to 100%
            int scaled = (int)MathF.Round((0.15f + ratio * 0.70f) * ProgressMax);
            _progressBar.Indeterminate = false;
            _progressBar.SetProgress(scaled, true);
            _percentText.Text = $"{(int)MathF.Round(scaled * 100f / ProgressMax)}%";

            if (!string.IsNullOrEmpty(_currentDetail))
                _headlineText.Text = _currentDetail;
            _subStatusText.Text = _contentPacks > 0
                ? HostStrings.Format("launch.modProgressWithPacks", _completedMods, _totalMods, _contentPacks)
                : HostStrings.Format("launch.modProgress", _completedMods, _totalMods);
        }
        else if (_phase == 2)
        {
            _progressBar.Indeterminate = false;
            _progressBar.SetProgress(920, true);
            _percentText.Text = "92%";
            _headlineText.Text = HostStrings.Get("launch.phaseContent");
            if (_totalMods > 0)
            {
                _subStatusText.Text = _contentPacks > 0
                    ? HostStrings.Format("launch.modProgressWithPacks", _totalMods, _totalMods, _contentPacks)
                    : HostStrings.Format("launch.modProgress", _totalMods, _totalMods);
            }
        }
        else if (_phase == 3)
        {
            _progressBar.Indeterminate = false;
            _progressBar.SetProgress(ProgressMax, true);
            _percentText.Text = "100%";
            _headlineText.Text = HostStrings.Get("launch.startupReady");
        }
        else
        {
            _progressBar.Indeterminate = true;
            _percentText.Text = "…";
        }
    }

    private void UpdateCountersUi()
    {
        if (_warnPill != null)
        {
            _warnPill.Text = HostStrings.Format("launch.warnCount", _warnCount);
            if (_warnCount > 0)
            {
                _warnPill.SetTextColor(Color.ParseColor("#FBBF24"));
                _warnPill.Background = CreateCardDrawable("#2E2412", "#6B4E16", 999);
            }
        }

        if (_errorPill != null)
        {
            _errorPill.Text = HostStrings.Format("launch.errorCount", _errorCount);
            if (_errorCount > 0)
            {
                _errorPill.SetTextColor(Color.ParseColor("#FB7185"));
                _errorPill.Background = CreateCardDrawable("#31141E", "#6E233A", 999);
            }
        }
    }

    private void ScheduleConsoleFlush()
    {
        if (_consoleFlushScheduled || _dismissed) return;
        _consoleFlushScheduled = true;
        _consoleFlushRunnable ??= new Java.Lang.Runnable(FlushConsoleLogs);
        _uiHandler.PostDelayed(_consoleFlushRunnable, 80);
    }

    private void FlushConsoleLogs()
    {
        _consoleFlushScheduled = false;
        if (_dismissed || _consoleText == null || _consoleScroll == null) return;

        (string Time, int Severity, string Text)[] snapshot;
        lock (_logLock)
            snapshot = _logRing.ToArray();

        var sb = new SpannableStringBuilder();
        Color timeColor = Color.ParseColor("#64748B");
        Color infoColor = Color.ParseColor("#CBD5E1");
        Color warnColor = Color.ParseColor("#FBBF24");
        Color errColor = Color.ParseColor("#FB7185");

        for (int i = 0; i < snapshot.Length; i++)
        {
            var (time, sev, text) = snapshot[i];
            if (i > 0) sb.Append('\n');

            int timeStart = sb.Length();
            sb.Append(time);
            sb.Append(' ');
            sb.SetSpan(new ForegroundColorSpan(timeColor), timeStart, sb.Length(), SpanTypes.ExclusiveExclusive);

            int msgStart = sb.Length();
            sb.Append(text);
            Color msgColor = sev >= 2 ? errColor : sev == 1 ? warnColor : infoColor;
            sb.SetSpan(new ForegroundColorSpan(msgColor), msgStart, sb.Length(), SpanTypes.ExclusiveExclusive);
        }

        _consoleText.SetText(sb, TextView.BufferType.Spannable);
        _consoleScroll.Post(() => _consoleScroll?.FullScroll(FocusSearchDirection.Down));
    }

    private void StartElapsedTimer()
    {
        if (_timerRunning || _dismissed) return;
        _timerRunning = true;
        _timerTickRunnable ??= new Java.Lang.Runnable(() =>
        {
            if (_dismissed || !_timerRunning) return;
            if (_elapsedPill != null)
            {
                var elapsed = _stopwatch.Elapsed;
                _elapsedPill.Text = $"{(int)elapsed.TotalMinutes:00}:{elapsed.Seconds:00}";
            }
            _uiHandler.PostDelayed(_timerTickRunnable!, 1000);
        });
        _uiHandler.PostDelayed(_timerTickRunnable, 1000);
    }

    private void StopTimers()
    {
        _timerRunning = false;
        _consoleFlushScheduled = false;
        _uiHandler.RemoveCallbacksAndMessages(null);
    }

    private TextView CreatePill(string text, string fillHex, string textHex, string borderHex, float sp)
    {
        var tv = new TextView(_activity)
        {
            Text = text,
            Background = CreateCardDrawable(fillHex, borderHex, 999)
        };
        tv.SetTextSize(ComplexUnitType.Sp, sp);
        tv.SetTextColor(Color.ParseColor(textHex));
        tv.SetPadding(Dp(10), Dp(4), Dp(10), Dp(4));
        return tv;
    }

    private GradientDrawable CreateCardDrawable(string fillHex, string borderHex, int radiusDp)
    {
        var d = new GradientDrawable();
        d.SetShape(ShapeType.Rectangle);
        d.SetColor(Color.ParseColor(fillHex));
        d.SetCornerRadius(Dp(radiusDp));
        d.SetStroke(Dp(1), Color.ParseColor(borderHex));
        return d;
    }

    private LayerDrawable CreateProgressDrawable()
    {
        var track = new GradientDrawable();
        track.SetShape(ShapeType.Rectangle);
        track.SetColor(Color.ParseColor("#24324E"));
        track.SetCornerRadius(Dp(999));

        var fill = new GradientDrawable(
            GradientDrawable.Orientation.LeftRight,
            [Color.ParseColor(_palette.AccentEnd).ToArgb(), Color.ParseColor(_palette.Accent).ToArgb()]);
        fill.SetShape(ShapeType.Rectangle);
        fill.SetCornerRadius(Dp(999));

        var clip = new ClipDrawable(fill, GravityFlags.Left, ClipDrawableOrientation.Horizontal);
        var layer = new LayerDrawable([track, clip]);
        layer.SetId(0, Android.Resource.Id.Background);
        layer.SetId(1, Android.Resource.Id.Progress);
        return layer;
    }

    private int Dp(int dp)
    {
        float density = _activity.Resources?.DisplayMetrics?.Density ?? 2.5f;
        return (int)MathF.Round(dp * density);
    }

    private sealed class SafeInsetListener(LinearLayout target, int baseH, int baseV) : Java.Lang.Object, View.IOnApplyWindowInsetsListener
    {
        public WindowInsets OnApplyWindowInsets(View? v, WindowInsets? insets)
        {
            if (insets == null) return insets!;
            int left = 0, top = 0, right = 0, bottom = 0;
            if (Build.VERSION.SdkInt >= BuildVersionCodes.R)
            {
                var safe = insets.GetInsets(WindowInsets.Type.DisplayCutout() | WindowInsets.Type.SystemBars());
                if (safe != null)
                {
                    left = safe.Left;
                    top = safe.Top;
                    right = safe.Right;
                    bottom = safe.Bottom;
                }
            }
            else if (Build.VERSION.SdkInt >= BuildVersionCodes.P && insets.DisplayCutout is { } cutout)
            {
                left = cutout.SafeInsetLeft;
                top = cutout.SafeInsetTop;
                right = cutout.SafeInsetRight;
                bottom = cutout.SafeInsetBottom;
            }
            target.SetPadding(baseH + left, baseV + top, baseH + right, baseV + bottom);
            return insets;
        }
    }
}
