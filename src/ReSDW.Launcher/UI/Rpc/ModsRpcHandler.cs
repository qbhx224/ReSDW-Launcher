using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles Mods and Mod Profiles domain RPCs.
/// </summary>
public sealed class ModsRpcHandler
{
    private readonly AndroidPlatformBridge _platform;

    public ModsRpcHandler(AndroidPlatformBridge platform)
    {
        _platform = platform;
    }

    public bool TryDispatch(string method, JObject payload, out Task<object?> resultTask)
    {
        switch (method)
        {
            case "getCachedModUpdates":
                resultTask = Task.Run<object?>(() => ModUpdateService.GetCachedUpdates());
                return true;

            case "checkModUpdates":
                resultTask = Task.Run<object?>(async () => await ModUpdateService.CheckUpdatesAsync());
                return true;

            case "ignoreModUpdate":
                resultTask = Task.Run<object?>(() => ModUpdateService.IgnoreModUpdate(
                    payload["uniqueId"]?.ToString() ?? "", payload["mode"]?.ToString() ?? "", payload["version"]?.ToString()));
                return true;

            case "ignoreModUpdatesBatch":
                resultTask = Task.Run<object?>(() =>
                {
                    string mode = payload["mode"]?.ToString() ?? "";
                    var items = (payload["items"] as JArray ?? new JArray())
                        .OfType<JObject>()
                        .Select(o => (
                            UniqueId: o["uniqueId"]?.ToString() ?? "",
                            Version: o["version"]?.ToString()))
                        .ToList();
                    return ModUpdateService.IgnoreModUpdatesBatch(items, mode);
                });
                return true;

            case "unignoreModUpdate":
                resultTask = Task.Run<object?>(() => ModUpdateService.UnignoreModUpdate(payload["uniqueId"]?.ToString() ?? ""));
                return true;

            case "installGitHubModUpdate":
                resultTask = Task.Run<object?>(async () =>
                {
                    string uid = payload["uniqueId"]?.ToString() ?? "";
                    string url = payload["url"]?.ToString() ?? "";
                    var res = await ModUpdateService.DownloadAndInstallGitHubUpdateAsync(uid, url, (msg, pct) =>
                    {
                        _platform.EmitDownloadProgress("mod-update", msg, pct, done: pct >= 100);
                    });
                    if (res.Installed)
                        _platform.EmitRefresh();
                    return res;
                });
                return true;

            case "checkLaunchCompat":
                resultTask = Task.FromResult<object?>(ModCompatService.CheckCriticalModsForLaunch(
                    payload["profileId"]?.ToString(), payload["saveFolderName"]?.ToString()));
                return true;

            case "enableCompatPlugin":
                ModFixService.TogglePlugin(payload["pluginId"]?.ToString() ?? "", enable: true);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "installCompatPlugin":
                resultTask = InstallCompatPluginAsync(payload["pluginId"]?.ToString() ?? "");
                return true;

            case "toggleMod":
                ModService.ToggleMod(
                    payload["folderPath"]?.ToString() ?? "",
                    payload["enable"]?.Value<bool>() ?? true);
                ModProfileService.SyncActiveProfileAfterManualToggle();
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "toggleMods":
            {
                var paths = payload["folderPaths"]?.ToObject<string[]>() ?? [];
                bool enable = payload["enable"]?.Value<bool>() ?? true;
                int changed = 0;
                try
                {
                    foreach (var path in paths.Distinct(StringComparer.Ordinal))
                        if (ModService.ToggleMod(path, enable)) changed++;
                }
                finally
                {
                    if (changed > 0) ModProfileService.SyncActiveProfileAfterManualToggle();
                }
                resultTask = Task.FromResult<object?>(new { ok = true, count = changed });
                return true;
            }

            case "enableModById":
            {
                bool enabled = ModService.EnableModByUniqueId(payload["uniqueId"]?.ToString() ?? "");
                ModProfileService.SyncActiveProfileAfterManualToggle();
                resultTask = Task.FromResult<object?>(new { ok = enabled });
                return true;
            }

            case "deleteMods":
            {
                var paths = payload["folderPaths"]?.ToObject<List<string>>() ?? new List<string>();
                int deleted = ModService.DeleteModsSafely(paths);
                ModProfileService.SyncActiveProfileAfterManualToggle();
                resultTask = Task.FromResult<object?>(new { ok = true, deleted });
                return true;
            }

            case "applyPendingTranslation":
            {
                string pendingId = payload["pendingId"]?.ToString() ?? "";
                string targetUniqueId = payload["targetUniqueId"]?.ToString() ?? "";
                var res = ModTranslationService.ApplyPendingTranslation(pendingId, targetUniqueId);
                resultTask = Task.FromResult<object?>(res);
                return true;
            }

            case "cancelPendingTranslation":
            {
                string pendingId = payload["pendingId"]?.ToString() ?? "";
                bool ok = ModTranslationService.CancelPendingTranslation(pendingId);
                resultTask = Task.FromResult<object?>(new { ok });
                return true;
            }

            case "backupMod":
            {
                string folderPath = payload["folderPath"]?.ToString() ?? "";
                string displayName = Path.GetFileName(folderPath);
                resultTask = Task.Run<object?>(() =>
                {
                    try
                    {
                        _platform.EmitImportProgress("backup", HostStrings.Get("pack.scanning"), 2, 1, 1, displayName);
                        string zipName = ModService.BackupMod(folderPath, (msg, pct, done, total) =>
                            _platform.EmitImportProgress("backup", msg, pct, 1, 1, displayName, done, total));
                        return new { ok = true, backupPath = zipName };
                    }
                    finally
                    {
                        _platform.EmitImportProgress("backup", string.Empty, 100, 1, 1, displayName, done: true);
                    }
                });
                return true;
            }

            case "backupMods":
            {
                var paths = payload["folderPaths"]?.ToObject<List<string>>() ?? new List<string>();
                int totalSelected = Math.Max(1, paths.Count);
                resultTask = Task.Run<object?>(() =>
                {
                    try
                    {
                        _platform.EmitImportProgress("backup", HostStrings.Get("pack.scanning"), 2, 1, totalSelected);
                        var (zipName, count) = ModService.BackupMods(paths, (msg, pct, idx, total, done, totalEntries, name) =>
                            _platform.EmitImportProgress("backup", msg, pct, idx, total, name, done, totalEntries));
                        return new { ok = true, backupPath = zipName, count };
                    }
                    finally
                    {
                        _platform.EmitImportProgress("backup", string.Empty, 100, totalSelected, totalSelected, done: true);
                    }
                });
                return true;
            }

            case "pickAndImportMod":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickModArchive);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "listModSubdirs":
                resultTask = Task.FromResult<object?>(new
                {
                    ok = true,
                    subdirs = ModTranslationService.ListModAssetSubdirs(payload["folderPath"]?.ToString())
                });
                return true;

            case "pickAndImportModOverlay":
            {
                string targetUniqueId = payload["targetUniqueId"]?.ToString() ?? "";
                string? targetSubdir = payload["targetSubdir"]?.ToString();
                if (string.IsNullOrWhiteSpace(targetUniqueId))
                    throw new ArgumentException(HostStrings.Get("translation.missing"));
                ModTranslationService.SetPendingDirectOverlayTarget(targetUniqueId, targetSubdir);
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickModOverlay);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "pickAndImportModTranslation":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickModTranslation);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "getPortraitureStatus":
                resultTask = Task.FromResult<object?>(PortraitureService.GetStatus());
                return true;

            case "pickAndImportPortraitPack":
            {
                string? packName = payload["packName"]?.ToString();
                PortraitureService.SetPendingPortraitPackName(packName);
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickPortraitPack);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "deletePortraitPack":
            {
                string packName = payload["packName"]?.ToString() ?? "";
                PortraitureService.DeletePack(packName);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "getModDownloads":
                resultTask = Task.FromResult<object?>(ModDownloadService.GetStatePayload());
                return true;

            case "cancelModDownload":
            {
                string id = payload["id"]?.ToString() ?? "";
                resultTask = Task.FromResult<object?>(new { ok = ModDownloadService.CancelTask(id) });
                return true;
            }

            case "retryModDownload":
            {
                string id = payload["id"]?.ToString() ?? "";
                var retried = ModDownloadService.RetryTask(id);
                if (retried != null)
                    DownloadKeepAliveService.EnsureNotificationPermissionRequested(_platform.HostActivity);
                resultTask = Task.FromResult<object?>(new { ok = retried != null, task = retried });
                return true;
            }

            case "removeModDownload":
            {
                string id = payload["id"]?.ToString() ?? "";
                bool deleteFile = payload["deleteFile"]?.Value<bool>() ?? false;
                ModDownloadService.RemoveTask(id, deleteFile);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "clearCompletedModDownloads":
            {
                bool deleteFiles = payload["deleteFiles"]?.Value<bool>() ?? false;
                ModDownloadService.ClearCompleted(deleteFiles);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;
            }

            case "pickModDownloadDirectory":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickDownloadDir);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "resetModDownloadDirectory":
                ModDownloadService.ResetDownloadDirectory();
                resultTask = Task.FromResult<object?>(ModDownloadService.GetStatePayload());
                return true;

            case "installModDownload":
            {
                string id = payload["id"]?.ToString() ?? "";
                string mode = payload["mode"]?.ToString() ?? "auto";
                resultTask = Task.Run<object?>(() =>
                {
                    var res = ModDownloadService.InstallDownloadedTask(id, mode);
                    return new
                    {
                        ok = true,
                        detectedKind = res.DetectedKind.ToString(),
                        itemCount = res.ItemCount,
                        detail = res.Detail,
                        configPreservedCount = res.ConfigPreservedCount,
                        translationReappliedCount = res.TranslationReappliedCount,
                        appliedTranslations = res.AppliedTranslations,
                        pendingTranslation = res.PendingTranslation,
                        pendingTranslations = res.PendingTranslations
                    };
                });
                return true;
            }

            case "modDirectoryExists":
                resultTask = Task.FromResult<object?>(new
                {
                    ok = true,
                    exists = ModService.ModDirectoryExists(payload["folderPath"]?.ToString() ?? "")
                });
                return true;

            case "readModConfig":
                resultTask = Task.FromResult<object?>(new
                {
                    ok = true,
                    content = ModService.ReadModConfig(payload["folderPath"]?.ToString() ?? "")
                });
                return true;

            case "readModConfigStructured":
                resultTask = Task.FromResult<object?>(
                    ModService.ReadModConfigStructured(payload["folderPath"]?.ToString() ?? ""));
                return true;

            case "parseModConfigText":
                if (payload["content"] is not JValue { Type: JTokenType.String } content)
                    throw new RpcException("INVALID_ARGUMENT", HostStrings.Get("rpc.config"));
                try
                {
                    resultTask = Task.FromResult<object?>(ModService.ParseModConfigText(content.ToString()));
                }
                catch (FormatException ex)
                {
                    throw new RpcException("INVALID_FORMAT", ex.Message, ex);
                }
                return true;

            case "writeModConfig":
                ModService.WriteModConfig(
                    payload["folderPath"]?.ToString() ?? "",
                    payload["content"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "translateModConfigKeys":
            {
                var keys = (payload["keys"] as JArray)?
                    .Select(x => x?.ToString() ?? "")
                    .Where(x => !string.IsNullOrWhiteSpace(x))
                    .ToList() ?? new List<string>();
                resultTask = TranslateModConfigKeysRpcAsync(keys);
                return true;
            }

            case "setModAlias":
            {
                string uniqueId = payload["uniqueId"]?.ToString() ?? "";
                string alias = payload["alias"]?.ToString() ?? "";
                string saved = ModService.SetModAlias(uniqueId, alias);
                resultTask = Task.FromResult<object?>(new { ok = true, alias = saved });
                return true;
            }

            // --- Mod Profiles ---
            case "getModProfiles":
                resultTask = Task.FromResult<object?>(ModProfileService.LoadStore());
                return true;

            case "createModProfile":
            {
                var p = ModProfileService.CreateProfileFromCurrent(payload["name"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true, profile = p });
                return true;
            }

            case "snapshotModProfile":
            {
                var p = ModProfileService.SnapshotCurrentIntoProfile(payload["profileId"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true, profile = p });
                return true;
            }

            case "updateModProfile":
            {
                var p = ModProfileService.UpdateProfile(
                    payload["profileId"]?.ToString() ?? "",
                    payload["name"]?.ToString() ?? "",
                    payload["enabledModIds"]?.ToObject<List<string>>() ?? new List<string>(),
                    payload["applyNow"]?.Value<bool>() ?? false);
                resultTask = Task.FromResult<object?>(new { ok = true, profile = p });
                return true;
            }

            case "getModProfileShareInfo":
            {
                string profileId = payload["profileId"]?.ToString() ?? "";
                resultTask = Task.FromResult<object?>(ModProfileService.PreviewProfileBundle(profileId));
                return true;
            }

            case "exportAndShareModProfile":
            {
                string profileId = payload["profileId"]?.ToString() ?? "";
                bool includeMods = payload["includeMods"]?.Value<bool>() ?? false;
                if (includeMods)
                {
                    var options = payload["options"]?.ToObject<ModProfileExportOptions>() ?? new();
                    resultTask = Task.Run<object?>(() =>
                    {
                        try
                        {
                            _platform.EmitImportProgress("export", HostStrings.Get("pack.scanning"), 2, 1, 1);
                            var (zipPath, zipName, _) = ModProfileService.ExportProfileBundleForShare(
                                profileId,
                                options,
                                (msg, pct, idx, total, done, totalEntries, name) =>
                                    _platform.EmitImportProgress("export", msg, pct, idx, total, name, done, totalEntries));
                            _platform.ShareFile(zipPath, zipName, "application/zip", HostStrings.Get("rpc.bundle"));
                            return new { ok = true, fileName = zipName };
                        }
                        finally
                        {
                            _platform.EmitImportProgress("export", string.Empty, 100, 1, 1, done: true);
                        }
                    });
                }
                else
                {
                    var (jsonPath, jsonName) = ModProfileService.ExportProfileForShare(profileId);
                    _platform.ShareFile(jsonPath, jsonName, "application/json", HostStrings.Get("rpc.profile"));
                    resultTask = Task.FromResult<object?>(new { ok = true, fileName = jsonName });
                }
                return true;
            }

            case "pickAndImportModProfile":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickModProfile);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "applyModProfile":
            {
                var (name, en, dis) = ModProfileService.ApplyProfile(payload["profileId"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true, name, enabledCount = en, disabledCount = dis });
                return true;
            }

            case "deleteModProfile":
                ModProfileService.DeleteProfile(payload["profileId"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "bindSaveProfile":
                ModProfileService.BindSaveToProfile(
                    payload["folderName"]?.ToString() ?? "",
                    payload["profileId"]?.ToString());
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            default:
                resultTask = Task.FromResult<object?>(null);
                return false;
        }
    }

    private static async Task<object?> InstallCompatPluginAsync(string pluginId)
    {
        string name = await OnlineRegistryService.InstallOnlinePluginAsync(pluginId);
        ModFixService.TogglePlugin(pluginId, enable: true);
        return new { ok = true, name };
    }

    private static async Task<object?> TranslateModConfigKeysRpcAsync(List<string> keys)
    {
        var translations = await WebPageTranslationService.TranslateModConfigKeysAsync(keys);
        return new { ok = true, translations };
    }
}
