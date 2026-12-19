using System.IO.Compression;
using HarmonyLib;
using Microsoft.Xna.Framework;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Extracts Stardew Valley's assets/Content from split_content.apk and intercepts
/// MonoGame TitleContainer.OpenStream via Harmony so the game and SMAPI read from ExternalFilesDir.
/// </summary>
[HarmonyPatch]
public static class GameAssetManager
{
    public delegate Stream? OnOpenStreamDelegate(string assetName);
    public static OnOpenStreamDelegate? OnOpenStream;

    public static int VerifyAndExtractAssets(Action<string>? onProgress = null)
    {
        string contentApk = StardewApkTool.ContentApkPath
            ?? StardewApkTool.BaseApkPath
            ?? throw new InvalidOperationException(HostStrings.Get("game.contentMissing"));

        Directory.CreateDirectory(PathsConfig.AssetsDir);
        onProgress?.Invoke(HostStrings.Get("game.assets"));

        if (NativeCoreInterop.TryExtractStardewContent(contentApk, PathsConfig.AssetsDir, out int rustFiles, out _))
        {
            PathsConfig.AppendLauncherLog($"Rust extracted {rustFiles} content assets");
            return rustFiles;
        }

        int count = 0;
        using var zip = ZipFile.OpenRead(contentApk);
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name) || !entry.FullName.StartsWith("assets/Content", StringComparison.Ordinal))
                continue;

            string rel = entry.FullName.Substring("assets/".Length);
            string dest = PathsConfig.ResolveSafeChild(PathsConfig.AssetsDir, rel);
            string? dir = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
            entry.ExtractToFile(dest, overwrite: true);
            count++;
        }

        PathsConfig.AppendLauncherLog($"Managed C# extracted {count} content assets");
        return count;
    }

    [HarmonyPrefix]
    [HarmonyPatch(typeof(TitleContainer), nameof(TitleContainer.OpenStream))]
    private static bool PrefixOpenStream(ref Stream __result, string name)
    {
        __result = OpenRedirectedStream(name);
        return false;
    }

    public static Stream OpenRedirectedStream(string assetName)
    {
        string safe = PathsConfig.SafePath(assetName);
        if (OnOpenStream != null)
        {
            var custom = OnOpenStream(safe);
            if (custom != null) return custom;
        }

        string fullPath = Path.Combine(PathsConfig.AssetsDir, safe);
        return File.OpenRead(fullPath);
    }
}
