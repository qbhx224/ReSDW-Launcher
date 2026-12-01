import '../bridge/native_bridge.dart';

class ModsApi {
  const ModsApi();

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

  Future<String> readModConfig(String folderPath) async {
    final res = await NativeBridge.instance.call('readModConfig', {'folderPath': folderPath});
    return res is Map ? (res['content'] ?? '{}').toString() : '{}';
  }

  Future<Map<String, dynamic>?> readModConfigStructured(String folderPath) async {
    final res = await NativeBridge.instance.call('readModConfigStructured', {'folderPath': folderPath});
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<void> writeModConfig(String folderPath, String content) async {
    await NativeBridge.instance.call('writeModConfig', {
      'folderPath': folderPath,
      'content': content,
    });
  }
}
