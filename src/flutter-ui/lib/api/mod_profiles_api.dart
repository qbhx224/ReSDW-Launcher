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

  Future<ProfileBundleInfo> getShareInfo(String profileId) async {
    final info = await NativeBridge.instance.call('getModProfileShareInfo', {'profileId': profileId});
    return ProfileBundleInfo(info as Map);
  }

  Future<String> exportAndShare(String profileId, {required bool includeMods, Map<String, dynamic>? options}) async {
    final res = await NativeBridge.instance.call('exportAndShareModProfile', {
      'profileId': profileId,
      'includeMods': includeMods,
      'options': ?options,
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

class ProfileBundleInfo {
  ProfileBundleInfo(Map info)
      : modCount = info['modCount'] ?? 0,
        totalBytes = info['totalBytes'] ?? 0,
        presetBytes = info['presetBytes'] ?? 0,
        pluginBytes = info['pluginBytes'] ?? 0,
        pluginCount = info['pluginCount'] ?? 0,
        saves = {for (final item in info['saves'] ?? []) item['folderName'] as String: item['bytes'] as int};

  final int modCount, totalBytes, presetBytes, pluginBytes, pluginCount;
  final Map<String, int> saves;
}
