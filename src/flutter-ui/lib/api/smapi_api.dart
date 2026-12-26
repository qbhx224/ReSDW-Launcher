import '../bridge/native_bridge.dart';
import '../models/models.dart';

class SmapiApi {
  const SmapiApi();

  Future<List<ModFixPlugin>> getModFixes() async {
    final raw = await NativeBridge.instance.call('getModFixes');
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Future<OnlineRegistryData?> fetchOnlineRegistry({bool forceRefresh = false}) async {
    final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': forceRefresh});
    if (raw is Map) {
      return OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<String> installOnlineSmapi() async {
    final res = await NativeBridge.instance.call('installOnlineSmapi');
    return res is Map ? (res['version'] ?? '').toString() : '';
  }

  Future<String> installOnlineModFix(String pluginId) async {
    final res = await NativeBridge.instance.call('installOnlineModFix', {'pluginId': pluginId});
    return res is Map ? (res['name'] ?? pluginId).toString() : pluginId;
  }

  Future<void> toggleModFix(String id, bool enable) async {
    await NativeBridge.instance.call('toggleModFix', {'id': id, 'enable': enable});
  }

  Future<void> deleteModFix(String id) async {
    await NativeBridge.instance.call('deleteModFix', {'id': id});
  }

  Future<void> pickAndImportSmapi() async {
    await NativeBridge.instance.call('pickAndImportSmapi');
  }

  Future<void> pickAndImportModFix() async {
    await NativeBridge.instance.call('pickAndImportModFix');
  }

  Future<List<Map<String, dynamic>>> testDownloadMirrors() async {
    final raw = await NativeBridge.instance.call('testDownloadMirrors');
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>?> getPluginConfig(String pluginId) async {
    final raw = await NativeBridge.instance.call('getPluginConfig', {'pluginId': pluginId});
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<Map<String, dynamic>?> savePluginConfig(String pluginId, Map<String, dynamic> config) async {
    final raw = await NativeBridge.instance.call('savePluginConfig', {
      'pluginId': pluginId,
      'config': config,
    });
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<bool> getIsBetaChannel() async {
    try {
      final raw = await NativeBridge.instance.call('getUpdateChannelStatus');
      if (raw is Map) {
        return raw['isBeta'] == true ||
            (raw['channel']?.toString().toLowerCase() == 'beta');
      }
    } catch (_) {}
    return false;
  }

  Future<String> unlockBetaChannel(String passcode) async {
    final raw = await NativeBridge.instance.call('unlockBetaChannel', {
      'passcode': passcode,
    });
    return raw is Map ? (raw['label'] ?? 'Beta').toString() : 'Beta';
  }

  Future<void> exitBetaChannel() async {
    await NativeBridge.instance.call('exitBetaChannel');
  }
}
