import '../bridge/native_bridge.dart';
import '../models/models.dart';

class ModsApi {
  const ModsApi();

  Future<ModUpdateCheckResult?> getCachedModUpdates() async {
    final res = await NativeBridge.instance.call('getCachedModUpdates');
    return res is Map<String, dynamic> && res['ok'] == true
        ? ModUpdateCheckResult.fromJson(res)
        : null;
  }

  Future<ModUpdateCheckResult> checkModUpdates() => _requestModUpdates('checkModUpdates');

  Future<ModUpdateCheckResult> ignoreModUpdate(
    String uniqueId, {
    required String mode,
    String? version,
  }) => _requestModUpdates('ignoreModUpdate', {
    'uniqueId': uniqueId,
    'mode': mode,
    'version': ?version,
  });

  Future<ModUpdateCheckResult> ignoreModUpdatesBatch(
    List<({String uniqueId, String? version})> items, {
    required String mode,
  }) => _requestModUpdates('ignoreModUpdatesBatch', {
    'mode': mode,
    'items': [
      for (final item in items)
        {
          'uniqueId': item.uniqueId,
          'version': ?item.version,
        },
    ],
  });

  Future<ModUpdateCheckResult> unignoreModUpdate(String uniqueId) =>
      _requestModUpdates('unignoreModUpdate', {'uniqueId': uniqueId});

  Future<({bool installed, bool fallbackToBrowser, String url, String message})> installGitHubModUpdate(
    String uniqueId,
    String url,
  ) async {
    final res = await NativeBridge.instance.call('installGitHubModUpdate', {
      'uniqueId': uniqueId,
      'url': url,
    });
    if (res is Map) {
      return (
        installed: res['installed'] == true,
        fallbackToBrowser: res['fallbackToBrowser'] == true,
        url: (res['url'] ?? url).toString(),
        message: (res['message'] ?? '').toString(),
      );
    }
    return (installed: false, fallbackToBrowser: true, url: url, message: '');
  }

  Future<ModUpdateCheckResult> _requestModUpdates(
    String method, [
    Map<String, dynamic>? payload,
  ]) async {
    final res = await NativeBridge.instance.call(method, payload);
    if (res is! Map<String, dynamic> || res['ok'] != true || res['updates'] is! Map) {
      throw RpcResponseError((l10n) => l10n.invalidModUpdates);
    }
    return ModUpdateCheckResult.fromJson(res);
  }

  Future<LaunchCompatCheckResult> checkLaunchCompat({
    String? profileId,
    String? saveFolderName,
  }) async {
    final res = await NativeBridge.instance.call('checkLaunchCompat', {
      'profileId': ?profileId,
      'saveFolderName': ?saveFolderName,
    });
    if (res is! Map<String, dynamic> || res['hasCritical'] is! bool || res['mods'] is! List) {
      throw RpcResponseError((l10n) => l10n.invalidLaunchCheck);
    }
    return LaunchCompatCheckResult.fromJson(res);
  }

  Future<void> enableCompatPlugin(String pluginId) =>
      _applyCompatPlugin('enableCompatPlugin', pluginId);

  Future<void> installCompatPlugin(String pluginId) =>
      _applyCompatPlugin('installCompatPlugin', pluginId);

  Future<void> _applyCompatPlugin(String method, String pluginId) async {
    final res = await NativeBridge.instance.call(method, {'pluginId': pluginId});
    if (res is! Map || res['ok'] != true) {
      throw RpcResponseError((l10n) => l10n.patchNotConfirmed);
    }
  }

  Future<void> toggleMod(String folderPath, bool enable) async {
    await NativeBridge.instance.call('toggleMod', {
      'folderPath': folderPath,
      'enable': enable,
    });
  }

  Future<int> toggleMods(List<String> folderPaths, bool enable) async {
    final res = await NativeBridge.instance.call('toggleMods', {
      'folderPaths': folderPaths,
      'enable': enable,
    });
    return requireRpcCount(res, 'count', (l10n) => l10n.toggleMods);
  }

  Future<bool> enableModById(String uniqueId) async {
    final res = await NativeBridge.instance.call('enableModById', {'uniqueId': uniqueId});
    return res is Map && res['ok'] == true;
  }

  Future<int> deleteMods(List<String> folderPaths) async {
    final res = await NativeBridge.instance.call('deleteMods', {'folderPaths': folderPaths});
    return requireRpcCount(res, 'deleted', (l10n) => l10n.deleteMods);
  }

  Future<Map<String, dynamic>> applyPendingTranslation(String pendingId, String targetUniqueId) async {
    final res = await NativeBridge.instance.call('applyPendingTranslation', {
      'pendingId': pendingId,
      'targetUniqueId': targetUniqueId,
    });
    if (res is Map && res['ok'] == true) {
      return Map<String, dynamic>.from(res);
    }
    throw RpcResponseError((l10n) => l10n.translationNotConfirmed);
  }

  Future<void> cancelPendingTranslation(String pendingId) async {
    try {
      await NativeBridge.instance.call('cancelPendingTranslation', {'pendingId': pendingId});
    } catch (_) {}
  }

  Future<List<String>> listModSubdirs(String folderPath) async {
    final res = await NativeBridge.instance.call('listModSubdirs', {'folderPath': folderPath});
    if (res is Map && res['subdirs'] is List) {
      return (res['subdirs'] as List).map((e) => e?.toString() ?? '').toList();
    }
    return [''];
  }

  Future<void> pickAndImportModOverlay(String targetUniqueId, {String? targetSubdir}) async {
    await NativeBridge.instance.call('pickAndImportModOverlay', {
      'targetUniqueId': targetUniqueId,
      if (targetSubdir != null && targetSubdir.isNotEmpty) 'targetSubdir': targetSubdir,
    });
  }

  Future<void> pickAndImportModTranslation() async {
    await NativeBridge.instance.call('pickAndImportModTranslation');
  }

  Future<({bool installed, bool enabled, List<({String name, int imageCount})> packs})> getPortraitureStatus() async {
    final res = await NativeBridge.instance.call('getPortraitureStatus');
    if (res is Map) {
      final rawPacks = res['packs'] as List? ?? const [];
      final packs = rawPacks.whereType<Map>().map((p) => (
        name: (p['name'] ?? '').toString(),
        imageCount: (p['imageCount'] as num?)?.toInt() ?? 0,
      )).toList();
      return (installed: res['installed'] == true, enabled: res['enabled'] == true, packs: packs);
    }
    return (installed: false, enabled: false, packs: const <({String name, int imageCount})>[]);
  }

  Future<void> pickAndImportPortraitPack({String? packName}) async {
    await NativeBridge.instance.call('pickAndImportPortraitPack', {
      if (packName != null && packName.trim().isNotEmpty) 'packName': packName.trim(),
    });
  }

  Future<void> deletePortraitPack(String packName) async {
    await NativeBridge.instance.call('deletePortraitPack', {'packName': packName});
  }

  Future<String> backupMod(String folderPath) async {
    final res = await NativeBridge.instance.call('backupMod', {'folderPath': folderPath});
    return res is Map ? (res['backupPath'] ?? '').toString() : '';
  }

  Future<({String backupPath, int count})> backupMods(List<String> folderPaths) async {
    final res = await NativeBridge.instance.call('backupMods', {'folderPaths': folderPaths});
    final count = requireRpcCount(res, 'count', (l10n) => l10n.backupMods);
    final backupPath = res['backupPath'];
    if (backupPath is! String || backupPath.trim().isEmpty) {
      throw RpcResponseError((l10n) => l10n.missingBackupPath);
    }
    return (backupPath: backupPath, count: count);
  }

  Future<void> pickAndImportMod() async {
    await NativeBridge.instance.call('pickAndImportMod');
  }

  Future<bool> modDirectoryExists(String folderPath) async {
    final res = await NativeBridge.instance.call('modDirectoryExists', {'folderPath': folderPath});
    if (res is Map && res['ok'] == true && res['exists'] is bool) {
      return res['exists'] as bool;
    }
    throw RpcResponseError((l10n) => l10n.invalidModFolder);
  }

  Future<String> readModConfig(String folderPath) async {
    final res = await NativeBridge.instance.call('readModConfig', {'folderPath': folderPath});
    return res is Map ? (res['content'] ?? '{}').toString() : '{}';
  }

  Future<Map<String, dynamic>?> readModConfigStructured(String folderPath) async {
    final res = await NativeBridge.instance.call('readModConfigStructured', {'folderPath': folderPath});
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<({List<Map<String, dynamic>> fields, String normalized})>
      parseModConfigText(String content) async {
    final res = await NativeBridge.instance.call('parseModConfigText', {'content': content});
    if (res is! Map || res['ok'] != true) {
      throw RpcResponseError((l10n) => l10n.invalidConfig);
    }
    final fields = res['fields'];
    final normalized = res['normalized'];
    if (normalized is! String ||
        fields is! List ||
        fields.any((field) => field is! Map)) {
      throw RpcResponseError((l10n) => l10n.missingConfigFields);
    }
    return (
      fields: fields.map((field) => Map<String, dynamic>.from(field as Map)).toList(),
      normalized: normalized,
    );
  }

  Future<void> writeModConfig(String folderPath, String content) async {
    await NativeBridge.instance.call('writeModConfig', {
      'folderPath': folderPath,
      'content': content,
    });
  }

  Future<String> setModAlias(String uniqueId, String alias) async {
    final res = await NativeBridge.instance.call('setModAlias', {
      'uniqueId': uniqueId,
      'alias': alias,
    });
    if (res is! Map || res['ok'] != true) {
      throw RpcResponseError((l10n) => l10n.aliasNotSaved);
    }
    return (res['alias'] ?? '').toString();
  }
}
