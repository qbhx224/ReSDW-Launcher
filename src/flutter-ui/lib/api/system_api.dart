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
            ? const <LogLine>[]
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

  Future<({int copiedLength, bool openedApp, String openedUrl})> openAiDiagnosis(String provider) async {
    final res = await NativeBridge.instance.call('openAiDiagnosis', {'provider': provider});
    if (res is Map) {
      return (
        copiedLength: (res['copiedLength'] as num?)?.toInt() ?? 0,
        openedApp: res['openedApp'] == true,
        openedUrl: (res['openedUrl'] ?? '').toString(),
      );
    }
    return (copiedLength: 0, openedApp: false, openedUrl: '');
  }

  Future<AiDiagnosisConfig> getAiConfig() async {
    final res = await NativeBridge.instance.call('getAiConfig');
    if (res is Map) {
      return AiDiagnosisConfig.fromJson(Map<String, dynamic>.from(res));
    }
    return const AiDiagnosisConfig();
  }

  Future<AiDiagnosisState> getAiDiagnosisState() async {
    final res = await NativeBridge.instance.call('getAiDiagnosisState');
    if (res is Map) {
      return AiDiagnosisState.fromJson(Map<String, dynamic>.from(res));
    }
    return const AiDiagnosisState();
  }

  Future<AiDiagnosisConfig> saveAiConfig({
    required String preset,
    required String baseUrl,
    required String model,
    String? apiKey,
    bool clearApiKey = false,
  }) async {
    final payload = <String, dynamic>{
      'preset': preset,
      'baseUrl': baseUrl,
      'model': model,
      'clearApiKey': clearApiKey,
    };
    if (apiKey != null && apiKey.isNotEmpty) {
      payload['apiKey'] = apiKey;
    }
    final res = await NativeBridge.instance.call('saveAiConfig', payload);
    if (res is Map) {
      return AiDiagnosisConfig.fromJson(Map<String, dynamic>.from(res));
    }
    return const AiDiagnosisConfig();
  }

  Future<AiDiagnosisResult> runAiDiagnosis() async {
    final res = await NativeBridge.instance.call('runAiDiagnosis');
    if (res is Map) {
      return AiDiagnosisResult.fromJson(Map<String, dynamic>.from(res));
    }
    throw RpcResponseError((l10n) => l10n.invalidAiDiagnosis);
  }

  Future<List<String>> fetchAiModels({required String baseUrl, String? apiKey}) async {
    final payload = <String, dynamic>{'baseUrl': baseUrl};
    if (apiKey != null && apiKey.isNotEmpty) {
      payload['apiKey'] = apiKey;
    }
    final res = await NativeBridge.instance.call('fetchAiModels', payload);
    if (res is Map && res['models'] is List) {
      return (res['models'] as List).map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }

  Future<void> copyText(String text) async {
    await NativeBridge.instance.call('copyText', {'text': text});
  }

  Future<void> openUrl(String url) async {
    await NativeBridge.instance.call('openUrl', {'url': url});
  }

  Future<void> openModBrowser(String url, {String? title, Map<String, dynamic>? theme}) async {
    await NativeBridge.instance.call('openModBrowser', {
      'url': url,
      'title': ?title,
      'theme': ?theme,
    });
  }

  Future<void> openModDownloads() async {
    await NativeBridge.instance.call('openModDownloads');
  }

  Future<bool> openAlipayDonate(String qrUrl) async {
    final res = await NativeBridge.instance.call('openAlipayDonate', {'qrUrl': qrUrl});
    return res is Map && res['openedApp'] == true;
  }

  Future<({bool saved, bool openedApp})> saveDonateImage({
    required String base64Data,
    required String fileName,
    bool openWeChatScan = false,
  }) async {
    final res = await NativeBridge.instance.call('saveDonateImage', {
      'base64': base64Data,
      'fileName': fileName,
      'openWeChatScan': openWeChatScan,
    });
    if (res is Map) {
      return (saved: res['saved'] == true, openedApp: res['openedApp'] == true);
    }
    return (saved: false, openedApp: false);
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
    throw RpcResponseError((l10n) => l10n.invalidUpdateResponse);
  }

  Future<({bool needsPermission, String apkPath})> installDownloadedLauncherApk(String apkPath) async {
    final res = await NativeBridge.instance.call('installDownloadedLauncherApk', {'apkPath': apkPath});
    if (res is Map) {
      return (
        needsPermission: res['needsPermission'] == true,
        apkPath: (res['apkPath'] ?? apkPath).toString(),
      );
    }
    throw RpcResponseError((l10n) => l10n.invalidInstallerResponse);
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

class AiDiagnosisConfig {
  final String preset;
  final String baseUrl;
  final String model;
  final bool hasApiKey;
  final String maskedApiKey;

  const AiDiagnosisConfig({
    this.preset = 'deepseek',
    this.baseUrl = 'https://api.deepseek.com/v1',
    this.model = 'deepseek-chat',
    this.hasApiKey = false,
    this.maskedApiKey = '',
  });

  factory AiDiagnosisConfig.fromJson(Map<String, dynamic> j) => AiDiagnosisConfig(
        preset: (j['preset'] ?? 'deepseek').toString(),
        baseUrl: (j['baseUrl'] ?? '').toString(),
        model: (j['model'] ?? '').toString(),
        hasApiKey: j['hasApiKey'] == true,
        maskedApiKey: (j['maskedApiKey'] ?? '').toString(),
      );
}

class AiDiagnosisSuspect {
  final String modName;
  final String reason;
  final String action;
  final String folderPath;
  final String matchedModName;
  final bool enabled;

  const AiDiagnosisSuspect({
    required this.modName,
    required this.reason,
    required this.action,
    this.folderPath = '',
    this.matchedModName = '',
    this.enabled = false,
  });

  factory AiDiagnosisSuspect.fromJson(Map<String, dynamic> j) => AiDiagnosisSuspect(
        modName: (j['modName'] ?? '').toString(),
        reason: (j['reason'] ?? '').toString(),
        action: (j['action'] ?? '').toString(),
        folderPath: (j['folderPath'] ?? '').toString(),
        matchedModName: (j['matchedModName'] ?? '').toString(),
        enabled: j['enabled'] == true,
      );

  AiDiagnosisSuspect copyWith({bool? enabled}) => AiDiagnosisSuspect(
        modName: modName,
        reason: reason,
        action: action,
        folderPath: folderPath,
        matchedModName: matchedModName,
        enabled: enabled ?? this.enabled,
      );
}

class AiDiagnosisResult {
  final bool fromCache;
  final String logFingerprint;
  final String diagnosedAt;
  final String model;
  final int elapsedMs;
  final String summary;
  final List<AiDiagnosisSuspect> suspects;
  final List<String> steps;
  final String rawText;

  const AiDiagnosisResult({
    this.fromCache = false,
    this.logFingerprint = '',
    this.diagnosedAt = '',
    this.model = '',
    this.elapsedMs = 0,
    this.summary = '',
    this.suspects = const [],
    this.steps = const [],
    this.rawText = '',
  });

  factory AiDiagnosisResult.fromJson(Map<String, dynamic> j) {
    final rawSuspects = j['suspects'] is List ? j['suspects'] as List : const [];
    final rawSteps = j['steps'] is List ? j['steps'] as List : const [];
    return AiDiagnosisResult(
      fromCache: j['fromCache'] == true,
      logFingerprint: (j['logFingerprint'] ?? '').toString(),
      diagnosedAt: (j['diagnosedAt'] ?? '').toString(),
      model: (j['model'] ?? '').toString(),
      elapsedMs: (j['elapsedMs'] as num?)?.toInt() ?? 0,
      summary: (j['summary'] ?? '').toString(),
      suspects: rawSuspects
          .whereType<Map>()
          .map((e) => AiDiagnosisSuspect.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      steps: rawSteps.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList(),
      rawText: (j['rawText'] ?? '').toString(),
    );
  }

  AiDiagnosisResult copyWithDisabled(String folderPath) => AiDiagnosisResult(
        fromCache: fromCache,
        logFingerprint: logFingerprint,
        diagnosedAt: diagnosedAt,
        model: model,
        elapsedMs: elapsedMs,
        summary: summary,
        suspects: suspects
            .map((s) => s.folderPath == folderPath ? s.copyWith(enabled: false) : s)
            .toList(),
        steps: steps,
        rawText: rawText,
      );
}

class AiDiagnosisState {
  final AiDiagnosisConfig config;
  final bool hasLog;
  final String logFingerprint;
  final bool canDiagnose;
  final AiDiagnosisResult? cachedResult;

  const AiDiagnosisState({
    this.config = const AiDiagnosisConfig(),
    this.hasLog = false,
    this.logFingerprint = '',
    this.canDiagnose = false,
    this.cachedResult,
  });

  factory AiDiagnosisState.fromJson(Map<String, dynamic> j) => AiDiagnosisState(
        config: j['config'] is Map
            ? AiDiagnosisConfig.fromJson(Map<String, dynamic>.from(j['config'] as Map))
            : const AiDiagnosisConfig(),
        hasLog: j['hasLog'] == true,
        logFingerprint: (j['logFingerprint'] ?? '').toString(),
        canDiagnose: j['canDiagnose'] == true,
        cachedResult: j['cachedResult'] is Map
            ? AiDiagnosisResult.fromJson(Map<String, dynamic>.from(j['cachedResult'] as Map))
            : null,
      );
}
