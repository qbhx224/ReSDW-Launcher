using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles SMAPI core distribution, SDWModFixes plugins, online mirror tests,
/// and generic schema-driven plugin config RPCs.
/// </summary>
public sealed class SmapiRpcHandler
{
    private readonly AndroidPlatformBridge _platform;

    public SmapiRpcHandler(AndroidPlatformBridge platform)
    {
        _platform = platform;
    }

    public bool TryDispatch(string method, JObject payload, out Task<object?> resultTask)
    {
        switch (method)
        {
            case "getModFixes":
                resultTask = Task.FromResult<object?>(ModFixService.ListPlugins());
                return true;

            case "toggleModFix":
                ModFixService.TogglePlugin(
                    payload["id"]?.ToString() ?? "",
                    payload["enable"]?.Value<bool>() ?? true);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "deleteModFix":
                ModFixService.DeletePlugin(payload["id"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "pickAndImportModFix":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickModFixArchive);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "pickAndImportSmapi":
                _platform.StartSafPicker(AndroidPlatformBridge.RequestPickSmapiArchive);
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "fetchOnlineRegistry":
                resultTask = OnlineRegistryService.FetchRegistryStatusAsync(
                    payload["forceRefresh"]?.Value<bool>() ?? false)
                    .ContinueWith<object?>(t => t.GetAwaiter().GetResult());
                return true;

            case "installOnlineSmapi":
                resultTask = InstallOnlineSmapiAsync();
                return true;

            case "installOnlineModFix":
                resultTask = InstallOnlineModFixAsync(payload["pluginId"]?.ToString() ?? "");
                return true;

            case "testDownloadMirrors":
                resultTask = OnlineRegistryService.TestMirrorsAsync()
                    .ContinueWith<object?>(t => t.GetAwaiter().GetResult());
                return true;

            case "getPluginConfig":
                resultTask = Task.FromResult<object?>(
                    PluginConfigService.ReadPluginConfig(payload["pluginId"]?.ToString() ?? ""));
                return true;

            case "savePluginConfig":
                resultTask = Task.FromResult<object?>(PluginConfigService.WritePluginConfig(
                    payload["pluginId"]?.ToString() ?? "",
                    payload["config"] as JObject ?? new JObject()));
                return true;

            case "getUpdateChannelStatus":
                resultTask = Task.FromResult<object?>(OnlineRegistryService.GetUpdateChannelStatus());
                return true;

            case "unlockBetaChannel":
                resultTask = UnlockBetaChannelAsync(payload["passcode"]?.ToString() ?? "");
                return true;

            case "exitBetaChannel":
                {
                    var res = OnlineRegistryService.ExitBetaChannel();
                    _platform.EmitRefresh();
                    resultTask = Task.FromResult<object?>(res);
                    return true;
                }

            default:
                resultTask = Task.FromResult<object?>(null);
                return false;
        }
    }

    private async Task<object?> InstallOnlineSmapiAsync()
    {
        string ver = await OnlineRegistryService.InstallOnlineSmapiAsync((msg, pct) =>
            _platform.EmitDownloadProgress("smapi", msg, pct, done: pct >= 100));
        _platform.EmitRefresh();
        return new { ok = true, version = ver };
    }

    private async Task<object?> InstallOnlineModFixAsync(string pluginId)
    {
        string name = await OnlineRegistryService.InstallOnlinePluginAsync(pluginId, (msg, pct) =>
            _platform.EmitDownloadProgress(pluginId, msg, pct, done: pct >= 100));
        _platform.EmitRefresh();
        return new { ok = true, name };
    }

    private async Task<object?> UnlockBetaChannelAsync(string passcode)
    {
        var res = await OnlineRegistryService.VerifyAndUnlockBetaChannelAsync(passcode);
        _platform.EmitRefresh();
        return res;
    }
}
