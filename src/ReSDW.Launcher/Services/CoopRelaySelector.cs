using System.Collections.Concurrent;
using System.Diagnostics;
using System.Net.Sockets;
using System.Net.WebSockets;
using Newtonsoft.Json;
using Newtonsoft.Json.Serialization;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

[JsonObject(NamingStrategyType = typeof(CamelCaseNamingStrategy))]
internal sealed record CoopRelay(string Id, string Name, string Uri, string Region = "", int Priority = 0, string Source = "");

internal static class CoopRelaySelector
{
    // Public rendezvous endpoints, not guarantees of available relay bandwidth.
    private static readonly CoopRelay[] BuiltIn =
    [
        new("cn-sh", "Shanghai (CN)", "tcp://et1.fuis.top:11010", "CN", 100),
        new("cn-wh", "Wuhan WSS (CN)", "wss://et.chinokou.cn:443", "CN", 95),
        new("cn-gz", "Guangzhou (CN)", "tcp://183.230.36.171:11010", "CN", 90)
    ];
    private static string Cache => Path.Combine(PathsConfig.InternalConfigDir, "coop-relays.json");
    private static string Custom => Path.Combine(PathsConfig.InternalConfigDir, "coop-custom.json");
    private static readonly ConcurrentDictionary<string, DateTime> RetryAfter = new();
    private static readonly SemaphoreSlim Slots = new(4);

    private static string StrategyFile => Path.Combine(PathsConfig.InternalConfigDir, "coop-strategy.txt");

    internal static string Strategy
    {
        get
        {
            try
            {
                string value = File.ReadAllText(StrategyFile);
                return value is "customOnly" or "preferCustom" ? value : "smart";
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return "smart"; }
        }
        set
        {
            if (value is not ("smart" or "preferCustom" or "customOnly")) throw new FormatException();
            AtomicFile.WriteAllText(StrategyFile, value);
        }
    }

    internal static bool Valid(string? value)
    {
        if (value is not { Length: > 0 and <= 300 } ||
            !value.All(c => char.IsAsciiLetterOrDigit(c) || ".-_:[]/".Contains(c)) ||
            !Uri.TryCreate(value, UriKind.Absolute, out var uri) ||
            uri.Scheme is not ("tcp" or "wss") || uri.Port is < 1 or > 65535 ||
            uri.HostNameType is not (UriHostNameType.Dns or UriHostNameType.IPv4 or UriHostNameType.IPv6)
            || uri.IsLoopback || uri.Scheme == "tcp" && uri.AbsolutePath is not ("" or "/"))
            return false;
        return value.StartsWith(uri.Scheme + "://", StringComparison.Ordinal);
    }

    internal static void ClearBackoff() => RetryAfter.Clear();

    internal static void SaveCustom(string[] values)
    {
        if (values.Length > 16 || !values.All(Valid)) throw new FormatException();
        AtomicFile.WriteAllText(Custom, JsonConvert.SerializeObject(
            values.Distinct().Select(uri => new CoopRelay(uri, uri, uri))));
        RetryAfter.Clear();
    }

    private static CoopRelay[] Read(string path)
    {
        try { return JsonConvert.DeserializeObject<CoopRelay[]>(File.ReadAllText(path)) ?? []; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return []; }
    }

    internal static CoopRelay[][] Sources(CoopRelay[] online, CoopRelay[] cached, TimeSpan age, CoopRelay[] custom)
    {
        var seen = new HashSet<string>();
        CoopRelay[] Filter(CoopRelay[] rows, string source) => rows
            .Where(r => Valid(r?.Uri) && seen.Add(r!.Uri))
            .Select(r => r with { Source = source }).ToArray();
        var user = Filter(custom, "custom");
        return [Filter(online, "online"), age >= TimeSpan.Zero && age < TimeSpan.FromHours(24) ? Filter(cached, "cache") : [],
            Filter(BuiltIn, "builtIn"), user];
    }

    internal static async Task<CoopRelay[][]> GetAsync(CancellationToken token = default)
    {
        CoopRelay[] online = [];
        try
        {
            online = await OnlineRegistryService.FetchCoopRelaysAsync()
                .WaitAsync(TimeSpan.FromMilliseconds(1200), token);
        }
        catch (Exception) when (!token.IsCancellationRequested) { /* Offline or legacy registry. */ }
        return Sources(online, Read(Cache), DateTime.UtcNow - File.GetLastWriteTimeUtc(Cache), Read(Custom));
    }

    private static async Task<int?> MeasureAsync(string endpoint, CancellationToken token, bool ignoreBackoff = false)
    {
        if (!ignoreBackoff && RetryAfter.TryGetValue(endpoint, out var retry) && retry > DateTime.UtcNow) return null;
        await Slots.WaitAsync(token);
        try
        {
            var uri = new Uri(endpoint);
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(token);
            timeout.CancelAfter(uri.Scheme == "wss" ? 2500 : 1500);
            var timer = Stopwatch.StartNew();
            if (uri.Scheme == "wss")
            {
                using var ws = new ClientWebSocket();
                await ws.ConnectAsync(uri, timeout.Token);
            }
            else
            {
                using var tcp = new TcpClient();
                await tcp.ConnectAsync(uri.IdnHost, uri.Port, timeout.Token);
            }
            RetryAfter.TryRemove(endpoint, out _);
            return (int)timer.ElapsedMilliseconds;
        }
        catch (Exception e) when (e is SocketException or WebSocketException or OperationCanceledException or IOException)
        {
            if (!token.IsCancellationRequested) RetryAfter[endpoint] = DateTime.UtcNow.AddMinutes(5);
            return null;
        }
        finally { Slots.Release(); }
    }

    internal static async Task<(CoopRelay Relay, int Ms)[]> ProbeAsync(CancellationToken token = default, string strategy = "smart", bool ignoreBackoff = false)
    {
        using var budget = CancellationTokenSource.CreateLinkedTokenSource(token);
        budget.CancelAfter(5000);
        var groups = strategy == "customOnly"
            ? Sources([], [], TimeSpan.Zero, Read(Custom))
            : await GetAsync(budget.Token);
        var candidates = strategy == "customOnly" ? groups[3] : groups[3].Concat(groups.Take(3).SelectMany(g => g));
        var times = new ConcurrentDictionary<string, int>();
        try
        {
            await Parallel.ForEachAsync(candidates,
                new ParallelOptions { MaxDegreeOfParallelism = 4, CancellationToken = budget.Token },
                async (relay, ct) =>
                {
                    if (await MeasureAsync(relay.Uri, ct, ignoreBackoff) is int ms) times[relay.Uri] = ms;
                });
        }
        catch (OperationCanceledException) when (!token.IsCancellationRequested) { }
        token.ThrowIfCancellationRequested();
        var verified = groups[0].Where(r => times.ContainsKey(r.Uri)).ToArray();
        if (verified.Length > 0)
        {
            try { AtomicFile.WriteAllText(Cache, JsonConvert.SerializeObject(verified)); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                // A failed cache refresh must not discard this round's reachable peers.
            }
        }
        return Rank(candidates.Where(r => times.ContainsKey(r.Uri)).Select(r => (r, times[r.Uri])), strategy);
    }

    internal static (CoopRelay Relay, int Ms)[] Rank(IEnumerable<(CoopRelay Relay, int Ms)> measured, string strategy)
    {
        return measured.Where(p => strategy != "customOnly" || p.Relay.Source == "custom")
            .OrderByDescending(p => strategy == "preferCustom" && p.Relay.Source == "custom")
            .ThenBy(p => p.Ms).ToArray();
    }

    internal static string[] SelectPeers(string[] invited, IEnumerable<string> local) =>
        invited.Concat(local).Distinct().Take(invited.Length == 0 ? 2 : 3).ToArray();
}
