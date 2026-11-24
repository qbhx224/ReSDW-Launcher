using Android.App;
using Android.Content;
using Android.OS;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Game;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI;

public interface ILauncherUiHost
{
    Activity HostActivity { get; }
    void StartSafPicker(int requestCode);
    void ApplySystemBarStyle(bool isDark, string backgroundHex);
    void PerformHaptic(string kind);
    void EmitEvent(string eventName, string payloadJson);
}

/// <summary>
/// Asynchronous JSON-RPC dispatcher powering the Flutter UI host.
/// </summary>
public sealed class RpcDispatcher
{
    public const int RequestPickModArchive = 4001;
    public const int RequestPickSaveArchive = 4002;
    public const int RequestPickModFixArchive = 4003;
    public const int RequestPickSmapiArchive = 4004;

    private readonly ILauncherUiHost _host;

    public RpcDispatcher(ILauncherUiHost host)
    {
        _host = host;
    }

    public async Task<object?> DispatchAsync(string method, JObject payload)
    {
        switch (method)
        {
            case "getLauncherSnapshot":
            {
                StardewApkTool.Refresh();
                var mods = ModService.ScanMods();
                var modFixes = ModFixService.ListPlugins();
                var saves = SaveService.ListSaves();
                var backups = SaveService.ListBackups();
                var storage = BuildStorageInfo();
                var diagnostics = DiagnosticsService.CaptureSnapshot();
                var status = BuildStatusObject(mods, saves, modFixes);

                return new
                {
                    status,
                    mods = mods.Mods,
                    modFixes,
                    saves,
                    backups,
                    storage,
                    diagnostics
                };
            }

            case "getStatus":
            {
                StardewApkTool.Refresh();
                var mods = ModService.ScanMods();
                var modFixes = ModFixService.ListPlugins();
                var saves = SaveService.ListSaves();
                return BuildStatusObject(mods, saves, modFixes);
            }

            case "getMods":
                return ModService.ScanMods();

            case "toggleMod":
                ModService.ToggleMod(
                    payload["folderPath"]?.ToString() ?? "",
                    payload["enable"]?.Value<bool>() ?? true);
                return new { ok = true };

            case "enableModById":
            {
                bool enabled = ModService.EnableModByUniqueId(payload["uniqueId"]?.ToString() ?? "");
                return new { ok = enabled };
            }

            case "deleteMods":
            {
                var paths = payload["folderPaths"]?.ToObject<List<string>>() ?? new List<string>();
                int deleted = ModService.DeleteModsSafely(paths);
                return new { ok = true, deleted };
            }

            case "backupMod":
            {
                string zipName = ModService.BackupMod(payload["folderPath"]?.ToString() ?? "");
                return new { ok = true, backupPath = zipName };
            }

            case "pickAndImportMod":
                _host.StartSafPicker(RequestPickModArchive);
                return new { ok = true };

            case "readModConfig":
                return new
                {
                    ok = true,
                    content = ModService.ReadModConfig(payload["folderPath"]?.ToString() ?? "")
                };

            case "readModConfigStructured":
                return ModService.ReadModConfigStructured(payload["folderPath"]?.ToString() ?? "");

            case "writeModConfig":
                ModService.WriteModConfig(
                    payload["folderPath"]?.ToString() ?? "",
                    payload["content"]?.ToString() ?? "{}");
                return new { ok = true };

            case "getModFixes":
                return ModFixService.ListPlugins();

            case "toggleModFix":
                ModFixService.TogglePlugin(
                    payload["id"]?.ToString() ?? "",
                    payload["enable"]?.Value<bool>() ?? true);
                return new { ok = true };

            case "pickAndImportModFix":
                _host.StartSafPicker(RequestPickModFixArchive);
                return new { ok = true };

            case "pickAndImportSmapi":
                _host.StartSafPicker(RequestPickSmapiArchive);
                return new { ok = true };

            case "fetchOnlineRegistry":
                return await OnlineRegistryService.FetchRegistryStatusAsync(
                    payload["forceRefresh"]?.Value<bool>() ?? false);

            case "installOnlineSmapi":
            {
                string ver = await OnlineRegistryService.InstallOnlineSmapiAsync((msg, pct) =>
                    EmitDownloadProgress("smapi", msg, pct, done: pct >= 100));
                _host.EmitEvent("refresh", "{}");
                return new { ok = true, version = ver };
            }

            case "installOnlineModFix":
            {
                string pluginId = payload["pluginId"]?.ToString() ?? "";
                string name = await OnlineRegistryService.InstallOnlinePluginAsync(pluginId, (msg, pct) =>
                    EmitDownloadProgress(pluginId, msg, pct, done: pct >= 100));
                _host.EmitEvent("refresh", "{}");
                return new { ok = true, name };
            }

            case "testDownloadMirrors":
                return await OnlineRegistryService.TestMirrorsAsync();

            case "deleteModFix":
                ModFixService.DeletePlugin(payload["id"]?.ToString() ?? "");
                return new { ok = true };

            // --- v2 External Plugin Bus (ScreenKeyOverlay / SmartSaveBackup / MenuAutoFit / HeavyModPerfFix) ---
            case "getScreenKeyState":
                return PluginConfigService.GetScreenKeyState();

            case "saveScreenKeyConfig":
                return PluginConfigService.SaveScreenKeyConfig(payload["config"] as JObject ?? payload);

            case "saveScreenKeyPreset":
                return PluginConfigService.SaveScreenKeyPreset(payload["preset"] as JObject ?? payload);

            case "createScreenKeyPreset":
                return PluginConfigService.CreateScreenKeyPreset(
                    payload["name"]?.ToString() ?? "",
                    payload["copyFromPresetId"]?.ToString());

            case "importScreenKeyShareCode":
                return PluginConfigService.ImportScreenKeyShareCode(payload["code"]?.ToString() ?? "");

            case "deleteScreenKeyPreset":
                PluginConfigService.DeleteScreenKeyPreset(payload["id"]?.ToString() ?? "");
                return new { ok = true };

            case "encodeScreenKeyShareCode":
            {
                var preset = payload["preset"] as JObject ?? throw new ArgumentException("缺少预设数据");
                string code = PluginConfigService.EncodePresetShareCode(preset);
                CopyToClipboard(code);
                return new { ok = true, code };
            }

            case "decodeScreenKeyShareCode":
            {
                var decoded = PluginConfigService.DecodePresetShareCode(payload["code"]?.ToString() ?? "");
                return new { ok = true, preset = decoded };
            }

            case "getPluginConfig":
                return PluginConfigService.ReadPluginConfig(payload["pluginId"]?.ToString() ?? "");

            case "savePluginConfig":
                return PluginConfigService.WritePluginConfig(
                    payload["pluginId"]?.ToString() ?? "",
                    payload["config"] as JObject ?? new JObject());

            case "deleteQuickSave":
                PluginConfigService.DeleteQuickSaveSlot(payload["folderName"]?.ToString() ?? "");
                return new { ok = true };

            case "restoreMorningBackup":
                PluginConfigService.RestoreMorningRollingBackup(payload["folderName"]?.ToString() ?? "");
                return new { ok = true };

            case "getSaves":
                return SaveService.ListSaves();

            case "backupSave":
            {
                string backup = SaveService.BackupSave(payload["folderName"]?.ToString() ?? "");
                return new { ok = true, backupPath = backup };
            }

            case "exportAndShareSave":
            {
                string folderName = payload["folderName"]?.ToString() ?? "";
                var (zipPath, fileName) = SaveService.ExportSaveForShare(folderName);
                var act = _host.HostActivity;
                act.RunOnUiThread(() =>
                {
                    var javaFile = new Java.IO.File(zipPath);
                    var uri = AndroidX.Core.Content.FileProvider.GetUriForFile(
                        act, $"{act.PackageName}.fileprovider", javaFile);
                    var shareIntent = new Intent(Intent.ActionSend);
                    shareIntent.SetType("application/zip");
                    shareIntent.PutExtra(Intent.ExtraStream, uri);
                    shareIntent.PutExtra(Intent.ExtraSubject, fileName);
                    shareIntent.PutExtra(Intent.ExtraTitle, fileName);
                    shareIntent.ClipData = ClipData.NewRawUri(fileName, uri);
                    shareIntent.AddFlags(ActivityFlags.GrantReadUriPermission);
                    var chooser = Intent.CreateChooser(shareIntent, "分享星露谷存档");
                    chooser?.AddFlags(ActivityFlags.GrantReadUriPermission);
                    act.StartActivity(chooser);
                });
                return new { ok = true, fileName };
            }

            case "deleteSave":
                SaveService.DeleteSave(payload["folderName"]?.ToString() ?? "");
                return new { ok = true };

            case "listBackups":
                return SaveService.ListBackups();

            case "restoreBackup":
            {
                string fileName = payload["fileName"]?.ToString() ?? "";
                string type = payload["type"]?.ToString() ?? "save";
                int count = type.Equals("mod", StringComparison.OrdinalIgnoreCase)
                    ? ModService.RestoreModBackup(fileName)
                    : SaveService.RestoreSaveBackup(fileName);
                return new { ok = true, restoredCount = count };
            }

            case "deleteBackup":
                SaveService.DeleteBackup(payload["fileName"]?.ToString() ?? "");
                return new { ok = true };

            case "pickAndImportSave":
                _host.StartSafPicker(RequestPickSaveArchive);
                return new { ok = true };

            case "getSettings":
                return LauncherSettings.Load();

            case "saveSettings":
            {
                var settings = payload.ToObject<LauncherSettings>() ?? new LauncherSettings();
                settings.Save();
                return settings;
            }

            case "getStorageInfo":
                return BuildStorageInfo();

            case "clearCache":
                AtomicFile.ClearDirectoryRecursive(PathsConfig.CacheDir);
                AtomicFile.ClearDirectoryRecursive(PathsConfig.StagingDir);
                return new { ok = true };

            case "resetCloneState":
                GameCloner.ResetCloneState();
                return new { ok = true };

            case "getDiagnostics":
                return DiagnosticsService.CaptureSnapshot();

            case "analyzeLog":
                return DiagnosticsService.AnalyzeSmapiLog(
                    payload["keyword"]?.ToString(),
                    payload["levelFilter"]?.ToString());

            case "uploadLog":
            {
                string url = await DiagnosticsService.UploadToSmapiIoAsync();
                CopyToClipboard(url);
                return new { ok = true, url };
            }

            case "copyText":
                CopyToClipboard(payload["text"]?.ToString() ?? "");
                return new { ok = true };

            case "getSystemTheme":
                return DynamicColorExtractor.GetSystemThemePayload(_host.HostActivity);

            case "syncSystemBars":
                _host.ApplySystemBarStyle(
                    payload["isDark"]?.Value<bool>() ?? true,
                    payload["background"]?.ToString() ?? "#121411");
                return new { ok = true };

            case "haptic":
                _host.PerformHaptic(payload["kind"]?.ToString() ?? "tick");
                return new { ok = true };

            case "launchGame":
                await PrepareAndLaunchGameAsync();
                return new { ok = true };

            default:
                throw new NotSupportedException($"Unknown RPC method: {method}");
        }
    }

    private static object BuildStatusObject(ModScanResponseDto mods, List<SaveItemDto> saves, List<ModFixPluginDto> modFixes)
    {
        int issueModCount = mods.Mods.Count(m => m.Broken || m.IsDuplicate || m.MissingDependencies.Count > 0);
        return new
        {
            gameInstalled = StardewApkTool.IsInstalled,
            gamePackage = StardewApkTool.CurrentPackageInfo?.PackageName ?? "",
            gameVersion = StardewApkTool.CurrentVersionString,
            gameSupported = StardewApkTool.IsGameVersionSupported,
            minSupportedGameVersion = StardewApkTool.MinSupportedVersion.ToString(),
            gameStore = StardewApkTool.StoreKind,
            smapiInstalled = BundledCoreManager.IsInstalled,
            smapiVersion = BundledCoreManager.GetInstalledSmapiVersion(),
            cloneReady = GameCloner.IsCloneUpToDate(),
            rustCoreVersion = NativeCoreInterop.Version,
            androidApi = (int)Build.VERSION.SdkInt,
            totalModCount = mods.Mods.Count,
            enabledModCount = mods.Mods.Count(m => m.Enabled && !m.Broken),
            disabledModCount = mods.Mods.Count(m => !m.Enabled && !m.Broken),
            brokenModCount = mods.Mods.Count(m => m.Broken),
            issueModCount,
            modFixEnabledCount = modFixes.Count(f => f.Enabled),
            modFixTotalCount = modFixes.Count,
            saveCount = saves.Count,
            activeDataRoot = PathsConfig.ActiveDataRoot,
            launcherVersion = StardewApkTool.GetLauncherVersionName(),
            // TODO(modpack): 预留给后续整合包/多套 Mod 配置功能
            // activeProfile = LauncherSettings.Load().ActiveProfile,
            // profiles = new[] { "默认配置" }
        };
    }

    private static object BuildStorageInfo() => new
    {
        assembliesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssembliesDir),
        assetsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssetsDir),
        modsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModsDir) + AtomicFile.ComputeDirectorySize(PathsConfig.DisabledModsDir),
        modFixesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModFixesDir),
        savesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.SavesDir),
        backupsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.BackupsDir),
        cacheBytes = AtomicFile.ComputeDirectorySize(PathsConfig.CacheDir),
        externalDir = PathsConfig.ExternalFilesDir,
        activeDataRoot = PathsConfig.ActiveDataRoot
    };

    public Task PrepareAndLaunchGameAsync()
    {
        return Task.Run(() =>
        {
            var settings = LauncherSettings.Load();
            if (settings.EnableLaunchPreflight)
            {
                EmitProgress("preflight", "正在检查模组状态...", 15);
                var scan = ModService.ScanMods();
                if (scan.DuplicateIds.Count > 0)
                {
                    EmitToast($"提示：发现 {scan.DuplicateIds.Count} 组重复安装的模组，建议前往模组页清理");
                }
            }

            // Auto-download latest SMAPI core if not yet installed
            if (!BundledCoreManager.IsInstalled)
            {
                EmitProgress("smapi", "未检测到 SMAPI，正在在线下载最新版...", 20);
                OnlineRegistryService.InstallOnlineSmapiAsync((msg, pct) =>
                    EmitProgress("smapi", msg, 20 + (int)(pct * 0.3))).GetAwaiter().GetResult();
            }

            GameCloner.EnsureReady((msg, pct) => EmitProgress("clone", msg, pct));
            EmitProgress("launch", "正在启动星露谷物语...", 100, done: true);

            var act = _host.HostActivity;
            act.RunOnUiThread(() =>
            {
                var intent = new Intent(act, typeof(SMAPIActivity));
                intent.PutExtra("mods-path", PathsConfig.ModsDir);
                intent.AddFlags(ActivityFlags.NewTask);
                act.StartActivity(intent);
            });
        });
    }

    public void ImportFromContentUri(Android.Net.Uri uri, string importKind)
    {
        _ = Task.Run(() =>
        {
            string tempFile = Path.Combine(PathsConfig.CacheDir, $"import-{Guid.NewGuid():N}.archive");
            try
            {
                using (var input = _host.HostActivity.ContentResolver?.OpenInputStream(uri)
                    ?? throw new IOException("无法读取所选文件"))
                using (var output = File.Create(tempFile))
                {
                    input.CopyTo(output);
                }

                if (importKind == "save")
                {
                    var (imported, skipped) = SaveService.ImportSaveZip(tempFile, overwriteExisting: false);
                    EmitToast(skipped > 0
                        ? $"已导入 {imported} 个存档（跳过 {skipped} 个已存在存档，未覆盖原进度）"
                        : $"已安全导入 {imported} 个存档");
                }
                else if (importKind == "modfix")
                {
                    int n = ModFixService.InstallFixArchive(tempFile);
                    EmitToast($"已导入 {n} 个手机适配补丁");
                }
                else if (importKind == "smapi")
                {
                    string ver = BundledCoreManager.InstallSmapiCoreArchive(tempFile);
                    EmitToast($"已安装 SMAPI v{ver}");
                }
                else
                {
                    int n = ModService.InstallModArchive(tempFile);
                    EmitToast($"已安装 {n} 个模组");
                }
                _host.EmitEvent("refresh", "{}");
            }
            catch (Exception ex)
            {
                EmitToast($"导入失败：{ex.Message}");
            }
            finally
            {
                AtomicFile.TryDeleteFile(tempFile);
            }
        });
    }

    public void EmitSystemThemeChanged()
    {
        try
        {
            var payload = DynamicColorExtractor.GetSystemThemePayload(_host.HostActivity);
            _host.EmitEvent("systemThemeChanged", JsonConvert.SerializeObject(payload));
        }
        catch { }
    }

    private void CopyToClipboard(string text)
    {
        var act = _host.HostActivity;
        act.RunOnUiThread(() =>
        {
            var cm = act.GetSystemService(Context.ClipboardService) as ClipboardManager;
            if (cm != null) cm.PrimaryClip = ClipData.NewPlainText("ReSDW", text);
        });
    }

    private void EmitProgress(string stage, string message, int percent, bool done = false, string? error = null)
    {
        string json = JsonConvert.SerializeObject(new { stage, message, percent, done, error });
        _host.EmitEvent("launchProgress", json);
    }

    private void EmitDownloadProgress(string targetId, string message, int percent, bool done = false)
    {
        string json = JsonConvert.SerializeObject(new { targetId, message, percent, done });
        _host.EmitEvent("downloadProgress", json);
    }

    private void EmitToast(string message)
    {
        _host.EmitEvent("toast", JsonConvert.SerializeObject(new { message }));
    }
}
