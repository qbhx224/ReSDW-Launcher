enum CoopState {
  idle,
  selectingNodes,
  connecting,
  waitingForHost,
  peerConnected,
  gameReady,
  reconnecting,
  failed,
  disconnecting,
}

enum CoopRole { host, guest }

enum CoopTransport { p2p, relay }

class CoopStatus {
  final CoopState state;
  final String? sessionId, roomDisplayCode, mode, virtualHost, endpointHost;
  final int? endpointPort, rttMs;
  final int peerCount;
  final CoopRole? role;
  final CoopTransport? transport;
  final DateTime? expiresAtUtc;

  CoopStatus.fromJson(Map json)
    : state = CoopState.values.firstWhere(
        (s) => s.name.toLowerCase() == json['state']?.toString().toLowerCase(),
        orElse: () => CoopState.idle,
      ),
      sessionId = json['sessionId'],
      roomDisplayCode = json['roomDisplayCode'],
      mode = json['mode'],
      virtualHost = json['virtualHost'],
      endpointHost = json['endpoint']?['host'],
      endpointPort = json['endpoint']?['port'],
      role = CoopRole.values.asNameMap()[json['role']],
      transport = CoopTransport.values.asNameMap()[json['transport']],
      rttMs = json['rttMs'],
      peerCount = json['peerCount'] ?? 0,
      expiresAtUtc = DateTime.tryParse(json['expiresAtUtc'] ?? '');

  bool get active => state != CoopState.idle && state != CoopState.failed;
}

class CoopInvitePreview {
  final String roomDisplayCode;
  final int hostPort;
  final List<String> relays;
  CoopInvitePreview.fromJson(Map json)
    : roomDisplayCode = json['roomDisplayCode'],
      hostPort = json['hostPort'],
      relays = List<String>.from(json['relays']);
}

class CoopRelay {
  final String id, name, uri, region, source;
  final int priority;
  CoopRelay.fromJson(Map json)
    : source = json['source'] ?? '',
      id = json['id'],
      name = json['name'],
      uri = json['uri'],
      region = json['region'] ?? '',
      priority = json['priority'] ?? 0;
  bool get custom =>
      source == 'custom' || (source.isEmpty && id == uri && name == uri);
}

class CoopProbe {
  final CoopRelay relay;
  final int handshakeMs;
  CoopProbe.fromJson(Map json)
    : relay = CoopRelay.fromJson(json['relay']),
      handshakeMs = json['handshakeMs'];
}

enum CoopStrategy { smart, preferCustom, customOnly }

class CoopPreflight {
  final bool ready, smapi, installed, enabled, versionOk, remote;
  final String? version;
  final String minimum;

  CoopPreflight.fromJson(Map json)
    : ready = json['ready'] == true,
      smapi = json['smapiInstalled'] == true,
      installed = json['pluginInstalled'] == true,
      enabled = json['pluginEnabled'] == true,
      versionOk = json['pluginVersionOk'] == true,
      version = json['pluginVersion'],
      minimum = json['pluginMinVersion'] ?? '2.1.0',
      remote = json['pluginRemoteCoopEnabled'] == true;
}

class CoopDiagnosis {
  final CoopPreflight preflight;
  final CoopStatus status;
  final bool running, assigned, hasLink;
  final bool? farm;
  final String? virtualIp;
  final String report;
  final List<String> suggestions;

  CoopDiagnosis.fromJson(Map json)
    : preflight = CoopPreflight.fromJson(json['preflight']),
      status = CoopStatus.fromJson(json),
      running = json['running'] == true,
      assigned = json['assigned'] == true,
      hasLink = json['hasLink'] == true,
      farm = json['farm'],
      virtualIp = json['virtualIp'],
      suggestions = List<String>.from(json['suggestions'] ?? const []),
      report = json['report'];
}
