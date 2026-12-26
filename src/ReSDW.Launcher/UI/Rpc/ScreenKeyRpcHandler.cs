using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Handles dedicated ScreenKeyOverlay visual editor, presets, and SDWKEY1 share-code RPCs.
/// </summary>
public sealed class ScreenKeyRpcHandler
{
    private readonly AndroidPlatformBridge _platform;

    public ScreenKeyRpcHandler(AndroidPlatformBridge platform)
    {
        _platform = platform;
    }

    public bool TryDispatch(string method, JObject payload, out Task<object?> resultTask)
    {
        switch (method)
        {
            case "getScreenKeyState":
                resultTask = Task.FromResult<object?>(ScreenKeyService.GetState());
                return true;

            case "saveScreenKeyConfig":
                resultTask = Task.FromResult<object?>(
                    ScreenKeyService.SaveConfig(payload["config"] as JObject ?? payload));
                return true;

            case "saveScreenKeyPreset":
                resultTask = Task.FromResult<object?>(
                    ScreenKeyService.SavePreset(payload["preset"] as JObject ?? payload));
                return true;

            case "createScreenKeyPreset":
                resultTask = Task.FromResult<object?>(ScreenKeyService.CreatePreset(
                    payload["name"]?.ToString() ?? "",
                    payload["copyFromPresetId"]?.ToString()));
                return true;

            case "importScreenKeyShareCode":
                resultTask = Task.FromResult<object?>(
                    ScreenKeyService.ImportShareCode(payload["code"]?.ToString() ?? ""));
                return true;

            case "deleteScreenKeyPreset":
                ScreenKeyService.DeletePreset(payload["id"]?.ToString() ?? "");
                resultTask = Task.FromResult<object?>(new { ok = true });
                return true;

            case "encodeScreenKeyShareCode":
            {
                var preset = payload["preset"] as JObject ?? throw new ArgumentException(HostStrings.Get("rpc.preset"));
                string code = ScreenKeyService.EncodePresetShareCode(preset);
                _platform.CopyToClipboard(code);
                resultTask = Task.FromResult<object?>(new { ok = true, code });
                return true;
            }

            case "syncModConfigHotkey":
            {
                string modId = payload["modId"]?.ToString() ?? "";
                string bindingKey = payload["bindingKey"]?.ToString() ?? "";
                var keys = (payload["keys"] as JArray)?.Select(t => t.ToString()).ToList() ?? [];
                resultTask = Task.FromResult<object?>(ScreenKeyService.SyncModConfigHotkey(modId, bindingKey, keys));
                return true;
            }

            default:
                resultTask = Task.FromResult<object?>(null);
                return false;
        }
    }
}
