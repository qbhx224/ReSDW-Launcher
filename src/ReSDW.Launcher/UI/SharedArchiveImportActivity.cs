using Android.App;
using Android.Content;
using Android.OS;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Receives external ACTION_SEND / ACTION_VIEW archive intents from QQ, WeChat, or file managers
/// and forwards them to LauncherActivity for atomic mod/save installation.
/// </summary>
[Activity(
    Name = "com.resdw.launcher.SharedArchiveImportActivity",
    Exported = true,
    LaunchMode = Android.Content.PM.LaunchMode.SingleTask,
    NoHistory = true,
    Theme = "@style/AppTheme")]
public class SharedArchiveImportActivity : Activity
{
    protected override void OnCreate(Bundle? savedInstanceState)
    {
        base.OnCreate(savedInstanceState);

        Android.Net.Uri? uri = Intent?.Data;
        if (uri == null && Intent?.Action == Intent.ActionSend)
        {
            uri = Intent.GetParcelableExtra(Intent.ExtraStream) as Android.Net.Uri;
        }

        var forward = new Intent();
        forward.SetClassName(PackageName!, "com.resdw.launcher.FlutterLauncherActivity");
        forward.AddFlags(ActivityFlags.NewTask | ActivityFlags.SingleTop | ActivityFlags.ClearTop);
        if (uri != null)
        {
            forward.PutExtra("shared_archive_uri", uri.ToString());
            forward.AddFlags(ActivityFlags.GrantReadUriPermission);
            forward.SetData(uri);
        }

        StartActivity(forward);
        Finish();
    }
}
