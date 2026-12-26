import '../bridge/native_bridge.dart';

class ScreenKeyApi {
  const ScreenKeyApi();

  Future<Map<String, dynamic>?> getState() async {
    final raw = await NativeBridge.instance.call('getScreenKeyState');
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<Map<String, dynamic>?> saveConfig(Map<String, dynamic> config) async {
    final raw = await NativeBridge.instance.call('saveScreenKeyConfig', {'config': config});
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<Map<String, dynamic>?> savePreset(Map<String, dynamic> preset) async {
    final raw = await NativeBridge.instance.call('saveScreenKeyPreset', {'preset': preset});
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<Map<String, dynamic>?> createPreset(String name, {String? copyFromPresetId}) async {
    final raw = await NativeBridge.instance.call('createScreenKeyPreset', {
      'name': name,
      'copyFromPresetId': ?copyFromPresetId,
    });
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<Map<String, dynamic>?> importShareCode(String code) async {
    final raw = await NativeBridge.instance.call('importScreenKeyShareCode', {'code': code});
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<void> deletePreset(String id) async {
    await NativeBridge.instance.call('deleteScreenKeyPreset', {'id': id});
  }

  Future<String> encodeShareCode(Map<String, dynamic> preset) async {
    final res = await NativeBridge.instance.call('encodeScreenKeyShareCode', {'preset': preset});
    return res is Map ? (res['code'] ?? '').toString() : '';
  }

  Future<({bool synced, String reason, String updatedValue})> syncModConfigHotkey({
    required String modId,
    required String bindingKey,
    required List<String> keys,
  }) async {
    final res = await NativeBridge.instance.call('syncModConfigHotkey', {
      'modId': modId,
      'bindingKey': bindingKey,
      'keys': keys,
    });
    if (res is Map) {
      return (
        synced: res['synced'] == true,
        reason: (res['reason'] ?? '').toString(),
        updatedValue: (res['updatedValue'] ?? '').toString(),
      );
    }
    return (synced: false, reason: 'invalid_response', updatedValue: '');
  }
}
