using System.Net;
using System.Net.Sockets;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using Newtonsoft.Json.Serialization;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

internal sealed class PortInUseException : IOException;
internal sealed class NoCustomRelayException : IOException;

[JsonObject(NamingStrategyType = typeof(CamelCaseNamingStrategy))]
internal sealed record CoopPreflight(bool SmapiInstalled, bool PluginInstalled, bool PluginEnabled,
    string? PluginVersion, bool PluginRemoteCoopEnabled)
{
    public string PluginMinVersion => "2.1.0";
    public bool PluginVersionOk => PluginVersion is { Length: <= 128 } version &&
        Regex.IsMatch(version, @"\A(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}(-[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*)?(\+[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*)?\z") &&
        ModCompatService.CompareVersions(version, PluginMinVersion) >= 0;
    public bool Ready => SmapiInstalled && PluginInstalled && PluginEnabled && PluginVersionOk && PluginRemoteCoopEnabled;

    internal static CoopPreflight Read()
    {
        string? dll = ModFixService.FindPluginFiles("MobileCoopEnhancer")
            .OrderBy(path => path, StringComparer.OrdinalIgnoreCase).FirstOrDefault();
        string? dir = Path.GetDirectoryName(dll);
        JObject Metadata(string name)
        {
            if (dir == null) return new();
            try { return JObject.Parse(File.ReadAllText(Path.Combine(dir, name))); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return new(); }
        }
        var config = Metadata("config.json");
        bool Enabled(string key) => config.GetValue(key, StringComparison.OrdinalIgnoreCase) is not JValue { Value: false };
        return new(SmapiCoreManager.IsInstalled, dll != null,
            dll?.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) == true && Enabled("Enabled"),
            Metadata("info.json")["version"]?.ToString(), Enabled("EnableRemoteCoop"));
    }
}

internal static class CoopDiagnostics
{
    internal static void CheckHostPort(int port)
    {
        using var socket = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        try { socket.Bind(new IPEndPoint(IPAddress.Any, CoopInviteCodec.CheckPort(port))); }
        catch (SocketException e) when (e.SocketErrorCode == SocketError.AddressAlreadyInUse)
        {
            throw new PortInUseException();
        }
    }

    // Lidgren header: type, sequence/fragment flags (16 bits), payload bit length (16 bits).
    // Retry up to 3 probes (1.2s each) to tolerate UDP loss or transient host frame stalls.
    internal static async Task<bool> DiscoverAsync(int port, CancellationToken token)
    {
        int targetPort = CoopInviteCodec.CheckPort(port);
        for (int attempt = 0; attempt < 3; attempt++)
        {
            token.ThrowIfCancellationRequested();
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(token);
            timeout.CancelAfter(1200);
            using var udp = new UdpClient(AddressFamily.InterNetwork);
            try
            {
                udp.Connect(IPAddress.Loopback, targetPort);
                await udp.SendAsync(new byte[] { 136, 0, 0, 0, 0 }, timeout.Token);
                while (true)
                {
                    var packet = (await udp.ReceiveAsync(timeout.Token)).Buffer;
                    if (IsFarm(packet)) return true;
                }
            }
            catch (OperationCanceledException) when (!token.IsCancellationRequested) { }
            catch (SocketException) { }
        }
        return false;
    }

    internal static bool IsFarm(ReadOnlySpan<byte> packet)
    {
        if (packet.Length < 6 || packet[0] != 137 || (packet[1] & 1) != 0) return false;
        int bits = packet[3] | packet[4] << 8;
        int protocolLength = packet[5];
        return protocolLength is > 0 and < 128 && bits <= (packet.Length - 5) * 8 &&
            bits >= (protocolLength + 15) * 8 &&
            packet[(6 + protocolLength)..].StartsWith("\rStardewValley"u8);
    }

    // Stable action identifiers let the UI present advice in the current language.
    internal static string[] Suggestions(CoopPreflight check, CoopState state, string? role, bool? farm)
    {
        var actions = new List<string>();
        if (!check.Ready) actions.Add("checkPlugins");
        if (state == CoopState.Idle) actions.Add("createOrJoin");
        if (state is CoopState.Failed or CoopState.Reconnecting) actions.Add("checkNetwork");
        if (role == "guest" && farm != true) actions.Add(farm == false ? "openFarm" : "connectHost");
        if (role == "host" && state == CoopState.GameReady) actions.Add("hostFarm");
        return actions.ToArray();
    }

    // Only emit fixed labels, booleans and counters. Never serialize raw session or plugin strings.
    internal static string Report(CoopPreflight check, bool running, CoopState state, string? role,
        CoopNetworkInfo? info, bool? farm)
    {
        string player = role is "host" or "guest" ? role : "none";
        string path = info?.Transport is "relay" or "p2p" ? info.Transport : "none";
        return $"""
            ReSDW / Remote Co-op
            SMAPI={check.SmapiInstalled} MobileCoopEnhancer={check.PluginInstalled} enabled={check.PluginEnabled}
            version>=2.1.0={check.PluginVersionOk} remote={check.PluginRemoteCoopEnabled}
            EasyTier={running} state={state} role={player} assigned={info?.Assigned == true} link={info?.HasLink == true}
            peers={info?.PeerCount ?? 0} path={path} RTT(ms)={info?.RttMs?.ToString() ?? "-"}
            discovery={farm?.ToString() ?? "skipped"}
            """;
    }
}
