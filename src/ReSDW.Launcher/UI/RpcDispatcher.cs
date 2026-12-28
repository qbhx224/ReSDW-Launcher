using Android.App;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.UI.Rpc;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI;

public interface ILauncherUiHost
{
    Activity HostActivity { get; }
    void StartSafPicker(int requestCode);
    void ApplySystemBarStyle(bool isDark, string backgroundHex);
    void EmitEvent(string eventName, string payloadJson);
}

/// <summary>
/// Thin JSON-RPC router delegating Flutter bridge calls to modular domain handlers.
/// </summary>
public sealed class RpcDispatcher
{
    private readonly AndroidPlatformBridge _platform;
    private readonly ModsRpcHandler _mods;
    private readonly SavesRpcHandler _saves;
    private readonly SmapiRpcHandler _smapi;
    private readonly ScreenKeyRpcHandler _screenKey;
    private readonly SystemRpcHandler _system;

    public RpcDispatcher(ILauncherUiHost host)
    {
        _platform = new AndroidPlatformBridge(host);
        _mods = new ModsRpcHandler(_platform);
        _saves = new SavesRpcHandler(_platform);
        _smapi = new SmapiRpcHandler(_platform);
        _screenKey = new ScreenKeyRpcHandler(_platform);
        _system = new SystemRpcHandler(_platform);
        ModDownloadService.AttachEventEmitter((name, payload) =>
            host.EmitEvent(name, JsonConvert.SerializeObject(payload)));
    }

    public Task<object?> DispatchAsync(string method, JObject payload)
    {
        if (method.StartsWith("coop.", StringComparison.Ordinal)) return CoopRpcHandler.DispatchAsync(_platform.HostActivity, method, payload);
        if (_mods.TryDispatch(method, payload, out var modsTask)) return modsTask;
        if (_saves.TryDispatch(method, payload, out var savesTask)) return savesTask;
        if (_smapi.TryDispatch(method, payload, out var smapiTask)) return smapiTask;
        if (_screenKey.TryDispatch(method, payload, out var screenKeyTask)) return screenKeyTask;
        if (_system.TryDispatch(method, payload, out var sysTask)) return sysTask;

        throw new RpcException("UNKNOWN_METHOD", HostStrings.Format("rpc.unknown", method));
    }

    public void ImportFromContentUris(List<Android.Net.Uri> uris, string importKind)
    {
        if (string.Equals(importKind, "download_dir", StringComparison.OrdinalIgnoreCase) && uris.Count > 0)
        {
            ModDownloadService.SetCustomDownloadDirectory(uris[0]);
            return;
        }
        _system.ImportFromContentUris(uris, importKind);
    }

    public void EmitSystemThemeChanged() =>
        _platform.EmitSystemThemeChanged();
}
