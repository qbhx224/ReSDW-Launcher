using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles Saves, SmartSaveBackup slots, and Backup management RPCs.
/// </summary>
public sealed class SavesRpcHandler
{
    private readonly AndroidPlatformBridge _platform;

    public SavesRpcHandler(AndroidPlatformBridge platform)
    {
        _platform = platform;
    }

    public bool TryDispatch(string method, JObject payload, out Task<object?> resultTask)
    {
        switch (method)
        {
            case "backupSave":
            {
                string backup = SaveService.BackupSave(payload["folderName"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true, backupPath = backup });
                return true;
            }

            case "exportAndShareSave":
            {
                string folderName = payload["folderName"]?.ToString() ?? "";
                var (zipPath, fileName) = SaveService.ExportSaveForShare(folderName);
                _platform.ShareFile(zipPath, fileName, "application/zip", HostStrings.Get("rpc.save"));
                resultTask = Task.FromResult<object?>(new { ok = true, fileName });
                return true;
            }

            case "deleteSave":
                SaveService.DeleteSave(payload["folderName"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "deleteQuickSave":
                PluginConfigService.DeleteQuickSaveSlot(payload["folderName"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "restoreMorningBackup":
                PluginConfigService.RestoreMorningRollingBackup(payload["folderName"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "listBackups":
                resultTask = Task.FromResult<object?>(SaveService.ListBackups());
                return true;

            case "restoreBackup":
            {
                string fileName = payload["fileName"]?.ToString() ?? "";
                string type = payload["type"]?.ToString() ?? "save";
                if (type.Equals("mod", StringComparison.OrdinalIgnoreCase))
                {
                    resultTask = Task.Run<object?>(() =>
                    {
                        try
                        {
                            _platform.EmitImportProgress("restore", HostStrings.Get("mod.extracting"), 5, 1, 1, fileName);
                            int count = ModService.RestoreModBackup(fileName, (msg, pct, done, total) =>
                                _platform.EmitImportProgress("restore", msg, pct, 1, 1, fileName, done, total));
                            return new { ok = true, restoredCount = count };
                        }
                        finally
                        {
                            _platform.EmitImportProgress("restore", string.Empty, 100, 1, 1, fileName, done: true);
                        }
                    });
                }
                else
                {
                    int count = SaveService.RestoreSaveBackup(fileName);
                    resultTask = Task.FromResult<object?>(new { ok = true, restoredCount = count });
                }
                return true;
            }

            case "deleteBackup":
                SaveService.DeleteBackup(payload["fileName"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "shareBackup":
            {
                string fileName = payload["fileName"]?.ToString() ?? "";
                string zipPath = PathsConfig.ResolveSafeChild(PathsConfig.BackupsDir, fileName);
                if (!File.Exists(zipPath))
                    throw new FileNotFoundException(HostStrings.Format("save.backupMissing", fileName));
                _platform.ShareFile(zipPath, fileName, "application/zip", HostStrings.Get("rpc.backup"));
                resultTask = Task.FromResult<object?>(new { ok = true, fileName });
                return true;
            }

            case "pickAndImportSave":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickSaveArchive);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            default:
                resultTask = Task.FromResult<object?>(null);
                return false;
        }
    }
}
