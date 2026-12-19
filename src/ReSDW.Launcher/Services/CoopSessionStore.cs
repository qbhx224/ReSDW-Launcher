using Newtonsoft.Json;
using Newtonsoft.Json.Serialization;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

internal enum CoopState
{
    Idle, SelectingNodes, Connecting, WaitingForHost, PeerConnected,
    GameReady, Reconnecting, Failed, Disconnecting
}

internal sealed record CoopEndpoint(string Host, int Port);

// Keep the cross-process schema separate from invite, native status and RPC objects.
internal sealed record CoopSession(Guid SessionId, string Role, string RoomDisplayCode,
    CoopEndpoint Endpoint, string? Transport, int? RttMs, string State, DateTime ExpiresAtUtc)
{
    public int SchemaVersion => 1;
    public string Mode => "noTun";
    public string VirtualHost => CoopConfigBuilder.VirtualHost;
}

internal static class CoopSessionStore
{
    internal static string SessionFilePath => Path.Combine(PathsConfig.InternalConfigDir, "remote-coop-session.json");
    private static readonly JsonSerializerSettings Settings = new()
    {
        ContractResolver = new CamelCasePropertyNamesContractResolver()
    };

    internal static void Write(CoopSession session)
    {
        if (session.RoomDisplayCode is not { Length: 6 } || !session.RoomDisplayCode.All(char.IsAsciiDigit)
            || session.Role is not ("host" or "guest") || session.Endpoint.Host != "127.0.0.1"
            || session.Transport is not (null or "p2p" or "relay")
            || !Enum.GetNames<CoopState>().Contains(session.State))
            throw new FormatException();
        AtomicFile.WriteAllText(SessionFilePath, JsonConvert.SerializeObject(session, Settings));
    }

    internal static CoopSession? Read()
    {
        try
        {
            var json = Newtonsoft.Json.Linq.JObject.Parse(File.ReadAllText(SessionFilePath));
            if (json["schemaVersion"]?.Type != Newtonsoft.Json.Linq.JTokenType.Integer ||
                json["schemaVersion"]?.ToString() != "1") return null;
            var session = json.ToObject<CoopSession>();
            return session?.ExpiresAtUtc > DateTime.UtcNow ? session : null;
        }
        catch (Exception e) when (e is IOException or JsonException or FormatException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    internal static void Clear() => AtomicFile.TryDeleteFile(SessionFilePath);
}
