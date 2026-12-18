using ReSDW.Launcher.Core;
using ReSDW.Launcher.UI;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

internal sealed class GameLaunchService(AndroidPlatformBridge platform)
{
    private static readonly SemaphoreSlim LaunchGate = new(1, 1);

    public async Task<object?> LaunchAsync(string? profileId, string? saveFolderName, bool disableCriticalMods = false)
    {
        if (!LaunchGate.Wait(0))
            throw new InvalidOperationException(HostStrings.Get("launch.busy"));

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
                    throw new InvalidOperationException(HostStrings.Get("launch.running"));
                }

                string message = HostStrings.Get("launch.resume");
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
                        throw new IOException(HostStrings.Format("launch.restoreFailed", failed, ex.Message), ex);
                    throw;
                }

                try
                {
                    ModProfileService.CommitLaunchChanges(applied.Store);
                }
                catch (Exception ex)
                {
                    PathsConfig.AppendLauncherLog($"Game started but profile state could not be saved: {ex}");
                    throw new IOException(HostStrings.Get("launch.profileFailed"), ex);
                }
            }
            finally
            {
                ModProfileService.EndLaunchChanges();
            }

            if (applied.ProfileName != null)
                platform.EmitToast(HostStrings.Format("launch.switched", applied.ProfileName, applied.EnabledCount), "PROFILE_SWITCHED");
            platform.EmitProgress("launch", HostStrings.Get("launch.launching"), 100, done: true);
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
            platform.EmitProgress("preflight", HostStrings.Get("launch.checking"), 15);
            var scan = ModService.ScanMods();
            if (scan.DuplicateIds.Count > 0)
                platform.EmitToast(HostStrings.Format("launch.duplicates", scan.DuplicateIds.Count), "MOD_DUPLICATES_WARNING");
        }

        bool installed = SmapiCoreManager.IsInstalled;
        string version = installed ? SmapiCoreManager.GetInstalledSmapiVersion() : "";
        if (!SmapiCoreManager.IsVersionSupported(version))
        {
            string message = installed
                ? HostStrings.Format("launch.updating", version)
                : HostStrings.Get("launch.installing");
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
