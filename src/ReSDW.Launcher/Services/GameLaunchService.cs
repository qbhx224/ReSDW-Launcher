using ReSDW.Launcher.Core;
using ReSDW.Launcher.UI;

namespace ReSDW.Launcher.Services;

internal sealed class GameLaunchService(AndroidPlatformBridge platform)
{
    private static readonly SemaphoreSlim LaunchGate = new(1, 1);

    public async Task<object?> LaunchAsync(string? profileId, string? saveFolderName, bool disableCriticalMods = false)
    {
        if (!LaunchGate.Wait(0))
            throw new InvalidOperationException("正在准备启动游戏，请稍后");

        try
        {
            PathsConfig.AppendLauncherLog($"LaunchGame requested (profile={profileId ?? "(active)"}, save={saveFolderName ?? "-"}, disableCritical={disableCriticalMods})");
            ModProfileService.ValidateLaunchTarget(profileId, saveFolderName);
            StardewApkTool.ValidateGameForLaunch();
            if (SmapiCoreManager.IsGameRunning())
            {
                if (!SmapiCoreManager.IsInstalled ||
                    !SmapiCoreManager.IsVersionSupported(SmapiCoreManager.GetInstalledSmapiVersion()) ||
                    !GameCloner.IsCloneUpToDate() || disableCriticalMods ||
                    ModProfileService.HasPendingLaunchChanges(profileId, saveFolderName))
                {
                    throw new InvalidOperationException("游戏仍在后台运行，请先退出游戏后再切换方案或重新启动");
                }

                const string message = "游戏正在运行，已为你切回游戏";
                await platform.LaunchSmapiGameAsync(PathsConfig.ModsDir);
                platform.ShowToast(message);
                platform.EmitProgress("launch", message, 100, done: true);
                return new { ok = true };
            }

            await PrepareAsync();

            var moves = new List<(string OriginalPath, string MovedPath)>();
            (ModProfilesStoreDto Store, string? ProfileName, int EnabledCount) applied;
            try
            {
                try
                {
                    applied = ModProfileService.ApplyLaunchChanges(profileId, saveFolderName, moves, disableCriticalMods);
                    PathsConfig.AppendLauncherLog($"Starting SMAPIActivity (profile={applied.ProfileName ?? "(current)"}, enabledMods={applied.EnabledCount})");
                    await platform.LaunchSmapiGameAsync(PathsConfig.ModsDir);
                }
                catch (Exception ex)
                {
                    int failed = RollbackMoves(moves);
                    if (failed > 0)
                        throw new IOException($"启动失败，有 {failed} 个目录未能恢复，请查看启动器日志。{ex.Message}", ex);
                    throw;
                }

                try
                {
                    ModProfileService.CommitLaunchChanges(applied.Store);
                }
                catch (Exception ex)
                {
                    PathsConfig.AppendLauncherLog($"Game started but profile state could not be saved: {ex}");
                    throw new IOException("游戏已启动，但保存模组方案状态失败", ex);
                }
            }
            finally
            {
                ModProfileService.EndLaunchChanges();
            }

            if (applied.ProfileName != null)
                platform.EmitToast($"已切换至「{applied.ProfileName}」（{applied.EnabledCount} 个模组）", "PROFILE_SWITCHED");
            platform.EmitProgress("launch", "正在启动星露谷物语...", 100, done: true);
            platform.EmitRefresh();
            return new { ok = true };
        }
        finally
        {
            LaunchGate.Release();
        }
    }

    private async Task PrepareAsync()
    {
        if (LauncherSettings.Load().EnableLaunchPreflight)
        {
            platform.EmitProgress("preflight", "正在检查模组状态...", 15);
            var scan = ModService.ScanMods();
            if (scan.DuplicateIds.Count > 0)
                platform.EmitToast($"提示：发现 {scan.DuplicateIds.Count} 组重复安装的模组，建议前往模组页清理", "MOD_DUPLICATES_WARNING");
        }

        bool installed = SmapiCoreManager.IsInstalled;
        string version = installed ? SmapiCoreManager.GetInstalledSmapiVersion() : "";
        if (!SmapiCoreManager.IsVersionSupported(version))
        {
            string message = installed
                ? $"检测到旧版 SMAPI ({version})，正在更新兼容版本..."
                : "未检测到 SMAPI，正在在线下载最新版...";
            platform.EmitProgress("smapi", message, 20);
            await OnlineRegistryService.InstallOnlineSmapiAsync((msg, pct) =>
                platform.EmitProgress("smapi", msg, 20 + (int)(pct * 0.3)));
        }

        GameCloner.EnsureReady((msg, pct) => platform.EmitProgress("clone", msg, pct));
    }

    private static int RollbackMoves(List<(string OriginalPath, string MovedPath)> moves)
    {
        int failed = 0;
        for (int i = moves.Count - 1; i >= 0; i--)
        {
            var (original, moved) = moves[i];
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(original)!);
                ModService.MoveDirectorySafe(moved, original, allowCopyFallback: false);
            }
            catch (Exception ex)
            {
                failed++;
                PathsConfig.AppendLauncherLog($"Launch rollback failed: '{moved}' -> '{original}': {ex}");
            }
        }
        return failed;
    }
}
