using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Services;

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
            case "getSaves":
                resultTask = Task.FromResult<object?>(SaveService.ListSaves());
                return true;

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
                _platform.ShareFile(zipPath, fileName, "application/zip", "分享星露谷存档");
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
                int count = type.Equals("mod", StringComparison.OrdinalIgnoreCase)
                    ? ModService.RestoreModBackup(fileName)
                    : SaveService.RestoreSaveBackup(fileName);
                resultTask = Task.FromResult<object?>(new { ok = true, restoredCount = count });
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
                    throw new FileNotFoundException($"找不到备份文件: {fileName}");
                _platform.ShareFile(zipPath, fileName, "application/zip", "分享备份文件");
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
