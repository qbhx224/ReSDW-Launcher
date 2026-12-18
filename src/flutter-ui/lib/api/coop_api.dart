import '../bridge/native_bridge.dart';
import '../models/remote_coop.dart';

class CoopApi {
  static final instance = CoopApi();
  final _bridge = NativeBridge.instance;

  Future<CoopPreflight> preflight() async =>
      CoopPreflight.fromJson(await _bridge.call('coop.preflight'));

  Future<CoopDiagnosis> diagnose() async =>
      CoopDiagnosis.fromJson(await _bridge.call('coop.diagnose'));

  Future<CoopStrategy> getStrategy() async =>
      CoopStrategy.values.byName(await _bridge.call('coop.getStrategy'));

  Future<void> saveStrategy(CoopStrategy value) async {
    await _bridge.call('coop.saveStrategy', {'strategy': value.name});
  }

  Future<CoopStatus> getStatus() async =>
      CoopStatus.fromJson(await _bridge.call('coop.getStatus') ?? {});

  Future<List<CoopRelay>> getRelays() async =>
      (await _bridge.call('coop.getRelays') as List)
          .map((e) => CoopRelay.fromJson(e))
          .toList();

  Future<List<CoopProbe>> probeRelays() async =>
      (await _bridge.call('coop.probeRelays') as List)
          .map((e) => CoopProbe.fromJson(e))
          .toList();

  Future<void> saveCustomRelays(List<String> relays) async {
    await _bridge.call('coop.saveCustomRelays', {'relays': relays});
  }

  Future<CoopInvitePreview> parseInvite(String invite) async =>
      CoopInvitePreview.fromJson(
        await _bridge.call('coop.parseInvite', {'invite': invite}),
      );

  // The host receives the invite only once. Keep it in memory across page visits.
  String? _sessionId, _invite;
  String? inviteFor(CoopStatus status) =>
      status.role == CoopRole.host && _sessionId == status.sessionId
      ? _invite
      : null;

  Future<CoopStatus> createRoom(int hostPort) async {
    final result = await _bridge.call('coop.createRoom', {
      'hostPort': hostPort,
    });
    final status = CoopStatus.fromJson(result['status']);
    _sessionId = status.sessionId;
    _invite = result['invite'];
    return status;
  }

  Future<CoopStatus> joinRoom(String invite, {int localPort = 24642}) async {
    final result = await _bridge.call('coop.joinRoom', {
      'invite': invite,
      'localPort': localPort,
    });
    return CoopStatus.fromJson(result['status']);
  }

  Future<CoopStatus> disconnect() async {
    final result = await _bridge.call('coop.disconnect');
    _invite = _sessionId = null;
    return CoopStatus.fromJson(result);
  }
}
