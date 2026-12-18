using Android.App;
using Android.Content;
using Android.OS;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

[Service(Name = "org.qbhx.resdwlauncher.CoopKeepAliveService", Exported = false)]
public sealed class CoopKeepAliveService : Service
{
    private const int NotificationId = 24642;
    private const string Channel = "remote-coop";
    private const string Disconnect = "org.qbhx.resdwlauncher.DISCONNECT";
    private static Context App => Application.Context;
    private static NotificationManager Manager => (NotificationManager)App.GetSystemService(NotificationService)!;
    private static volatile CoopSession? _current;

    private static Intent StopIntent(Context context, Guid id) =>
        new Intent(context, typeof(CoopKeepAliveService)).SetAction(Disconnect).PutExtra("session", id.ToString());

    internal static void RequestDisconnect(Context context, Guid id)
    {
        try { context.StartService(StopIntent(context, id)); }
        catch (Java.Lang.IllegalStateException) { /* Service already gone and app backgrounded. */ }
    }

    internal static void Update(CoopSession session)
    {
        var previous = _current;
        _current = session;
        if (previous == null)
            App.StartForegroundService(new Intent(App, typeof(CoopKeepAliveService)));
        else if (previous.State != session.State || previous.Transport != session.Transport || previous.RttMs != session.RttMs)
            Manager.Notify(NotificationId, BuildNotification(session));
    }

    internal static void End()
    {
        _current = null;
        App.StopService(new Intent(App, typeof(CoopKeepAliveService)));
        Manager.Cancel(NotificationId);
    }

    private static Notification BuildNotification(CoopSession session)
    {
        Manager.CreateNotificationChannel(new NotificationChannel(Channel, HostStrings.Get("coop.channel"),
            NotificationImportance.Low));
        var action = PendingIntent.GetService(App, session.SessionId.GetHashCode(), StopIntent(App, session.SessionId),
            PendingIntentFlags.Immutable | PendingIntentFlags.UpdateCurrent);
        string detail = HostStrings.Get("coop." + (session.Transport ?? session.State));
        if (session.RttMs.HasValue) detail += $" · {session.RttMs} ms";
        using var builder = new Notification.Builder(App, Channel);
        builder.SetSmallIcon(Android.Resource.Drawable.StatSysUploadDone);
        builder.SetContentTitle(HostStrings.Format("coop.room", session.RoomDisplayCode));
        builder.SetContentText(detail);
        builder.SetOnlyAlertOnce(true);
        builder.SetOngoing(true);
        builder.AddAction(Android.Resource.Drawable.IcMenuCloseClearCancel, HostStrings.Get("coop.disconnect"), action);
        return builder.Build();
    }

    public override StartCommandResult OnStartCommand(Intent? intent, StartCommandFlags flags, int startId)
    {
        if (_current is not { } session)
            StopSelf(startId);
        else if (intent?.Action == Disconnect)
        {
            if (Guid.TryParse(intent.GetStringExtra("session"), out var id))
                _ = Task.Run(() => RemoteCoopService.Disconnect(id));
        }
        else
            StartForeground(NotificationId, BuildNotification(session));
        return StartCommandResult.NotSticky;
    }

    public override IBinder? OnBind(Intent? intent) => null;
}
