using Android.App;
using Android.Content;
using Android.Content.PM;
using Android.OS;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

[Service(Name = "org.qbhx.resdwlauncher.DownloadKeepAliveService", Exported = false)]
public sealed class DownloadKeepAliveService : Service
{
    private const int ProgressNotificationId = 24701;
    private const int DoneNotificationId = 24702;
    internal const int NotificationPermissionRequestCode = 4011;
    private const string ChannelId = "mod-downloads";
    private const string LiveChannelId = "mod-downloads-live";
    private const string ActionCancelAll = "org.qbhx.resdwlauncher.CANCEL_DOWNLOADS";
    private const string ActionDismissDone = "org.qbhx.resdwlauncher.DISMISS_DOWNLOAD_DONE";
    private const string ExtraOpenModDownloads = "resdw_open_mod_downloads";
    private static int _permissionRequestedThisSession;

    private static PendingIntent? BuildOpenDownloadsPendingIntent(int requestCode)
    {
        var launchIntent = App.PackageManager?.GetLaunchIntentForPackage(App.PackageName!);
        if (launchIntent == null) return null;
        launchIntent.AddFlags(ActivityFlags.SingleTop | ActivityFlags.ClearTop);
        launchIntent.PutExtra(ExtraOpenModDownloads, true);
        return PendingIntent.GetActivity(App, requestCode, launchIntent, PendingIntentFlags.Immutable | PendingIntentFlags.UpdateCurrent);
    }

    private static Context App => Application.Context;
    private static NotificationManager Manager => (NotificationManager)App.GetSystemService(NotificationService)!;
    private static volatile DownloadNotificationState? _current;
    private static volatile DownloadKeepAliveService? _instance;
    private static volatile bool _showingCompletedLive;
    private static int _completedLiveSeq;

    internal sealed record DownloadNotificationState(int ActiveCount, string CurrentFileName, int ProgressPercent);

    private static string ActiveProgressChannelId =>
        (int)Build.VERSION.SdkInt >= 36 ? LiveChannelId : ChannelId;

    private static void EnsureChannel()
    {
        if (Build.VERSION.SdkInt >= BuildVersionCodes.O)
        {
            Manager.CreateNotificationChannel(new NotificationChannel(
                ChannelId,
                HostStrings.Get("download.channel"),
                NotificationImportance.Low));

            // Android 16+ Live Updates require a non-LOW importance channel (keep silent to avoid chimes).
            if ((int)Build.VERSION.SdkInt >= 36)
            {
                var liveChannel = new NotificationChannel(
                    LiveChannelId,
                    HostStrings.Get("download.channel"),
                    NotificationImportance.Default);
                liveChannel.SetSound(null, null);
                liveChannel.EnableVibration(false);
                Manager.CreateNotificationChannel(liveChannel);
            }
        }
    }

    internal static void EnsureNotificationPermissionRequested(Activity? activity)
    {
        if (activity == null || !OperatingSystem.IsAndroidVersionAtLeast(33))
            return;
        try
        {
            if (activity.CheckSelfPermission(Android.Manifest.Permission.PostNotifications) == Permission.Granted)
                return;
            if (Interlocked.CompareExchange(ref _permissionRequestedThisSession, 1, 0) != 0)
                return;
            activity.RunOnUiThread(() =>
            {
                if (activity.IsDestroyed || activity.IsFinishing) return;
                try
                {
                    activity.RequestPermissions([Android.Manifest.Permission.PostNotifications], NotificationPermissionRequestCode);
                }
                catch { }
            });
        }
        catch { }
    }

    internal static void RefreshActiveNotification()
    {
        var state = _current;
        if (state == null) return;
        try
        {
            EnsureChannel();
            Manager.Notify(ProgressNotificationId, BuildProgressNotification(state));
        }
        catch { }
    }

    internal static void UpdateProgress(int activeCount, string currentFileName, int progressPercent)
    {
        if (activeCount <= 0)
        {
            End();
            return;
        }

        _showingCompletedLive = false;
        var next = new DownloadNotificationState(activeCount, currentFileName, Math.Clamp(progressPercent, 0, 100));
        var previous = _current;
        _current = next;

        try
        {
            if (previous == null)
            {
                if (Build.VERSION.SdkInt >= BuildVersionCodes.O)
                    App.StartForegroundService(new Intent(App, typeof(DownloadKeepAliveService)));
                else
                    App.StartService(new Intent(App, typeof(DownloadKeepAliveService)));
            }
            else if (previous.ActiveCount != next.ActiveCount
                || previous.ProgressPercent != next.ProgressPercent
                || !string.Equals(previous.CurrentFileName, next.CurrentFileName, StringComparison.Ordinal))
            {
                Manager.Notify(ProgressNotificationId, BuildProgressNotification(next));
            }
        }
        catch { }
    }

    /// <summary>
    /// On Android 16+ (API 36+), smoothly transitions the active Live Update capsule to a 100%
    /// completed live notification (dismissible, detached from FGS) instead of abruptly removing
    /// the capsule and replacing it with a plain notification. On Android 15 and below, keeps the
    /// standard completion notification behavior.
    /// </summary>
    internal static void CompleteDownload(string fileName, string savedPath, bool hasMoreActive)
    {
        if (!hasMoreActive && (int)Build.VERSION.SdkInt >= 36)
        {
            _current = null;
            _showingCompletedLive = true;
            int seq = Interlocked.Increment(ref _completedLiveSeq);
            try
            {
                if (_instance is { } svc)
                {
                    try { svc.StopForeground(StopForegroundFlags.Detach); } catch { }
                    try { svc.StopSelf(); } catch { }
                }
                App.StopService(new Intent(App, typeof(DownloadKeepAliveService)));
                Manager.Notify(ProgressNotificationId, BuildCompletedLiveNotification(fileName, savedPath));

                // Keep the completed Live Update capsule visible for 15s, then auto-dismiss if untouched.
                _ = Task.Run(async () =>
                {
                    await Task.Delay(TimeSpan.FromSeconds(15));
                    if (_showingCompletedLive && Volatile.Read(ref _completedLiveSeq) == seq && _current == null)
                    {
                        _showingCompletedLive = false;
                        try { Manager.Cancel(ProgressNotificationId); } catch { }
                    }
                });
                return;
            }
            catch
            {
                _showingCompletedLive = false;
            }
        }

        NotifyCompleted(fileName, savedPath);
        if (!hasMoreActive)
            End(forceRemove: true);
    }

    internal static void NotifyCompleted(string fileName, string savedPath)
    {
        try
        {
            EnsureChannel();
            using var builder = new Notification.Builder(App, ChannelId);
            builder.SetSmallIcon(Android.Resource.Drawable.StatSysDownloadDone);
            builder.SetContentTitle(HostStrings.Get("download.notifyDoneTitle"));
            builder.SetContentText(HostStrings.Format("download.notifyDoneBody", fileName, savedPath));
            builder.SetAutoCancel(true);
            var pi = BuildOpenDownloadsPendingIntent(24702);
            if (pi != null) builder.SetContentIntent(pi);
            Manager.Notify(DoneNotificationId, builder.Build());
        }
        catch { }
    }

    internal static void End(bool forceRemove = false)
    {
        _current = null;
        if (!forceRemove && _showingCompletedLive)
        {
            // Keep the completed Android 16+ Live Update capsule visible until the user taps or dismisses it.
            try
            {
                if (_instance is { } svc)
                {
                    try { svc.StopForeground(StopForegroundFlags.Detach); } catch { }
                    try { svc.StopSelf(); } catch { }
                }
                App.StopService(new Intent(App, typeof(DownloadKeepAliveService)));
            }
            catch { }
            return;
        }

        _showingCompletedLive = false;
        try
        {
            if (_instance is { } svc)
            {
                try { svc.StopForeground(StopForegroundFlags.Remove); } catch { }
                try { svc.StopSelf(); } catch { }
            }
            App.StopService(new Intent(App, typeof(DownloadKeepAliveService)));
            Manager.Cancel(ProgressNotificationId);
        }
        catch { }
    }

    private static Notification BuildProgressNotification(DownloadNotificationState state)
    {
        EnsureChannel();
        var cancelIntent = new Intent(App, typeof(DownloadKeepAliveService)).SetAction(ActionCancelAll);
        var cancelPi = PendingIntent.GetService(App, 24701, cancelIntent, PendingIntentFlags.Immutable | PendingIntentFlags.UpdateCurrent);

        string title = state.ActiveCount > 1
            ? HostStrings.Format("download.notifyMultiTitle", state.ActiveCount)
            : HostStrings.Get("download.notifySingleTitle");
        string body = state.ProgressPercent > 0
            ? $"{state.CurrentFileName} · {state.ProgressPercent}%"
            : state.CurrentFileName;

        using var builder = new Notification.Builder(App, ActiveProgressChannelId);
        builder.SetSmallIcon(Android.Resource.Drawable.StatSysDownload);
        builder.SetContentTitle(title);
        builder.SetContentText(body);
        builder.SetCategory(Notification.CategoryProgress);
        builder.SetOnlyAlertOnce(true);
        builder.SetOngoing(true);
        if (Build.VERSION.SdkInt >= BuildVersionCodes.S)
            builder.SetForegroundServiceBehavior((int)NotificationForegroundService.Immediate);
        builder.AddAction(Android.Resource.Drawable.IcMenuCloseClearCancel, HostStrings.Get("browser.cancel"), cancelPi);

        bool appliedLiveUpdate = (int)Build.VERSION.SdkInt >= 36 && TryApplyAndroid16LiveUpdate(builder, state.ProgressPercent, null);
        if (!appliedLiveUpdate)
            builder.SetProgress(100, state.ProgressPercent, state.ProgressPercent <= 0);

        var pi = BuildOpenDownloadsPendingIntent(24700);
        if (pi != null) builder.SetContentIntent(pi);

        return builder.Build();
    }

    private static Notification BuildCompletedLiveNotification(string fileName, string savedPath)
    {
        EnsureChannel();
        using var builder = new Notification.Builder(App, ActiveProgressChannelId);
        builder.SetSmallIcon(Android.Resource.Drawable.StatSysDownloadDone);
        builder.SetContentTitle(HostStrings.Get("download.notifyDoneTitle"));
        builder.SetContentText(HostStrings.Format("download.notifyDoneBody", fileName, savedPath));
        builder.SetCategory(Notification.CategoryProgress);
        builder.SetOnlyAlertOnce(true);
        // Android 16+ Live Updates require ongoing=true to remain promoted as a status-bar capsule.
        builder.SetOngoing(true);
        builder.SetAutoCancel(true);

        var dismissIntent = new Intent(App, typeof(DownloadKeepAliveService)).SetAction(ActionDismissDone);
        var dismissPi = PendingIntent.GetService(App, 24703, dismissIntent, PendingIntentFlags.Immutable | PendingIntentFlags.UpdateCurrent);
        builder.AddAction(Android.Resource.Drawable.IcMenuCloseClearCancel, HostStrings.Get("browser.close"), dismissPi);

        bool appliedLive = TryApplyAndroid16LiveUpdate(builder, 100, HostStrings.Get("download.liveDoneChip"));
        if (!appliedLive)
            builder.SetProgress(100, 100, false);

        var pi = BuildOpenDownloadsPendingIntent(24702);
        if (pi != null) builder.SetContentIntent(pi);

        return builder.Build();
    }

    /// <summary>
    /// Applies Android 16 (API 36+) native Live Updates (Notification.ProgressStyle +
    /// setRequestPromotedOngoing + setShortCriticalText) via Java reflection so the app
    /// keeps targeting API 35 cleanly while rendering native live progress on Android 16+.
    /// Falls back cleanly to standard progress notifications on any error.
    /// </summary>
    private static bool TryApplyAndroid16LiveUpdate(Notification.Builder builder, int progressPercent, string? chipOverride)
    {
        try
        {
            var progressStyleClass = Java.Lang.Class.ForName("android.app.Notification$ProgressStyle");
            var styleObj = progressStyleClass?.GetDeclaredConstructor()?.NewInstance();
            if (progressStyleClass == null || styleObj == null)
                return false;

            var setStyledByProgress = progressStyleClass.GetMethod("setStyledByProgress", Java.Lang.Boolean.Type!);
            setStyledByProgress?.Invoke(styleObj, Java.Lang.Boolean.True!);

            if (progressPercent <= 0)
            {
                var setIndeterminate = progressStyleClass.GetMethod("setProgressIndeterminate", Java.Lang.Boolean.Type!);
                setIndeterminate?.Invoke(styleObj, Java.Lang.Boolean.True!);
            }
            else
            {
                var setIndeterminate = progressStyleClass.GetMethod("setProgressIndeterminate", Java.Lang.Boolean.Type!);
                setIndeterminate?.Invoke(styleObj, Java.Lang.Boolean.False!);
                var setProgress = progressStyleClass.GetMethod("setProgress", Java.Lang.Integer.Type!);
                setProgress?.Invoke(styleObj, Java.Lang.Integer.ValueOf(progressPercent));
            }

            if (styleObj is Notification.Style nativeStyle)
                builder.SetStyle(nativeStyle);
            else
                return false;

            var builderClass = builder.Class;
            try
            {
                var setPromoted = builderClass.GetMethod("setRequestPromotedOngoing", Java.Lang.Boolean.Type!);
                setPromoted?.Invoke(builder, Java.Lang.Boolean.True!);
            }
            catch
            {
                var extras = new Bundle();
                extras.PutBoolean("android.requestPromotedOngoing", true);
                builder.AddExtras(extras);
            }

            try
            {
                var setShortText = builderClass.GetMethod("setShortCriticalText", Java.Lang.Class.FromType(typeof(Java.Lang.ICharSequence)));
                string chipText = !string.IsNullOrWhiteSpace(chipOverride)
                    ? chipOverride
                    : (progressPercent > 0 ? $"{progressPercent}%" : "...");
                setShortText?.Invoke(builder, new Java.Lang.String(chipText));
            }
            catch { }

            return true;
        }
        catch
        {
            return false;
        }
    }

    public override StartCommandResult OnStartCommand(Intent? intent, StartCommandFlags flags, int startId)
    {
        _instance = this;

        if (intent?.Action == ActionCancelAll)
        {
            ModDownloadService.CancelAllActive();
            _showingCompletedLive = false;
            try { StopForeground(StopForegroundFlags.Remove); } catch { }
            try { Manager.Cancel(ProgressNotificationId); } catch { }
            StopSelf(startId);
            return StartCommandResult.NotSticky;
        }

        if (intent?.Action == ActionDismissDone)
        {
            _showingCompletedLive = false;
            try { StopForeground(StopForegroundFlags.Remove); } catch { }
            try { Manager.Cancel(ProgressNotificationId); } catch { }
            StopSelf(startId);
            return StartCommandResult.NotSticky;
        }

        if (_current is not { } state)
        {
            // Satisfy startForegroundService contract first, then immediately remove the live notification.
            try
            {
                StartForeground(ProgressNotificationId, BuildProgressNotification(new DownloadNotificationState(1, "", 100)));
                StopForeground(StopForegroundFlags.Remove);
                Manager.Cancel(ProgressNotificationId);
            }
            catch { }
            StopSelf(startId);
        }
        else
        {
            StartForeground(ProgressNotificationId, BuildProgressNotification(state));
        }
        return StartCommandResult.NotSticky;
    }

    public override void OnDestroy()
    {
        if (ReferenceEquals(_instance, this))
            _instance = null;
        if (_showingCompletedLive)
        {
            try { StopForeground(StopForegroundFlags.Detach); } catch { }
        }
        else
        {
            try { StopForeground(StopForegroundFlags.Remove); } catch { }
            try { Manager.Cancel(ProgressNotificationId); } catch { }
        }
        base.OnDestroy();
    }

    public override IBinder? OnBind(Intent? intent) => null;
}
