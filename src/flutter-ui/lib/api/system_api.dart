import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../theme/palettes.dart';

class BootstrapState {
  final LauncherSettings? settings;
  final SystemThemeData? systemTheme;
  final LauncherSnapshot? snapshot;
  final bool isLive;

  const BootstrapState({
    this.settings,
    this.systemTheme,
    this.snapshot,
    this.isLive = false,
  });

  factory BootstrapState.fromJson(Map<String, dynamic> j) => BootstrapState(
        settings: j['settings'] is Map
            ? LauncherSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map))
            : null,
        systemTheme: j['systemTheme'] is Map
            ? SystemThemeData.fromJson(Map<String, dynamic>.from(j['systemTheme'] as Map))
            : null,
        snapshot: j['snapshot'] is Map
            ? LauncherSnapshot.fromJson(Map<String, dynamic>.from(j['snapshot'] as Map))
            : null,
        isLive: j['isLive'] == true,
      );
}

class LauncherSnapshot {
  final GameStatus? status;
  final ModScanResult modScan;
  List<ModItem> get mods => modScan.mods;
  final List<ModFixPlugin> modFixes;
  final List<SaveItem> saves;
  final List<BackupListItem>? backups;
  final StorageInfo? storage;
  final DiagnosticsSnapshot? diagnostics;
  final ModProfilesState? profiles;

  const LauncherSnapshot({
    this.status,
    this.modScan = const ModScanResult(),
    this.modFixes = const [],
    this.saves = const [],
    this.backups,
    this.storage,
    this.diagnostics,
    this.profiles,
  });

  factory LauncherSnapshot.fromJson(Map<String, dynamic> j) => LauncherSnapshot(
        status: j['status'] is Map
            ? GameStatus.fromJson(Map<String, dynamic>.from(j['status'] as Map))
            : null,
        modScan: ModScanResult.fromJson(j),
        modFixes: (j['modFixes'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        saves: (j['saves'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => SaveItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        backups: j['backups'] is List
            ? (j['backups'] as List)
                .whereType<Map>()
                .map((e) => BackupListItem.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : null,
        storage: j['storage'] is Map
            ? StorageInfo.fromJson(Map<String, dynamic>.from(j['storage'] as Map))
            : null,
        diagnostics: j['diagnostics'] is Map
            ? DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(j['diagnostics'] as Map))
            : null,
        profiles: j['profiles'] is Map
            ? ModProfilesState.fromJson(Map<String, dynamic>.from(j['profiles'] as Map))
            : null,
      );
}

class LogAnalysisResult {
  final List<LogLine> lines;
  final String filteredText;
  final List<TranslatedIssue> issues;
  final int errorCount;
  final int warnCount;
  final int matchedLines;
  final int totalLines;

  const LogAnalysisResult({
    this.lines = const [],
    this.filteredText = '',
    this.issues = const [],
    this.errorCount = 0,
    this.warnCount = 0,
    this.matchedLines = 0,
    this.totalLines = 0,
  });

  factory LogAnalysisResult.fromJson(Map<String, dynamic> j) {
    final parsedLines = (j['lines'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => LogLine.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final filteredText = (j['filteredText'] ?? '').toString();
    final effectiveLines = parsedLines.isNotEmpty
        ? parsedLines
        : (filteredText.isEmpty
            ? const <LogLine>[LogLine(text: '(暂无匹配的日志记录)', level: 'info')]
            : filteredText.split('\n').map((t) => LogLine(text: t, level: 'info')).toList());
    return LogAnalysisResult(
      lines: effectiveLines,
      filteredText: filteredText,
      issues: (j['issues'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => TranslatedIssue.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      errorCount: (j['errorCount'] as num?)?.toInt() ?? 0,
      warnCount: (j['warnCount'] as num?)?.toInt() ?? 0,
      matchedLines: (j['matchedLines'] as num?)?.toInt() ?? effectiveLines.length,
      totalLines: (j['totalLines'] as num?)?.toInt() ?? effectiveLines.length,
    );
  }
}

class SystemApi {
  const SystemApi();

  Future<BootstrapState?> getBootstrapState() async {
    final raw = await NativeBridge.instance.call('getBootstrapState');
    if (raw is Map) {
      return BootstrapState.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<Map<String, dynamic>?> getSystemTheme() async {
    final raw = await NativeBridge.instance.call('getSystemTheme');
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Future<LauncherSettings?> getSettings() async {
    final raw = await NativeBridge.instance.call('getSettings');
    if (raw is Map) {
      return LauncherSettings.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<void> saveSettings(LauncherSettings settings) async {
    await NativeBridge.instance.call('saveSettings', settings.toJson());
  }

  Future<LauncherSnapshot?> getLauncherSnapshot() async {
    final raw = await NativeBridge.instance.call('getLauncherSnapshot');
    if (raw is Map) {
      return LauncherSnapshot.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<StorageInfo?> getStorageInfo() async {
    final raw = await NativeBridge.instance.call('getStorageInfo');
    if (raw is Map) {
      return StorageInfo.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<void> clearCache() async {
    await NativeBridge.instance.call('clearCache');
  }

  Future<void> resetCloneState() async {
    await NativeBridge.instance.call('resetCloneState');
  }

  Future<DiagnosticsSnapshot?> getDiagnostics() async {
    final raw = await NativeBridge.instance.call('getDiagnostics');
    if (raw is Map) {
      return DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<LogAnalysisResult> analyzeLog({String keyword = '', String levelFilter = 'all'}) async {
    final raw = await NativeBridge.instance.call('analyzeLog', {
      'keyword': keyword,
      'levelFilter': levelFilter,
    });
    if (raw is Map) {
      return LogAnalysisResult.fromJson(Map<String, dynamic>.from(raw));
    }
    return const LogAnalysisResult();
  }

  Future<({int copiedLength, String openedUrl})> openAiDiagnosis(String provider) async {
    final res = await NativeBridge.instance.call('openAiDiagnosis', {'provider': provider});
    if (res is Map) {
      return (
        copiedLength: (res['copiedLength'] as num?)?.toInt() ?? 0,
        openedUrl: (res['openedUrl'] ?? '').toString(),
      );
    }
    return (copiedLength: 0, openedUrl: '');
  }

  Future<void> copyText(String text) async {
    await NativeBridge.instance.call('copyText', {'text': text});
  }

  Future<void> openUrl(String url) async {
    await NativeBridge.instance.call('openUrl', {'url': url});
  }

  Future<String> exportDiagnosticBundle() async {
    final res = await NativeBridge.instance.call('exportDiagnosticBundle');
    return res is Map ? (res['fileName'] ?? '').toString() : '';
  }

  Future<void> openInstallPermissionSettings() async {
    await NativeBridge.instance.call('openInstallPermissionSettings');
  }

  Future<({bool needsPermission, String apkPath, String version, int versionCode, String fallbackUrl})>
      downloadAndInstallLauncherUpdate() async {
    final res = await NativeBridge.instance.call('downloadAndInstallLauncherUpdate');
    if (res is Map) {
      return (
        needsPermission: res['needsPermission'] == true,
        apkPath: (res['apkPath'] ?? '').toString(),
        version: (res['version'] ?? '').toString(),
        versionCode: (res['versionCode'] as num?)?.toInt() ?? 0,
        fallbackUrl: (res['fallbackUrl'] ?? '').toString(),
      );
    }
    throw StateError('启动器更新响应格式异常');
  }

  Future<({bool needsPermission, String apkPath})> installDownloadedLauncherApk(String apkPath) async {
    final res = await NativeBridge.instance.call('installDownloadedLauncherApk', {'apkPath': apkPath});
    if (res is Map) {
      return (
        needsPermission: res['needsPermission'] == true,
        apkPath: (res['apkPath'] ?? apkPath).toString(),
      );
    }
    throw StateError('安装包调起响应格式异常');
  }

  Future<void> syncSystemBars({required bool isDark, required String background}) async {
    await NativeBridge.instance.call('syncSystemBars', {
      'isDark': isDark,
      'background': background,
    });
  }

  Future<void> launchGame({
    String? profileId,
    String? saveFolderName,
    bool disableCriticalMods = false,
  }) async {
    final args = <String, dynamic>{};
    if (profileId != null && profileId.isNotEmpty) args['profileId'] = profileId;
    if (saveFolderName != null && saveFolderName.isNotEmpty) args['saveFolderName'] = saveFolderName;
    if (disableCriticalMods) args['disableCriticalMods'] = true;
    await NativeBridge.instance.call('launchGame', args.isEmpty ? null : args);
  }
}
