using Android.App;
using Android.Content.PM;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Localization;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.UI.Rpc;

internal static class CoopRpcHandler
{
    internal static async Task<object?> DispatchAsync(Activity activity, string method, JObject payload)
    {
        try
        {
            switch (method)
            {
                case "coop.preflight": return CoopPreflight.Read();
                case "coop.diagnose": return await RemoteCoopService.DiagnoseAsync();
                case "coop.getStrategy": return CoopRelaySelector.Strategy;
                case "coop.saveStrategy":
                    CoopRelaySelector.Strategy = payload.Value<string>("strategy") ?? "";
                    return true;
                case "coop.getStatus": return RemoteCoopService.Status();
                case "coop.getRelays": return (await CoopRelaySelector.GetAsync()).SelectMany(g => g).ToArray();
                case "coop.probeRelays":
                    return (await CoopRelaySelector.ProbeAsync(strategy: CoopRelaySelector.Strategy, ignoreBackoff: true))
                        .Select(x => new { relay = x.Relay, handshakeMs = x.Ms }).ToArray();
                case "coop.saveCustomRelays":
                    if (payload["relays"] is not JArray values) throw new FormatException();
                    CoopRelaySelector.SaveCustom(values.Select(v => v.ToString().Trim()).ToArray());
                    return true;
                case "coop.parseInvite":
                    var room = CoopInviteCodec.Decode(payload.Value<string>("invite") ?? "");
                    return new { roomDisplayCode = room.RoomDisplayCode, hostPort = room.HostPort, relays = room.Relays };
                case "coop.createRoom":
                case "coop.joinRoom":
                    bool host = method == "coop.createRoom";
                    var invitation = host ? null : CoopInviteCodec.Decode(payload.Value<string>("invite") ?? "");
                    int port = payload.Value<int?>(host ? "hostPort" : "localPort") ?? CoopInviteCodec.DefaultPort;
                    CoopInviteCodec.CheckPort(port);
                    if (OperatingSystem.IsAndroidVersionAtLeast(33) &&
                        activity.CheckSelfPermission(Android.Manifest.Permission.PostNotifications) != Permission.Granted)
                        activity.RunOnUiThread(() => activity.RequestPermissions([Android.Manifest.Permission.PostNotifications], 4010));
                    return await RemoteCoopService.StartAsync(invitation, port);
                case "coop.disconnect":
                    RemoteCoopService.Disconnect();
                    return RemoteCoopService.Status();
                default: throw new RpcException("UNKNOWN_METHOD", HostStrings.Format("rpc.unknown", method));
            }
        }
        catch (PortInUseException) { throw new RpcException("PORT_IN_USE", HostStrings.Get("coop.portBusy")); }
        catch (NoCustomRelayException) { throw new RpcException("NO_CUSTOM_RELAY", HostStrings.Get("coop.noCustom")); }
        catch (RpcException) { throw; }
        catch (Exception e) when (e is FormatException or OverflowException or ArgumentException or InvalidCastException)
        {
            throw new RpcException("INVALID_ARGUMENT", HostStrings.Get("coop.invalid"));
        }
        catch
        {
            throw new RpcException("COOP_FAILED", HostStrings.Get("coop.Failed"));
        }
    }
}
