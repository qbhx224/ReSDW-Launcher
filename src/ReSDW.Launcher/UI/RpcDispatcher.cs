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
    void RequestAllFilesPermission();
    void ApplySystemBarStyle(bool isDark, string backgroundHex);
    void PerformHaptic(string kind);
    void EmitEvent(string eventName, string payloadJson);
}

/// <summary>
/// Shared asynchronous JSON-RPC dispatcher powering both the Flutter UI host and legacy WebView host.
/// </summary>
public sealed class RpcDispatcher
{
    private readonly ILauncherUiHost _host;

    public RpcDispatcher(ILauncherUiHost host)
    {
        _host = host;
    }

    public async Task<object?> DispatchAsync(string method, JObject payload)
    {
        switch (method)
        {
            case "getStatus":
            {
                StardewApkTool.Refresh();
                var mods = ModService.ScanMods();
                var saves = SaveService.ListSaves();
                var modFixes = ModFixService.ListPlugins();
                var settings = LauncherSettings.Load();
                var (isDroitong, reason) = DroitongCompatibility.Detect();

                return new
                {
                    gameInstalled = StardewApkTool.IsInstalled,
                    gamePackage = StardewApkTool.CurrentPackageInfo?.PackageName ?? "",
                    gameVersion = StardewApkTool.CurrentVersionString,
                    gameSupported = StardewApkTool.IsGameVersionSupported,
                    gameStore = StardewApkTool.StoreKind,
                    smapiInstalled = BundledCoreManager.IsInstalled || !string.IsNullOrEmpty(BundledCoreManager.ReadBundledFingerprint()),
                    smapiVersion = BundledCoreManager.GetInstalledSmapiVersion(),
                    cloneReady = GameCloner.IsCloneUpToDate(),
                    rustCoreVersion = NativeCoreInterop.Version,
                    androidApi = (int)Build.VERSION.SdkInt,
                    isDroitong,
                    droitongReason = reason,
                    enabledModCount = mods.Mods.Count(m => m.Enabled && !m.Broken),
                    disabledModCount = mods.Mods.Count(m => !m.Enabled && !m.Broken),
                    brokenModCount = mods.Mods.Count(m => m.Broken),
                    modFixEnabledCount = modFixes.Count(f => f.Enabled),
                    modFixTotalCount = modFixes.Count,
                    saveCount = saves.Count,
                    storageMode = PathsConfig.IsSharedStorageActive ? "shared" : "private",
                    hasAllFilesAccess = PathsConfig.HasAllFilesAccess(),
                    activeDataRoot = PathsConfig.ActiveDataRoot,
                    launcherVersion = "0.2.0",
                    activeProfile = settings.ActiveProfile,
                    profiles = new[] { "默认配置" }
                };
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
                _host.StartSafPicker(LauncherActivity.RequestPickModArchive);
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
                _host.StartSafPicker(LauncherActivity.RequestPickModFixArchive);
                return new { ok = true };

            case "getSaves":
                return SaveService.ListSaves();

            case "backupSave":
            {
                string backup = SaveService.BackupSave(payload["folderName"]?.ToString() ?? "");
                return new { ok = true, backupPath = backup };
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

            case "pickAndImportSave":
                _host.StartSafPicker(LauncherActivity.RequestPickSaveArchive);
                return new { ok = true };

            case "getSettings":
                return LauncherSettings.Load();

            case "saveSettings":
            {
                var settings = payload.ToObject<LauncherSettings>() ?? new LauncherSettings();
                settings.Save();
                if (settings.UseSharedStorage && PathsConfig.HasAllFilesAccess())
                    PathsConfig.EnsureCoreDirectories();
                return settings;
            }

            case "requestAllFilesPermission":
                _host.RequestAllFilesPermission();
                return new { ok = true };

            case "getStorageInfo":
                return new
                {
                    assembliesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssembliesDir),
                    assetsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.AssetsDir),
                    modsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModsDir) + AtomicFile.ComputeDirectorySize(PathsConfig.DisabledModsDir),
                    modFixesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.ModFixesDir),
                    savesBytes = AtomicFile.ComputeDirectorySize(PathsConfig.SavesDir),
                    backupsBytes = AtomicFile.ComputeDirectorySize(PathsConfig.BackupsDir),
                    cacheBytes = AtomicFile.ComputeDirectorySize(PathsConfig.CacheDir),
                    externalDir = PathsConfig.ExternalFilesDir,
                    activeDataRoot = PathsConfig.ActiveDataRoot,
                    sharedStorageRoot = PathsConfig.SharedStorageRoot,
                    storageMode = PathsConfig.IsSharedStorageActive ? "shared" : "private",
                    hasAllFilesAccess = PathsConfig.HasAllFilesAccess()
                };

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

    public Task PrepareAndLaunchGameAsync()
    {
        return Task.Run(() =>
        {
            var settings = LauncherSettings.Load();
            if (settings.EnableLaunchPreflight)
            {
                EmitProgress("preflight", "正在执行启动前 Mod 冲突与依赖预检...", 15);
                var scan = ModService.ScanMods();
                if (scan.DuplicateIds.Count > 0)
                {
                    EmitToast($"提示：发现 {scan.DuplicateIds.Count} 组重复 Mod UniqueID，建议在模组页清理");
                }
            }

            GameCloner.EnsureReady((msg, pct) => EmitProgress("clone", msg, pct));
            EmitProgress("launch", "正在拉起独立 :game 游戏进程...", 100, done: true);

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
                    EmitToast($"已导入 {n} 个 SDWModFixes 兼容插件");
                }
                else
                {
                    int n = ModService.InstallModArchive(tempFile);
                    EmitToast($"已原子安装 {n} 个模组");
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

    private void EmitToast(string message)
    {
        _host.EmitEvent("toast", JsonConvert.SerializeObject(new { message }));
    }
}
