using Android.App;
using Android.Content;
using Android.OS;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Receives external ACTION_SEND / ACTION_VIEW archive intents from QQ, WeChat, or file managers
/// and forwards them to LauncherActivity for atomic mod/save installation.
/// </summary>
[Activity(
    Name = "org.qbhx.resdwlauncher.SharedArchiveImportActivity",
    Exported = true,
    LaunchMode = Android.Content.PM.LaunchMode.SingleTask,
    NoHistory = true,
    Theme = "@style/AppTheme")]
public class SharedArchiveImportActivity : Activity
{
    protected override void OnCreate(Bundle? savedInstanceState)
    {
        base.OnCreate(savedInstanceState);

        var uris = new List<Android.Net.Uri>();
        if (Intent?.Action == Intent.ActionSendMultiple)
        {
            var list = Intent.GetParcelableArrayListExtra(Intent.ExtraStream);
            if (list != null)
            {
                foreach (var item in list)
                {
                    if (item is Android.Net.Uri u) uris.Add(u);
                }
            }
        }
        else
        {
            Android.Net.Uri? uri = Intent?.Data;
            if (uri == null && Intent?.Action == Intent.ActionSend)
            {
                uri = Intent.GetParcelableExtra(Intent.ExtraStream) as Android.Net.Uri;
            }
            if (uri != null) uris.Add(uri);
        }

        var forward = new Intent();
        forward.SetClassName(PackageName!, "org.qbhx.resdwlauncher.FlutterLauncherActivity");
        forward.AddFlags(ActivityFlags.NewTask | ActivityFlags.SingleTop | ActivityFlags.ClearTop);
        if (uris.Count > 0)
        {
            forward.PutStringArrayListExtra("shared_archive_uris", uris.Select(u => u.ToString()!).ToList());
            forward.AddFlags(ActivityFlags.GrantReadUriPermission);
            forward.SetData(uris[0]);
            var clip = ClipData.NewRawUri("shared_archives", uris[0]);
            for (int i = 1; i < uris.Count; i++)
                clip?.AddItem(new ClipData.Item(uris[i]));
            forward.ClipData = clip;
        }

        StartActivity(forward);
        Finish();
    }
}
