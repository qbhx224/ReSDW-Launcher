namespace ReSDW.Launcher.Core;

/// <summary>
/// On-demand cache clearing for SMAPI's ModRewriteCache (.mcache) when upgrading SMAPI/game
/// or when the user manually clears cache in settings.
/// (Ongoing LRU eviction and save-backups retention are handled natively by SMAPI-Android 4.5.2.1+.)
/// </summary>
public static class StorageMaintenance
{
    public static int ClearSmapiRewriteCache()
    {
        try
        {
            string dir = PathsConfig.SmapiModRewriteCacheDir;
            if (!Directory.Exists(dir)) return 0;

            int deleted = 0;
            foreach (string file in Directory.EnumerateFiles(dir, "*", SearchOption.AllDirectories))
            {
                AtomicFile.TryDeleteFile(file);
                deleted++;
            }
            if (deleted > 0)
            {
                PathsConfig.AppendLauncherLog($"Cleared {deleted} SMAPI ModRewriteCache file(s)");
            }
            return deleted;
        }
        catch
        {
            return 0;
        }
    }
}
