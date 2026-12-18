import '../bridge/native_bridge.dart';
import '../models/models.dart';

class SavesApi {
  const SavesApi();

  Future<String> backupSave(String folderName) async {
    final res = await NativeBridge.instance.call('backupSave', {'folderName': folderName});
    return res is Map ? (res['backupPath'] ?? '').toString() : '';
  }

  Future<String> exportAndShareSave(String folderName) async {
    final res = await NativeBridge.instance.call('exportAndShareSave', {'folderName': folderName});
    return res is Map ? (res['fileName'] ?? '').toString() : '';
  }

  Future<void> deleteSave(String folderName) async {
    await NativeBridge.instance.call('deleteSave', {'folderName': folderName});
  }

  Future<void> deleteQuickSave(String folderName) async {
    await NativeBridge.instance.call('deleteQuickSave', {'folderName': folderName});
  }

  Future<void> restoreMorningBackup(String folderName) async {
    await NativeBridge.instance.call('restoreMorningBackup', {'folderName': folderName});
  }

  Future<void> pickAndImportSave() async {
    await NativeBridge.instance.call('pickAndImportSave');
  }

  Future<List<BackupListItem>> listBackups() async {
    final raw = await NativeBridge.instance.call('listBackups');
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => BackupListItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Future<int> restoreBackup(String fileName, String type) async {
    final res = await NativeBridge.instance.call('restoreBackup', {
      'fileName': fileName,
      'type': type,
    });
    return requireRpcCount(res, 'restoredCount', (l10n) => l10n.restoreBackup);
  }

  Future<String> shareBackup(String fileName) async {
    final res = await NativeBridge.instance.call('shareBackup', {'fileName': fileName});
    return res is Map ? (res['fileName'] ?? '').toString() : '';
  }

  Future<void> deleteBackup(String fileName) async {
    await NativeBridge.instance.call('deleteBackup', {'fileName': fileName});
  }
}
