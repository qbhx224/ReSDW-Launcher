using Android.App;
using Android.Content;
using Android.Widget;
using Newtonsoft.Json;
using ReSDW.Launcher.Game;
using ReSDW.Launcher.UI.Rpc;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Centralized Android platform operations for all domain RPC handlers:
/// FileProvider sharing, clipboard, external URL launch, SAF pickers, game launch intent,
/// system bar sync, and structured EventChannel emissions.
/// </summary>
public sealed class AndroidPlatformBridge
{
    public const int RequestPickModArchive = 4001;
    public const int RequestPickSaveArchive = 4002;
    public const int RequestPickModFixArchive = 4003;
    public const int RequestPickSmapiArchive = 4004;
    public const int RequestPickModProfile = 4005;

    private readonly ILauncherUiHost _host;

    public AndroidPlatformBridge(ILauncherUiHost host)
    {
        _host = host;
    }

    public Activity HostActivity => _host.HostActivity;

    public void StartSafPicker(int requestCode) => _host.StartSafPicker(requestCode);

    public void ApplySystemBarStyle(bool isDark, string backgroundHex) =>
        _host.ApplySystemBarStyle(isDark, backgroundHex);

    public void ShareFile(string filePath, string fileName, string mimeType, string chooserTitle)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var javaFile = new Java.IO.File(filePath);
            var uri = AndroidX.Core.Content.FileProvider.GetUriForFile(
                act, $"{act.PackageName}.fileprovider", javaFile);
            var shareIntent = new Intent(Intent.ActionSend);
            shareIntent.SetType(mimeType);
            shareIntent.PutExtra(Intent.ExtraStream, uri);
            shareIntent.PutExtra(Intent.ExtraSubject, fileName);
            shareIntent.PutExtra(Intent.ExtraTitle, fileName);
            shareIntent.ClipData = ClipData.NewRawUri(fileName, uri);
            shareIntent.AddFlags(ActivityFlags.GrantReadUriPermission);
            var chooser = Intent.CreateChooser(shareIntent, chooserTitle);
            chooser?.AddFlags(ActivityFlags.GrantReadUriPermission);
            act.StartActivity(chooser);
        });
    }

    public void CopyToClipboard(string text)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var cm = act.GetSystemService(Context.ClipboardService) as ClipboardManager;
            if (cm != null) cm.PrimaryClip = ClipData.NewPlainText("ReSDW", text);
        });
    }

    public void OpenUrl(string url)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var intent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(url));
            intent.AddFlags(ActivityFlags.NewTask);
            act.StartActivity(intent);
        });
    }

    public Task<bool> TryLaunchAppOrOpenUrlAsync(string packageName, string fallbackUrl)
    {
        var act = _host.HostActivity;
        var tcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        act.RunOnUiThread(() =>
        {
            try
            {
                if (!string.IsNullOrWhiteSpace(packageName))
                {
                    var launchIntent = act.PackageManager?.GetLaunchIntentForPackage(packageName);
                    if (launchIntent != null)
                    {
                        launchIntent.AddFlags(ActivityFlags.NewTask);
                        act.StartActivity(launchIntent);
                        tcs.TrySetResult(true);
                        return;
                    }
                }

                var browserIntent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(fallbackUrl));
                browserIntent.AddFlags(ActivityFlags.NewTask);
                act.StartActivity(browserIntent);
                tcs.TrySetResult(false);
            }
            catch (Exception ex)
            {
                tcs.TrySetException(ex);
            }
        });
        return tcs.Task;
    }

    public bool CanRequestPackageInstalls()
    {
        if (!OperatingSystem.IsAndroidVersionAtLeast(26)) return true;
        return _host.HostActivity.PackageManager?.CanRequestPackageInstalls() ?? false;
    }

    public void OpenInstallUnknownAppsSettings()
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            if (OperatingSystem.IsAndroidVersionAtLeast(26))
            {
                var uri = Android.Net.Uri.Parse($"package:{act.PackageName}");
                var intent = new Intent(Android.Provider.Settings.ActionManageUnknownAppSources, uri);
                intent.AddFlags(ActivityFlags.NewTask);
                act.StartActivity(intent);
            }
        });
    }

    public void InstallApk(string apkPath)
    {
        if (!File.Exists(apkPath))
            throw new FileNotFoundException(HostStrings.Get("platform.missingApk"), apkPath);

        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var javaFile = new Java.IO.File(apkPath);
            var uri = AndroidX.Core.Content.FileProvider.GetUriForFile(
                act, $"{act.PackageName}.fileprovider", javaFile);
            var intent = new Intent(Intent.ActionView);
            intent.SetDataAndType(uri, "application/vnd.android.package-archive");
            intent.AddFlags(ActivityFlags.GrantReadUriPermission | ActivityFlags.NewTask);
            act.StartActivity(intent);
        });
    }

    public Task LaunchSmapiGameAsync(string modsPath)
    {
        var act = _host.HostActivity;
        var completion = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        act.RunOnUiThread(() =>
        {
            try
            {
                if (act.IsFinishing || act.IsDestroyed)
                    throw new InvalidOperationException(HostStrings.Get("platform.closed"));
                using var intent = new Intent(act, typeof(SMAPIActivity));
                intent.PutExtra("mods-path", modsPath);
                intent.AddFlags(ActivityFlags.NewTask);
                act.StartActivity(intent);
                completion.SetResult();
            }
            catch (Exception ex)
            {
                completion.SetException(ex);
            }
        });
        return completion.Task;
    }

    public void ShowToast(string message)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() => Toast.MakeText(act, message, ToastLength.Short)?.Show());
    }

    public void EmitEvent(string name, object? payload = null)
    {
        string json = payload == null ? "{}" : JsonConvert.SerializeObject(payload);
        _host.EmitEvent(name, json);
    }

    public void EmitRefresh()
    {
        SystemRpcHandler.InvalidateStartupPrewarm();
        _host.EmitEvent("refresh", "{}");
    }

    public void EmitToast(string message, string code = "INFO") =>
        EmitEvent("toast", new { code, message });

    public void EmitProgress(string stage, string message, int percent, bool done = false, string? error = null, string? code = null) =>
        EmitEvent("launchProgress", new { code = code ?? stage.ToUpperInvariant(), stage, message, percent, done, error });

    public void EmitDownloadProgress(string targetId, string message, int percent, bool done = false, string? code = null) =>
        EmitEvent("downloadProgress", new { code = code ?? "DOWNLOAD_PROGRESS", targetId, message, percent, done });

    public void EmitImportProgress(
        string stage,
        string message,
        int percent,
        int fileIndex,
        int totalFiles,
        string? fileName = null,
        int extractedEntries = 0,
        int totalEntries = 0,
        bool done = false) =>
        EmitEvent("importProgress", new
        {
            code = "IMPORT_PROGRESS",
            stage,
            message,
            percent,
            fileIndex,
            totalFiles,
            fileName = fileName ?? string.Empty,
            extractedEntries,
            totalEntries,
            done
        });

    public void EmitSystemThemeChanged()
    {
        try
        {
            var payload = DynamicColorExtractor.GetSystemThemePayload(_host.HostActivity);
            EmitEvent("systemThemeChanged", payload);
        }
        catch { }
    }
}
