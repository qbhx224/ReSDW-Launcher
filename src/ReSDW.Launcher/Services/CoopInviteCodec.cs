using System.Buffers.Text;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace ReSDW.Launcher.Services;

internal sealed class CoopInvite
{
    internal required string NetworkName { get; init; }
    internal required string Secret { get; init; }
    internal required string RoomDisplayCode { get; init; }
    internal required int HostPort { get; init; }
    internal required string[] Relays { get; init; }
}

internal static class CoopInviteCodec
{
    private const string Prefix = "RESDW1-";
    internal const int DefaultPort = 24642;

    internal static CoopInvite Create(string[] relays, int port = DefaultPort) => new()
    {
        NetworkName = Convert.ToHexString(RandomNumberGenerator.GetBytes(12)),
        Secret = Convert.ToHexString(RandomNumberGenerator.GetBytes(24)),
        RoomDisplayCode = RandomNumberGenerator.GetInt32(1_000_000).ToString("D6", CultureInfo.InvariantCulture),
        HostPort = CheckPort(port),
        Relays = Validate(relays)
    };

    internal static int CheckPort(int port) => port is >= 1024 and <= 65535 ? port : throw new FormatException();

    private static string[] Validate(string[] relays) =>
        relays.Length is 1 or 2 && relays.All(CoopRelaySelector.Valid)
            ? relays : throw new FormatException();

    // Fixed-width random fields, little-endian port, then newline-separated ASCII URIs.
    // The checksum detects transcription errors. Anyone with the invitation can join.
    internal static string Encode(CoopInvite room)
    {
        using var stream = new MemoryStream();
        using var writer = new BinaryWriter(stream);
        writer.Write(Convert.FromHexString(room.NetworkName));
        writer.Write(Convert.FromHexString(room.Secret));
        writer.Write(Encoding.ASCII.GetBytes(room.RoomDisplayCode));
        writer.Write((ushort)room.HostPort);
        writer.Write(Encoding.ASCII.GetBytes(string.Join('\n', room.Relays)));
        writer.Write(SHA256.HashData(stream.ToArray()).AsSpan(0, 6));
        return Prefix + Base64Url.EncodeToString(stream.ToArray());
    }

    internal static CoopInvite Decode(string text)
    {
        text = text.Trim();
        if (text.Length > 1024 || !text.StartsWith(Prefix, StringComparison.Ordinal))
            throw new FormatException();
        var bytes = Base64Url.DecodeFromChars(text.AsSpan(Prefix.Length));
        if (bytes.Length <= 50 || Prefix + Base64Url.EncodeToString(bytes) != text ||
            !SHA256.HashData(bytes.AsSpan(..^6)).AsSpan(0, 6).SequenceEqual(bytes.AsSpan(^6..)))
            throw new FormatException();

        string code = Encoding.ASCII.GetString(bytes, 36, 6);
        if (!code.All(char.IsAsciiDigit)) throw new FormatException();
        return new CoopInvite
        {
            NetworkName = Convert.ToHexString(bytes, 0, 12),
            Secret = Convert.ToHexString(bytes, 12, 24),
            RoomDisplayCode = code,
            HostPort = CheckPort(bytes[42] | bytes[43] << 8),
            Relays = Validate(Encoding.ASCII.GetString(bytes, 44, bytes.Length - 50).Split('\n'))
        };
    }
}

internal static class CoopConfigBuilder
{
    internal const string VirtualHost = "10.126.126.1";

    internal static string Build(CoopInvite room, bool host, int localPort, IEnumerable<string> peers)
    {
        var config = new StringBuilder();
        config.AppendLine("instance_name = \"resdw\"");
        config.AppendLine(host ? $"ipv4 = \"{VirtualHost}/24\"" : "dhcp = true");
        config.AppendLine("listeners = [\"udp://0.0.0.0:0\"]");
        config.AppendLine("[network_identity]");
        config.AppendLine($"network_name = \"resdw-{room.NetworkName}\"");
        config.AppendLine($"network_secret = \"{room.Secret}\"");
        foreach (var uri in peers.Distinct())
        {
            if (!CoopRelaySelector.Valid(uri)) throw new FormatException();
            config.AppendLine("[[peer]]");
            config.AppendLine($"uri = \"{uri}\"");
        }
        if (!host)
        {
            config.AppendLine("[[port_forward]]");
            config.AppendLine("proto = \"udp\"");
            config.AppendLine($"bind_addr = \"127.0.0.1:{CoopInviteCodec.CheckPort(localPort)}\"");
            config.AppendLine($"dst_addr = \"{VirtualHost}:{room.HostPort}\"");
        }
        config.AppendLine("""
            [flags]
            no_tun = true
            latency_first = true
            disable_kcp_input = true
            disable_quic_input = true

            [[acl.acl_v1.chains]]
            name = "game"
            chain_type = 1
            enabled = true
            default_action = 2
            """);
        // v2.6.4 acl.proto: Inbound=1, Drop=2, UDP=2, Allow=1.
        // Guest replies are admitted by EasyTier's outbound flow tracking.
        if (host)
            config.AppendLine($"""
                [[acl.acl_v1.chains.rules]]
                name = "game_udp"
                enabled = true
                priority = 1000
                protocol = 2
                action = 1
                ports = ["{room.HostPort}"]
                """);
        return config.ToString();
    }
}
