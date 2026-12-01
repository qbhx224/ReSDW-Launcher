import '../bridge/native_bridge.dart';
import '../models/models.dart';

class ModProfilesApi {
  const ModProfilesApi();

  Future<ModProfilesState?> getModProfiles() async {
    final raw = await NativeBridge.instance.call('getModProfiles');
    if (raw is Map) {
      return ModProfilesState.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<({String name, int enabledCount, int disabledCount})> applyProfile(String profileId) async {
    final res = await NativeBridge.instance.call('applyModProfile', {'profileId': profileId});
    if (res is Map) {
      return (
        name: (res['name'] ?? '').toString(),
        enabledCount: (res['enabledCount'] as num?)?.toInt() ?? 0,
        disabledCount: (res['disabledCount'] as num?)?.toInt() ?? 0,
      );
    }
    return (name: '', enabledCount: 0, disabledCount: 0);
  }

  Future<void> createProfile(String name) async {
    await NativeBridge.instance.call('createModProfile', {'name': name});
  }

  Future<void> snapshotProfile(String profileId) async {
    await NativeBridge.instance.call('snapshotModProfile', {'profileId': profileId});
  }

  Future<void> updateProfile({
    required String profileId,
    required String name,
    required List<String> enabledModIds,
    bool applyNow = false,
  }) async {
    await NativeBridge.instance.call('updateModProfile', {
      'profileId': profileId,
      'name': name,
      'enabledModIds': enabledModIds,
      'applyNow': applyNow,
    });
  }

  Future<({int modCount, int totalBytes})> getShareInfo(String profileId) async {
    final info = await NativeBridge.instance.call('getModProfileShareInfo', {'profileId': profileId});
    if (info is Map) {
      return (
        modCount: (info['modCount'] as num?)?.toInt() ?? 0,
        totalBytes: (info['totalBytes'] as num?)?.toInt() ?? 0,
      );
    }
    return (modCount: 0, totalBytes: 0);
  }

  Future<String> exportAndShare(String profileId, {required bool includeMods}) async {
    final res = await NativeBridge.instance.call('exportAndShareModProfile', {
      'profileId': profileId,
      'includeMods': includeMods,
    });
    return res is Map ? (res['fileName'] ?? '').toString() : '';
  }

  Future<void> pickAndImport() async {
    await NativeBridge.instance.call('pickAndImportModProfile');
  }

  Future<void> deleteProfile(String profileId) async {
    await NativeBridge.instance.call('deleteModProfile', {'profileId': profileId});
  }

  Future<void> bindSaveProfile(String folderName, String? profileId) async {
    await NativeBridge.instance.call('bindSaveProfile', {
      'folderName': folderName,
      'profileId': profileId,
    });
  }
}
