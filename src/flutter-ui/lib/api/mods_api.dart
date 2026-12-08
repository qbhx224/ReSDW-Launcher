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

  Future<ModUpdateCheckResult> _requestModUpdates(
    String method, [
    Map<String, dynamic>? payload,
  ]) async {
    final res = await NativeBridge.instance.call(method, payload);
    if (res is! Map<String, dynamic> || res['ok'] != true || res['updates'] is! Map) {
      throw const FormatException('模组更新检查回包无效');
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
      throw const FormatException('启动兼容性检查回包无效');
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
      throw const FormatException('兼容性补丁操作未确认成功');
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
    return requireRpcCount(res, 'count', '批量开关模组');
  }

  Future<bool> enableModById(String uniqueId) async {
    final res = await NativeBridge.instance.call('enableModById', {'uniqueId': uniqueId});
    return res is Map && res['ok'] == true;
  }

  Future<int> deleteMods(List<String> folderPaths) async {
    final res = await NativeBridge.instance.call('deleteMods', {'folderPaths': folderPaths});
    return requireRpcCount(res, 'deleted', '批量删除模组');
  }

  Future<Map<String, dynamic>> applyPendingTranslation(String pendingId, String targetUniqueId) async {
    final res = await NativeBridge.instance.call('applyPendingTranslation', {
      'pendingId': pendingId,
      'targetUniqueId': targetUniqueId,
    });
    if (res is Map && res['ok'] == true) {
      return Map<String, dynamic>.from(res);
    }
    throw const FormatException('应用汉化失败：服务未确认操作成功');
  }

  Future<void> cancelPendingTranslation(String pendingId) async {
    try {
      await NativeBridge.instance.call('cancelPendingTranslation', {'pendingId': pendingId});
    } catch (_) {}
  }

  Future<String> backupMod(String folderPath) async {
    final res = await NativeBridge.instance.call('backupMod', {'folderPath': folderPath});
    return res is Map ? (res['backupPath'] ?? '').toString() : '';
  }

  Future<({String backupPath, int count})> backupMods(List<String> folderPaths) async {
    final res = await NativeBridge.instance.call('backupMods', {'folderPaths': folderPaths});
    final count = requireRpcCount(res, 'count', '批量备份模组');
    final backupPath = res['backupPath'];
    if (backupPath is! String || backupPath.trim().isEmpty) {
      throw const FormatException('批量备份模组回包缺少有效的 backupPath');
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
    throw const FormatException('模组目录检查回包无效');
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
      throw const FormatException('配置解析回包无效');
    }
    final fields = res['fields'];
    final normalized = res['normalized'];
    if (normalized is! String ||
        fields is! List ||
        fields.any((field) => field is! Map)) {
      throw const FormatException('配置解析回包缺少字段或规范化文本');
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
      throw const FormatException('保存模组别名失败');
    }
    return (res['alias'] ?? '').toString();
  }
}
