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
    public const int RequestPickSmapiArchive = 4004;
    public const int RequestPickModProfile = 4005;
    public const int RequestPickModOverlay = 4006;
    public const int RequestPickPortraitPack = 4007;
    public const int RequestPickModTranslation = 4008;
    public const int RequestPickDownloadDir = 4009;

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

    public void OpenModBrowser(string url, string? title = null, string? themeJson = null)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var intent = new Intent(act, typeof(ModBrowserActivity));
            intent.PutExtra(ModBrowserActivity.ExtraUrl, url);
            if (!string.IsNullOrWhiteSpace(title))
                intent.PutExtra(ModBrowserActivity.ExtraTitle, title);
            if (!string.IsNullOrWhiteSpace(themeJson))
                intent.PutExtra(ModBrowserActivity.ExtraThemeJson, themeJson);
            act.StartActivity(intent);
        });
    }

    public void OpenModDownloads()
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var intent = new Intent();
            intent.SetClassName(act, "org.qbhx.resdwlauncher.ModDownloadsActivity");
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

    public Task<bool> TryOpenAlipayQrAsync(string qrUrl)
    {
        var act = _host.HostActivity;
        var tcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        act.RunOnUiThread(() =>
        {
            try
            {
                string schemeUrl = $"alipays://platformapi/startapp?saId=10000007&qrcode={Uri.EscapeDataString(qrUrl)}";
                var schemeIntent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(schemeUrl));
                schemeIntent.AddFlags(ActivityFlags.NewTask);
                try
                {
                    if (act.PackageManager != null && schemeIntent.ResolveActivity(act.PackageManager) != null)
                    {
                        act.StartActivity(schemeIntent);
                        tcs.TrySetResult(true);
                        return;
                    }
                }
                catch { }

                var fallbackIntent = new Intent(Intent.ActionView, Android.Net.Uri.Parse(qrUrl));
                fallbackIntent.AddFlags(ActivityFlags.NewTask);
                act.StartActivity(fallbackIntent);
                tcs.TrySetResult(false);
            }
            catch (Exception ex)
            {
                tcs.TrySetException(ex);
            }
        });
        return tcs.Task;
    }

    public Task<bool> SaveImageToGalleryAndMaybeOpenWeChatScanAsync(byte[] imageBytes, string fileName, string mimeType, bool openWeChatScan)
    {
        var act = _host.HostActivity;
        var tcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        act.RunOnUiThread(() =>
        {
            try
            {
                SaveImageToPublicPictures(act, imageBytes, fileName, mimeType);
                if (!openWeChatScan)
                {
                    tcs.TrySetResult(false);
                    return;
                }

                bool opened = false;
                try
                {
                    var scanIntent = new Intent(Intent.ActionView);
                    scanIntent.SetComponent(new ComponentName("com.tencent.mm", "com.tencent.mm.ui.LauncherUI"));
                    scanIntent.PutExtra("LauncherUI.From.Scaner.Shortcut", true);
                    scanIntent.AddFlags(ActivityFlags.NewTask | ActivityFlags.ClearTop);
                    act.StartActivity(scanIntent);
                    opened = true;
                }
                catch
                {
                    try
                    {
                        var launch = act.PackageManager?.GetLaunchIntentForPackage("com.tencent.mm");
                        if (launch != null)
                        {
                            launch.AddFlags(ActivityFlags.NewTask);
                            act.StartActivity(launch);
                            opened = true;
                        }
                    }
                    catch { }
                }

                tcs.TrySetResult(opened);
            }
            catch (Exception ex)
            {
                tcs.TrySetException(ex);
            }
        });
        return tcs.Task;
    }

    private static void SaveImageToPublicPictures(Activity act, byte[] imageBytes, string fileName, string mimeType)
    {
        if (OperatingSystem.IsAndroidVersionAtLeast(29))
        {
            var resolver = act.ContentResolver ?? throw new InvalidOperationException("ContentResolver unavailable");
            var values = new ContentValues();
            values.Put(Android.Provider.MediaStore.IMediaColumns.DisplayName, fileName);
            values.Put(Android.Provider.MediaStore.IMediaColumns.MimeType, mimeType);
            values.Put(Android.Provider.MediaStore.IMediaColumns.RelativePath, $"{Android.OS.Environment.DirectoryPictures}/ReSDW");
            values.Put(Android.Provider.MediaStore.IMediaColumns.IsPending, 1);

            var externalUri = Android.Provider.MediaStore.Images.Media.ExternalContentUri
                ?? throw new InvalidOperationException("ExternalContentUri unavailable");
            var itemUri = resolver.Insert(externalUri, values)
                ?? throw new IOException("Failed to create gallery entry");

            try
            {
                using (var stream = resolver.OpenOutputStream(itemUri) ?? throw new IOException("Failed to open gallery stream"))
                {
                    stream.Write(imageBytes, 0, imageBytes.Length);
                    stream.Flush();
                }

                var done = new ContentValues();
                done.Put(Android.Provider.MediaStore.IMediaColumns.IsPending, 0);
                resolver.Update(itemUri, done, null, null);
            }
            catch
            {
                try { resolver.Delete(itemUri, null, null); } catch { }
                throw;
            }
            return;
        }

#pragma warning disable CA1422
        var picturesRoot = Android.OS.Environment.GetExternalStoragePublicDirectory(Android.OS.Environment.DirectoryPictures)?.AbsolutePath
            ?? act.GetExternalFilesDir(Android.OS.Environment.DirectoryPictures)?.AbsolutePath
            ?? act.CacheDir!.AbsolutePath;
#pragma warning restore CA1422
        string outDir = Path.Combine(picturesRoot, "ReSDW");
        Directory.CreateDirectory(outDir);
        string outPath = Path.Combine(outDir, fileName);
        File.WriteAllBytes(outPath, imageBytes);
        Android.Media.MediaScannerConnection.ScanFile(act, new[] { outPath }, new[] { mimeType }, null);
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
