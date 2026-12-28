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

  Future<Map<String, String>> translateModConfigKeys(List<String> keys) async {
    if (keys.isEmpty) return const {};
    final res = await NativeBridge.instance.call('translateModConfigKeys', {
      'keys': keys,
    });
    if (res is Map && res['translations'] is Map) {
      return (res['translations'] as Map).map(
        (k, v) => MapEntry(k.toString(), (v ?? '').toString()),
      );
    }
    return const {};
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

  Future<ModDownloadsState> getModDownloads() async {
    final res = await NativeBridge.instance.call('getModDownloads');
    if (res is Map) {
      return ModDownloadsState.fromJson(Map<String, dynamic>.from(res));
    }
    return const ModDownloadsState(
      directoryDisplay: 'Download/ReSDW Downloads',
      isCustomDirectory: false,
      activeCount: 0,
      tasks: [],
    );
  }

  Future<void> cancelModDownload(String id) async {
    await NativeBridge.instance.call('cancelModDownload', {'id': id});
  }

  Future<void> retryModDownload(String id) async {
    await NativeBridge.instance.call('retryModDownload', {'id': id});
  }

  Future<void> removeModDownload(String id, {bool deleteFile = false}) async {
    await NativeBridge.instance.call('removeModDownload', {'id': id, 'deleteFile': deleteFile});
  }

  Future<void> clearCompletedModDownloads({bool deleteFiles = false}) async {
    await NativeBridge.instance.call('clearCompletedModDownloads', {'deleteFiles': deleteFiles});
  }

  Future<void> pickModDownloadDirectory() async {
    await NativeBridge.instance.call('pickModDownloadDirectory');
  }

  Future<ModDownloadsState> resetModDownloadDirectory() async {
    final res = await NativeBridge.instance.call('resetModDownloadDirectory');
    if (res is Map) {
      return ModDownloadsState.fromJson(Map<String, dynamic>.from(res));
    }
    return getModDownloads();
  }

  Future<Map<String, dynamic>> installModDownload(String id, {String mode = 'auto'}) async {
    final res = await NativeBridge.instance.call('installModDownload', {'id': id, 'mode': mode});
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return const <String, dynamic>{};
  }
}

class ModDownloadTask {
  final String id;
  final String fileName;
  final String status; // queued | downloading | completed | failed | cancelled
  final int downloadedBytes;
  final int totalBytes;
  final int speedBytesPerSec;
  final int progressPercent;
  final String error;
  final String savedDisplayPath;
  final bool installed;
  final String installedKind;
  final String installedSummary;

  const ModDownloadTask({
    required this.id,
    required this.fileName,
    required this.status,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.speedBytesPerSec,
    required this.progressPercent,
    required this.error,
    required this.savedDisplayPath,
    required this.installed,
    required this.installedKind,
    required this.installedSummary,
  });

  factory ModDownloadTask.fromJson(Map<String, dynamic> j) => ModDownloadTask(
        id: (j['Id'] ?? j['id'] ?? '').toString(),
        fileName: (j['FileName'] ?? j['fileName'] ?? '').toString(),
        status: (j['Status'] ?? j['status'] ?? 'queued').toString(),
        downloadedBytes: (j['DownloadedBytes'] ?? j['downloadedBytes'] as num?)?.toInt() ?? 0,
        totalBytes: (j['TotalBytes'] ?? j['totalBytes'] as num?)?.toInt() ?? 0,
        speedBytesPerSec: (j['SpeedBytesPerSec'] ?? j['speedBytesPerSec'] as num?)?.toInt() ?? 0,
        progressPercent: (j['ProgressPercent'] ?? j['progressPercent'] as num?)?.toInt() ?? 0,
        error: (j['Error'] ?? j['error'] ?? '').toString(),
        savedDisplayPath: (j['SavedDisplayPath'] ?? j['savedDisplayPath'] ?? '').toString(),
        installed: (j['Installed'] ?? j['installed']) == true,
        installedKind: (j['InstalledKind'] ?? j['installedKind'] ?? '').toString(),
        installedSummary: (j['InstalledSummary'] ?? j['installedSummary'] ?? '').toString(),
      );
}

class ModDownloadsState {
  final String directoryDisplay;
  final bool isCustomDirectory;
  final int activeCount;
  final List<ModDownloadTask> tasks;

  const ModDownloadsState({
    required this.directoryDisplay,
    required this.isCustomDirectory,
    required this.activeCount,
    required this.tasks,
  });

  factory ModDownloadsState.fromJson(Map<String, dynamic> j) {
    final rawTasks = j['tasks'] as List? ?? const [];
    return ModDownloadsState(
      directoryDisplay: (j['directoryDisplay'] ?? 'Download/ReSDW Downloads').toString(),
      isCustomDirectory: j['isCustomDirectory'] == true,
      activeCount: (j['activeCount'] as num?)?.toInt() ?? 0,
      tasks: rawTasks.whereType<Map>().map((e) => ModDownloadTask.fromJson(Map<String, dynamic>.from(e))).toList(),
    );
  }
}
