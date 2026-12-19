using Newtonsoft.Json.Linq;

namespace ReSDW.Launcher.Services;

internal sealed record CoopNetworkInfo(bool Assigned, string? Transport, int? RttMs, bool HasLink = true, int PeerCount = 1)
{
    internal string? VirtualIp { get; init; }

    internal CoopState NextState(bool host, bool previouslyConnected, CoopState current)
    {
        if (Assigned && Transport != null)
            return current is CoopState.PeerConnected or CoopState.GameReady
                ? CoopState.GameReady : CoopState.PeerConnected;
        if (!Assigned) return previouslyConnected ? CoopState.Reconnecting : CoopState.Connecting;
        if (host && HasLink) return CoopState.GameReady;
        if (previouslyConnected) return CoopState.Reconnecting;
        return HasLink ? CoopState.WaitingForHost : CoopState.Connecting;
    }

    private static IEnumerable<JObject> Items(JToken? token) =>
        token is JArray array ? array.OfType<JObject>() : [];

    private static string? Address(JToken? token)
    {
        // common.Ipv4Inet contains a network-order u32, unlike NodeInfo's display string.
        if (token is JObject ip && ip["address"] is JObject addr && (uint?)addr["addr"] is uint n)
            return $"{n >> 24}.{n >> 16 & 255}.{n >> 8 & 255}.{n & 255}";
        return token?.Type == JTokenType.String ? token.ToString().Split('/')[0] : null;
    }

    private static string? DefaultConnection(JToken? id)
    {
        if (id is not JObject parts) return (string?)id;
        string hex = string.Concat(Enumerable.Range(1, 4).Select(i => ((uint?)parts[$"part{i}"])?.ToString("x8")));
        return Guid.TryParseExact(hex, "N", out var guid) ? guid.ToString() : null;
    }

    internal static CoopNetworkInfo Parse(string json, bool host)
    {
        var root = JObject.Parse(json);
        if ((bool?)root["running"] != true || !string.IsNullOrEmpty((string?)root["error_msg"]))
            throw new InvalidOperationException();
        string? own = Address(root.SelectToken("my_node_info.virtual_ipv4"));
        bool assigned = host ? own == CoopConfigBuilder.VirtualHost :
            own != CoopConfigBuilder.VirtualHost && own?.StartsWith("10.126.126.", StringComparison.Ordinal) == true;
        var pairs = Items(root["peer_route_pairs"]).ToArray();
        var peers = Items(root["peers"]).Concat(pairs.Select(p => p["peer"]).OfType<JObject>()).ToArray();
        var routes = Items(root["routes"]).Concat(pairs.Select(p => p["route"]).OfType<JObject>());
        var players = routes.Where(r =>
        {
            string? ip = Address(r["ipv4_addr"]);
            uint? next = (uint?)r["next_hop_peer_id_latency_first"] ?? (uint?)r["next_hop_peer_id"];
            return ip != own && ip?.StartsWith("10.126.126.", StringComparison.Ordinal) == true
                && (uint?)r["peer_id"] > 0 && next > 0 && (next != (uint?)r["peer_id"] ||
                    peers.Any(p => (uint?)p["peer_id"] == next &&
                        Items(p["conns"]).Any(c => (bool?)c["is_closed"] != true)));
        }).DistinctBy(r => (uint?)r["peer_id"]).OrderBy(r => (uint?)r["peer_id"]).ToArray();
        foreach (var route in players)
        {
            string? address = Address(route["ipv4_addr"]);
            if ((address == CoopConfigBuilder.VirtualHost) == host) continue;

            uint? target = (uint?)route["peer_id"];
            uint? next = (uint?)route["next_hop_peer_id_latency_first"] ?? (uint?)route["next_hop_peer_id"];
            if (target is null or 0 || next is null or 0) continue;
            if (next != target)
            {
                bool preferredPath = (uint?)route["next_hop_peer_id_latency_first"] != null;
                int? path = (int?)route[preferredPath ? "path_latency_latency_first" : "path_latency"];
                int? hops = (int?)route[preferredPath ? "cost_latency_first" : "cost"];
                // v2.6.4 peer_center/instance.rs assigns 500 per unknown hop at startup.
                if (path <= 0 || path == 500 * hops) path = null;
                return new(assigned, "relay", path, PeerCount: players.Length) { VirtualIp = own };
            }

            var peer = peers.FirstOrDefault(p => (uint?)p["peer_id"] == target);
            var links = Items(peer?["conns"]).Where(c => (bool?)c["is_closed"] != true).ToArray();
            if (links.Length == 0) continue;
            string? preferred = DefaultConnection(peer?["default_conn_id"]);
            long? us = links.OrderByDescending(c => preferred != null && (string?)c["conn_id"] == preferred)
                .ThenBy(c => (long?)c.SelectToken("stats.latency_us"))
                .Select(c => (long?)c.SelectToken("stats.latency_us")).FirstOrDefault(x => x > 0);
            int? ms = us.HasValue ? Math.Max(1, (int)Math.Round(us.Value / 1000d)) : null;
            return new(assigned, "p2p", ms, PeerCount: players.Length) { VirtualIp = own };
        }
        bool hasLink = peers.SelectMany(p => Items(p["conns"])).Any(c => (bool?)c["is_closed"] != true);
        return new(assigned, null, null, hasLink, players.Length) { VirtualIp = own };
    }
}
