using Newtonsoft.Json;
using ReSDW.Launcher.Game;

namespace ReSDW.Launcher.Core;

public sealed class ClonerState
{
    public long LauncherVersionCode { get; set; }
    public long LauncherLastUpdateTime { get; set; }
    public string GameVersion { get; set; } = string.Empty;
    public long GameLastUpdateTime { get; set; }
}

/// <summary>
/// Coordinates caching, Split APK asset/assembly cloning, Mono.Cecil IL rewriting,
/// and bundled SMAPI core verification.
/// </summary>
public static class GameCloner
{
    private const string GameRunningMessage = "游戏正在后台运行，请先退出游戏后再修复或准备游戏文件";

    public static bool IsCloneUpToDate()
    {
        if (!File.Exists(PathsConfig.ClonerStatePath)) return false;
        if (!File.Exists(PathsConfig.StardewDllPath)) return false;
        if (!File.Exists(Path.Combine(PathsConfig.AssembliesDir, "MonoGame.Framework.dll"))) return false;
        if (!File.Exists(Path.Combine(PathsConfig.AssembliesDir, "SkiaSharp.dll"))) return false;
        if (!Directory.Exists(PathsConfig.ContentDir)) return false;

        try
        {
            var state = JsonConvert.DeserializeObject<ClonerState>(File.ReadAllText(PathsConfig.ClonerStatePath));
            if (state == null) return false;
            return state.LauncherVersionCode == StardewApkTool.GetLauncherVersionCode()
                && state.LauncherLastUpdateTime == StardewApkTool.GetLauncherLastUpdateTime()
                && state.GameVersion == StardewApkTool.CurrentVersionString
                && state.GameLastUpdateTime == StardewApkTool.GameLastUpdateTime;
        }
        catch
        {
            return false;
        }
    }

    public static void ResetCloneState()
    {
        using var assembliesLock = SmapiCoreManager.LockAssemblies(GameRunningMessage);
        AtomicFile.TryDeleteFile(PathsConfig.ClonerStatePath);
        AtomicFile.TryDeleteFile(PathsConfig.BundledCoreVersionPath);
        AtomicFile.TryDeleteFile(PathsConfig.ModFixesInstallStatePath);
        StorageMaintenance.ClearSmapiRewriteCache();
    }

    public static void EnsureReady(Action<string, int>? onProgress = null)
    {
        using var assembliesLock = SmapiCoreManager.LockAssemblies(GameRunningMessage);
        SmapiCoreManager.RecoverPendingUpdate();
        PathsConfig.EnsureCoreDirectories(force: true);
        StardewApkTool.Refresh();

        if (!StardewApkTool.IsInstalled)
            throw new InvalidOperationException("未检测到《星露谷物语》，请先安装游戏本体");
        if (!StardewApkTool.IsGameVersionSupported)
            throw new InvalidOperationException(StardewApkTool.BuildUnsupportedMessage());

        bool needsClone = !IsCloneUpToDate();
        if (needsClone)
        {
            PathsConfig.AppendLauncherLog($"GameCloner: begin clone (game={StardewApkTool.CurrentVersionString}, {StardewApkTool.BuildDiagnosticLine()})");
            onProgress?.Invoke("正在提取游戏 Content 资源...", 25);
            GameAssetManager.VerifyAndExtractAssets(m => onProgress?.Invoke(m, 35));

            PathsConfig.AppendLauncherLog("GameCloner: extracting XABA assemblies...");
            onProgress?.Invoke("正在提取并合并 XABA 托管程序集...", 55);
            SmapiCoreManager.QuarantineStrayFileAtDirectory(PathsConfig.AssembliesDir);
            GameAssemblyManager.ExtractAllAssemblies(m => onProgress?.Invoke(m, 65));

            PathsConfig.AppendLauncherLog("GameCloner: applying Mono.Cecil host rewrite...");
            onProgress?.Invoke("正在应用 Mono.Cecil 宿主契约 IL 重写...", 78);
            ActivityMemberRewriter.RewriteStardewAssembly(PathsConfig.StardewDllPath, typeof(SMAPIActivity));

            var state = new ClonerState
            {
                LauncherVersionCode = StardewApkTool.GetLauncherVersionCode(),
                LauncherLastUpdateTime = StardewApkTool.GetLauncherLastUpdateTime(),
                GameVersion = StardewApkTool.CurrentVersionString,
                GameLastUpdateTime = StardewApkTool.GameLastUpdateTime
            };
            AtomicFile.WriteAllText(PathsConfig.ClonerStatePath, JsonConvert.SerializeObject(state, Formatting.Indented));
            StorageMaintenance.ClearSmapiRewriteCache();
            PathsConfig.AppendLauncherLog("GameCloner: clone state saved");
        }

        onProgress?.Invoke("正在检查 SMAPI 模组核心...", 88);
        SmapiCoreManager.EnsureInstalled(m => onProgress?.Invoke(m, 92));
        onProgress?.Invoke("启动环境已就绪", 100);
    }
}
