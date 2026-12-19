using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Core;

internal static class CoopTests
{
    private static void Check(bool valid, string message)
    {
        if (!valid) throw new Exception(message);
    }

    private static void Reject(Action action)
    {
        try { action(); }
        catch (FormatException) { return; }
        throw new Exception("Expected invalid co-op input to be rejected");
    }

    internal static void Run()
    {
        string[] nodes = ["tcp://one.example.org:11010", "wss://two.example.org/ws"];
        var room = CoopInviteCodec.Create(nodes, 25000);
        var code = CoopInviteCodec.Encode(room);
        var decoded = CoopInviteCodec.Decode(code);
        Check(code.StartsWith("RESDW1-") && !code.Contains('=') && decoded.Secret == room.Secret
            && decoded.NetworkName == room.NetworkName && decoded.RoomDisplayCode.Length == 6
            && decoded.RoomDisplayCode == room.RoomDisplayCode && decoded.HostPort == 25000
            && decoded.Relays.SequenceEqual(nodes), "Invitation round trip");
        var another = CoopInviteCodec.Create(nodes);
        Check(another.Secret.Length >= 32 && another.Secret != room.Secret
            && another.NetworkName != room.NetworkName && another.HostPort == 24642, "Room entropy");
        Reject(() => CoopInviteCodec.Decode(code[..10] + (code[10] == 'A' ? 'B' : 'A') + code[11..]));
        Reject(() => CoopInviteCodec.Decode(room.RoomDisplayCode));
        Reject(() => CoopInviteCodec.Create(nodes, 65536));
        Reject(() => CoopInviteCodec.Create(["tcp://example.org:80\"\n[flags]"]));

        var host = CoopConfigBuilder.Build(room, true, 25000, nodes);
        var guest = CoopConfigBuilder.Build(room, false, 26000, nodes);
        foreach (string config in new[] { host, guest })
            Check(config.Contains("no_tun = true") && config.Contains("latency_first = true")
                && config.Contains("[[acl.acl_v1.chains]]") && config.Contains("chain_type = 1")
                && config.Contains("default_action = 2") && config.Contains(room.Secret), "Common TOML");
        Check(host.Contains("10.126.126.1/24") && host.Contains("[[acl.acl_v1.chains.rules]]")
            && host.Contains("protocol = 2") && host.Contains("action = 1") && host.Contains("ports = [\"25000\"]")
            && !host.Contains("port_forward"), "Host UDP ACL");
        Check(guest.Contains("dhcp = true") && guest.Contains("[[port_forward]]") && guest.Contains("proto = \"udp\"")
            && guest.Contains("127.0.0.1:26000") && guest.Contains("10.126.126.1:25000")
            && !guest.Contains(".rules]]"), "Guest forwarding");

        var session = new CoopSession(Guid.NewGuid(), "guest", room.RoomDisplayCode,
            new("127.0.0.1", 26000), "relay", 62, "GameReady", DateTime.UtcNow.AddMinutes(1));
        CoopSessionStore.Write(session);
        string saved = File.ReadAllText(CoopSessionStore.SessionFilePath);
        Check(!saved.Contains(room.Secret) && !saved.Contains(code) && !saved.Contains("network_secret")
            && !saved.Contains(room.NetworkName) && (int?)JObject.Parse(saved)["schemaVersion"] == 1
            && CoopSessionStore.Read() == session, "Private session schema");
        Reject(() => CoopSessionStore.Write(session with { RoomDisplayCode = code }));
        CoopSessionStore.Write(session with { ExpiresAtUtc = DateTime.UtcNow.AddSeconds(-1) });
        Check(CoopSessionStore.Read() == null, "Expired session");
        CoopSessionStore.Clear();
        Check(!File.Exists(CoopSessionStore.SessionFilePath), "Session cleanup");

        Check(OnlineRegistryService.ParseCoopRelays(new()).Length == 0, "Legacy registry");
        var online = OnlineRegistryService.ParseCoopRelays(JObject.Parse("""
            {"coopRelays":[{"uri":"tcp://one.example.org:11010","id":"one"},
             {"uri":"tcp://disabled.example.org:80","enabled":false},{"uri":"file:///bad"}]}
            """));
        CoopRelay[] cached = [new("two", "two", nodes[1])];
        CoopRelay[] custom = [new("custom", "custom", "tcp://three.example.org:8888")];
        var groups = CoopRelaySelector.Sources(online, cached, TimeSpan.FromHours(23), custom);
        Check(groups[0].Single().Id == "one" && groups[1].Single().Id == "two" && groups[2].Length >= 2
            && groups[3].Single().Id == "custom", "Fallback order");
        Check(CoopRelaySelector.Sources([], cached, TimeSpan.FromHours(24), custom)[1].Length == 0, "Cache expiry");
        Check(CoopRelaySelector.SelectPeers(nodes, [nodes[1], custom[0].Uri]).SequenceEqual([.. nodes, custom[0].Uri]),
            "Host rendezvous priority");

        const string status = """
            {"running":true,"my_node_info":{"virtual_ipv4":{"address":{"addr":176061954}}},
             "routes":[{"peer_id":8,"ipv4_addr":{"address":{"addr":176061953}},"next_hop_peer_id":8}],
             "peers":[{"peer_id":8,"conns":[{"stats":{"latency_us":27500}}]},
                      {"peer_id":2,"conns":[{"stats":{"latency_us":500}}]}]}
            """;
        Check(CoopNetworkInfo.Parse(status, false) == new CoopNetworkInfo(true, "p2p", 28) { VirtualIp = "10.126.126.2" }, "Direct player RTT");
        var data = JObject.Parse(status);
        var route = data["routes"]![0]!;
        route["next_hop_peer_id_latency_first"] = 2;
        route["cost_latency_first"] = 2;
        route["path_latency_latency_first"] = 1000;
        Check(CoopNetworkInfo.Parse(data.ToString(), false).RttMs == null, "Unknown relay hop costs");
        route["path_latency_latency_first"] = 62;
        data["peer_route_pairs"] = new JArray(new JObject { ["route"] = route.DeepClone() });
        data.Remove("routes");
        Check(CoopNetworkInfo.Parse(data.ToString(), false) == new CoopNetworkInfo(true, "relay", 62) { VirtualIp = "10.126.126.2" }, "Preferred relay path");
        data.Remove("peer_route_pairs");
        var waiting = CoopNetworkInfo.Parse(data.ToString(), false);
        Check(waiting.RttMs == null && waiting.NextState(false, false, CoopState.Connecting) == CoopState.WaitingForHost,
            "Exclude public node RTT");
        var linked = CoopNetworkInfo.Parse(status, false);
        Check(linked.NextState(false, false, CoopState.WaitingForHost) == CoopState.PeerConnected &&
            linked.NextState(false, true, CoopState.PeerConnected) == CoopState.GameReady &&
            (linked with { Assigned = false }).NextState(false, false, CoopState.Connecting) == CoopState.Connecting &&
            (linked with { Assigned = false }).NextState(false, true, CoopState.GameReady) == CoopState.Reconnecting &&
            waiting.NextState(false, true, CoopState.GameReady) == CoopState.Reconnecting &&
            linked.NextState(false, true, CoopState.Reconnecting) == CoopState.PeerConnected, "Guest reconnect");
        var hostData = JObject.Parse(status);
        hostData["my_node_info"]!["virtual_ipv4"] = "10.126.126.1/24";
        hostData["routes"]![0]!["ipv4_addr"] = "10.126.126.2/24";
        var second = (JObject)hostData["routes"]![0]!.DeepClone();
        second["peer_id"] = 9;
        second["ipv4_addr"] = "10.126.126.3/24";
        ((JArray)hostData["routes"]!).Add(second);
        hostData["peer_route_pairs"] = new JArray(new JObject { ["route"] = second.DeepClone() });
        Check(CoopNetworkInfo.Parse(hostData.ToString(), true).PeerCount == 2, "Distinct remote players");
        var hostInfo = CoopNetworkInfo.Parse(hostData.ToString(), true);
        Check(hostInfo.Transport == "p2p" && hostInfo.Assigned, "Host sees guest");
        hostData.Remove("routes");
        hostData.Remove("peer_route_pairs");
        var alone = CoopNetworkInfo.Parse(hostData.ToString(), true);
        Check(alone.PeerCount == 0 && alone.NextState(true, true, CoopState.GameReady) == CoopState.GameReady,
            "Last player left a healthy room");
        hostData.Remove("peers");
        Check(CoopNetworkInfo.Parse(hostData.ToString(), true).NextState(true, true, CoopState.GameReady)
            == CoopState.Reconnecting, "Host lost network");

        (CoopRelay, int)[] measured = [(groups[0][0], 150), (groups[3][0], 15), (groups[1][0], 130)];
        foreach (string strategy in new[] { "smart", "preferCustom", "customOnly" })
        {
            CoopRelaySelector.Strategy = strategy;
            var ranked = CoopRelaySelector.Rank(measured, CoopRelaySelector.Strategy);
            Check(ranked.First().Ms == 15 && ranked.Length == (strategy == "customOnly" ? 1 : 3), strategy);
        }
        measured[1] = (groups[3][0], 220);
        Check(CoopRelaySelector.Rank(measured, "smart")[0].Ms == 130 &&
            CoopRelaySelector.Rank(measured, "preferCustom")[0].Ms == 220 &&
            CoopRelaySelector.Rank([measured[0]], "customOnly").Length == 0, "Slow custom node");
        CoopRelaySelector.Strategy = "smart";
        Reject(() => CoopDiagnostics.CheckHostPort(1023));
        using (var server = new System.Net.Sockets.UdpClient(new System.Net.IPEndPoint(System.Net.IPAddress.Any, 0)))
        {
            int port = ((System.Net.IPEndPoint)server.Client.LocalEndPoint!).Port;
            try { CoopDiagnostics.CheckHostPort(port); throw new Exception("Occupied UDP port accepted"); }
            catch (PortInUseException) { }
            var probe = CoopDiagnostics.DiscoverAsync(port, default);
            var dropped = server.ReceiveAsync().WaitAsync(TimeSpan.FromSeconds(2)).GetAwaiter().GetResult();
            Check(dropped.Buffer.SequenceEqual(new byte[] { 136, 0, 0, 0, 0 }), "Discovery header (attempt 1 dropped)");
            var request = server.ReceiveAsync().WaitAsync(TimeSpan.FromSeconds(3)).GetAwaiter().GetResult();
            Check(request.Buffer.SequenceEqual(new byte[] { 136, 0, 0, 0, 0 }), "Discovery retry header");
            byte[] reply = [137, 0, 0, 128, 0, 1, 49, 13, .. "StardewValley"u8];
            Check(!CoopDiagnostics.IsFarm(reply[..8]), "Reject truncated payload");
            server.Send(reply, reply.Length, request.RemoteEndPoint);
            Check(probe.GetAwaiter().GetResult(), "Farm discovered on retry");
        }
        CoopRelaySelector.ClearBackoff();
        string plugin = Directory.CreateDirectory(Path.Combine(PathsConfig.ModFixesDir, "MobileCoopEnhancer")).FullName;
        string dll = Path.Combine(plugin, "MobileCoopEnhancer.dll");
        File.WriteAllText(dll + ".disabled", "");
        File.WriteAllText(Path.Combine(plugin, "info.json"), """{"version":"2.1.0"}""");
        Check(CoopPreflight.Read() is { PluginInstalled: true, PluginEnabled: false, PluginRemoteCoopEnabled: true },
            "Disabled plugin and remote defaults");
        File.Move(dll + ".disabled", dll);
        File.WriteAllText(Path.Combine(plugin, "config.json"), """{"EnableRemoteCoop":false}""");
        Check(CoopPreflight.Read() is { PluginEnabled: true, PluginVersionOk: true, PluginRemoteCoopEnabled: false, Ready: false },
            "Remote config switch");
        var env = new CoopPreflight(true, true, true, "2.1.0", true);
        Check(env.Ready && !(env with { PluginVersion = "2.1.0-beta.1" }).Ready &&
            (env with { PluginVersion = "2.1.1+build" }).Ready && !(env with { PluginRemoteCoopEnabled = false }).Ready,
            "Preflight version and switches");
        string report = CoopDiagnostics.Report(env with { PluginVersion = code }, true, CoopState.GameReady,
            room.Secret, linked with { Transport = "192.168.1.2" }, true);
        Check(!report.Contains(code) && !report.Contains(room.Secret) && !report.Contains("192.168") &&
            !report.Contains("10.126") && !report.Contains("127.0"), "Redacted report");
        Console.WriteLine("Passed co-op invitation, TOML/ACL, session, relay selection, route telemetry and recovery tests.");
    }
}
