using System.Net;
using System.Net.Sockets;
using ReSDW.Launcher.Native;

namespace ReSDW.Launcher.Services;

internal static class RemoteCoopService
{
    private static readonly object Gate = new();
    private static CancellationTokenSource? _lifetime;
    private static CoopSession? _session;
    private static CoopState _state;
    private static bool _started;
    private static int _peerCount;

    private static CoopNetworkInfo? _network;

    internal static async Task<object> DiagnoseAsync()
    {
        var preflight = CoopPreflight.Read();
        CoopSession? session;
        CoopNetworkInfo? network;
        CoopState state;
        bool running;
        CancellationToken token;
        lock (Gate)
        {
            session = _session;
            network = _network;
            running = _started && session != null;
            state = _state;
            token = _lifetime?.Token ?? default;
        }

        bool? farm = null;
        if (session is { Role: "guest" } && network is { Assigned: true, Transport: not null })
            farm = await CoopDiagnostics.DiscoverAsync(session.Endpoint.Port, token);

        return new
        {
            preflight, running, state = state.ToString(), role = session?.Role,
            virtualIp = network?.VirtualIp, assigned = network?.Assigned == true,
            hasLink = network?.HasLink == true, peerCount = network?.PeerCount ?? 0,
            transport = network?.Transport, rttMs = network?.RttMs, farm,
            suggestions = CoopDiagnostics.Suggestions(preflight, state, session?.Role, farm),
            report = CoopDiagnostics.Report(preflight, running, state, session?.Role, network, farm)
        };
    }

    internal static object Status()
    {
        lock (Gate)
            return new
            {
                state = _state.ToString(),
                peerCount = _peerCount,
                sessionId = _session?.SessionId,
                role = _session?.Role,
                roomDisplayCode = _session?.RoomDisplayCode,
                mode = _session?.Mode,
                endpoint = _session == null ? null : new { host = _session.Endpoint.Host, port = _session.Endpoint.Port },
                virtualHost = _session?.VirtualHost,
                transport = _session?.Transport,
                rttMs = _session?.RttMs,
                expiresAtUtc = _session?.ExpiresAtUtc
            };
    }

    private static int AvailablePort(int preferred)
    {
        using var udp = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        try { udp.Bind(new IPEndPoint(IPAddress.Loopback, CoopInviteCodec.CheckPort(preferred))); }
        catch (SocketException e) when (e.SocketErrorCode == SocketError.AddressAlreadyInUse)
        {
            udp.Bind(new IPEndPoint(IPAddress.Loopback, 0));
        }
        return ((IPEndPoint)udp.LocalEndPoint!).Port;
    }

    internal static async Task<object> StartAsync(CoopInvite? invitation, int port)
    {
        bool host = invitation == null;
        CancellationToken token;
        lock (Gate)
        {
            if (_lifetime != null || _started) throw new InvalidOperationException();
            _lifetime = new CancellationTokenSource();
            token = _lifetime.Token;
            _state = CoopState.SelectingNodes;
            CoopSessionStore.Clear();
        }

        try
        {
            if (host) CoopDiagnostics.CheckHostPort(port);
            string strategy = host ? CoopRelaySelector.Strategy : "smart";
            var measured = await CoopRelaySelector.ProbeAsync(token, strategy);
            if (host && strategy == "customOnly" && measured.Length == 0) throw new NoCustomRelayException();
            var peers = CoopRelaySelector.SelectPeers(invitation?.Relays ?? [],
                measured.Select(p => p.Relay.Uri));
            if (peers.Length == 0) throw new IOException();
            var room = invitation ?? CoopInviteCodec.Create(peers, port);
            int local = host ? room.HostPort : AvailablePort(port);
            string config = CoopConfigBuilder.Build(room, host, local, peers);
            lock (Gate)
            {
                token.ThrowIfCancellationRequested();
                EasyTierNative.Start(config);
                _started = true;
                _session = new(Guid.NewGuid(), host ? "host" : "guest", room.RoomDisplayCode,
                    new("127.0.0.1", local), null, null, "", default);
                Publish(CoopState.Connecting, null);
                _ = Task.Run(() => PollAsync(host, token));
                return new { status = Status(), invite = host ? CoopInviteCodec.Encode(room) : null };
            }
        }
        catch
        {
            lock (Gate)
                if (!token.IsCancellationRequested) Stop(CoopState.Failed);
            throw;
        }
    }

    private static void Publish(CoopState state, CoopNetworkInfo? info)
    {
        _state = state;
        _network = info;
        _peerCount = info?.PeerCount ?? 0;
        var next = _session! with
        {
            State = state.ToString(),
            Transport = info?.Transport,
            RttMs = info?.RttMs,
            ExpiresAtUtc = DateTime.UtcNow.AddSeconds(30)
        };
        CoopSessionStore.Write(next);
        _session = next;
        CoopKeepAliveService.Update(next);
    }

    private static async Task PollAsync(bool host, CancellationToken token)
    {
        bool connected = false;
        int missing = 0;
        try
        {
            using var timer = new PeriodicTimer(TimeSpan.FromSeconds(2));
            while (await timer.WaitForNextTickAsync(token))
            {
                lock (Gate)
                {
                    if (token.IsCancellationRequested) return;
                    string? json = EasyTierNative.Collect();
                    if (json == null)
                    {
                        if (++missing >= 5) throw new InvalidOperationException();
                        Publish(CoopState.Reconnecting, null);
                        continue;
                    }
                    missing = 0;
                    var info = CoopNetworkInfo.Parse(json, host);
                    // EasyTier retries lost links internally. Keep the same room during recovery.
                    Publish(info.NextState(host, connected, _state), info);
                    connected |= info.Transport != null;
                }
            }
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { }
        catch
        {
            lock (Gate)
                if (!token.IsCancellationRequested) Stop(CoopState.Failed);
        }
    }

    internal static void Disconnect(Guid? expected = null)
    {
        lock (Gate)
        {
            if (expected.HasValue && expected != _session?.SessionId) return;
            Stop(CoopState.Idle);
        }
    }

    private static void Stop(CoopState final)
    {
        _state = CoopState.Disconnecting;
        _lifetime?.Cancel();
        _lifetime?.Dispose();
        _lifetime = null;
        try
        {
            if (_started) EasyTierNative.Stop();
            _started = false;
        }
        finally
        {
            _state = _started ? CoopState.Failed : final;
            _network = null;
            _peerCount = 0;
            _session = null;
            CoopSessionStore.Clear();
            CoopKeepAliveService.End();
        }
    }
}
