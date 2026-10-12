class GameStatus {
  final bool gameInstalled;
  final String gamePackage;
  final String gameVersion;
  final bool gameSupported;
  final String gameStore;
  final bool smapiInstalled;
  final String smapiVersion;
  final bool cloneReady;
  final String rustCoreVersion;
  final int androidApi;
  final int enabledModCount;
  final int disabledModCount;
  final int brokenModCount;
  final int modFixEnabledCount;
  final int modFixTotalCount;
  final int saveCount;
  final String storageMode;
  final bool hasAllFilesAccess;
  final String activeDataRoot;
  final String launcherVersion;

  const GameStatus({
    required this.gameInstalled,
    required this.gamePackage,
    required this.gameVersion,
    required this.gameSupported,
    required this.gameStore,
    required this.smapiInstalled,
    required this.smapiVersion,
    required this.cloneReady,
    required this.rustCoreVersion,
    required this.androidApi,
    required this.enabledModCount,
    required this.disabledModCount,
    required this.brokenModCount,
    required this.modFixEnabledCount,
    required this.modFixTotalCount,
    required this.saveCount,
    required this.storageMode,
    required this.hasAllFilesAccess,
    required this.activeDataRoot,
    required this.launcherVersion,
  });

  factory GameStatus.fromJson(Map<String, dynamic> j) => GameStatus(
        gameInstalled: j['gameInstalled'] == true,
        gamePackage: (j['gamePackage'] ?? '').toString(),
        gameVersion: (j['gameVersion'] ?? '').toString(),
        gameSupported: j['gameSupported'] == true,
        gameStore: (j['gameStore'] ?? 'play').toString(),
        smapiInstalled: j['smapiInstalled'] == true,
        smapiVersion: (j['smapiVersion'] ?? '4.5.2.0').toString(),
        cloneReady: j['cloneReady'] == true,
        rustCoreVersion: (j['rustCoreVersion'] ?? 'Managed C# Fallback').toString(),
        androidApi: (j['androidApi'] as num?)?.toInt() ?? 0,
        enabledModCount: (j['enabledModCount'] as num?)?.toInt() ?? 0,
        disabledModCount: (j['disabledModCount'] as num?)?.toInt() ?? 0,
        brokenModCount: (j['brokenModCount'] as num?)?.toInt() ?? 0,
        modFixEnabledCount: (j['modFixEnabledCount'] as num?)?.toInt() ?? 0,
        modFixTotalCount: (j['modFixTotalCount'] as num?)?.toInt() ?? 0,
        saveCount: (j['saveCount'] as num?)?.toInt() ?? 0,
        storageMode: (j['storageMode'] ?? 'private').toString(),
        hasAllFilesAccess: j['hasAllFilesAccess'] == true,
        activeDataRoot: (j['activeDataRoot'] ?? '').toString(),
        launcherVersion: (j['launcherVersion'] ?? '0.2.0').toString(),
      );
}

class ModItem {
  final String uniqueId;
  final String name;
  final String author;
  final String version;
  final String description;
  final String folderPath;
  final bool enabled;
  final bool hasConfig;
  final bool isContentPack;
  final List<String> missingDependencies;
  final List<String> disabledDependencies;
  final bool isDuplicate;
  final bool broken;
  final String? brokenReason;

  const ModItem({
    required this.uniqueId,
    required this.name,
    required this.author,
    required this.version,
    required this.description,
    required this.folderPath,
    required this.enabled,
    required this.hasConfig,
    required this.isContentPack,
    required this.missingDependencies,
    required this.disabledDependencies,
    required this.isDuplicate,
    required this.broken,
    this.brokenReason,
  });

  bool get hasIssue => broken || isDuplicate || missingDependencies.isNotEmpty;

  factory ModItem.fromJson(Map<String, dynamic> j) => ModItem(
        uniqueId: (j['uniqueId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        author: (j['author'] ?? 'Unknown').toString(),
        version: (j['version'] ?? '0.0.0').toString(),
        description: (j['description'] ?? '').toString(),
        folderPath: (j['folderPath'] ?? '').toString(),
        enabled: j['enabled'] == true,
        hasConfig: j['hasConfig'] == true,
        isContentPack: j['isContentPack'] == true,
        missingDependencies:
            (j['missingDependencies'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        disabledDependencies:
            (j['disabledDependencies'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        isDuplicate: j['isDuplicate'] == true,
        broken: j['broken'] == true,
        brokenReason: j['brokenReason']?.toString(),
      );
}

class ModFixPlugin {
  final String id;
  final String name;
  final String description;
  final String targetModId;
  final String version;
  final bool enabled;

  const ModFixPlugin({
    required this.id,
    required this.name,
    required this.description,
    required this.targetModId,
    required this.version,
    required this.enabled,
  });

  factory ModFixPlugin.fromJson(Map<String, dynamic> j) => ModFixPlugin(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        targetModId: (j['targetModId'] ?? '').toString(),
        version: (j['version'] ?? '1.0.0').toString(),
        enabled: j['enabled'] == true,
      );
}

class SaveItem {
  final String folderName;
  final String farmName;
  final String playerName;
  final int money;
  final String season;
  final int day;
  final int year;
  final String lastModified;
  final int sizeBytes;

  const SaveItem({
    required this.folderName,
    required this.farmName,
    required this.playerName,
    required this.money,
    required this.season,
    required this.day,
    required this.year,
    required this.lastModified,
    required this.sizeBytes,
  });

  factory SaveItem.fromJson(Map<String, dynamic> j) => SaveItem(
        folderName: (j['folderName'] ?? '').toString(),
        farmName: (j['farmName'] ?? '').toString(),
        playerName: (j['playerName'] ?? '').toString(),
        money: (j['money'] as num?)?.toInt() ?? 0,
        season: (j['season'] ?? 'spring').toString(),
        day: (j['day'] as num?)?.toInt() ?? 1,
        year: (j['year'] as num?)?.toInt() ?? 1,
        lastModified: (j['lastModified'] ?? '').toString(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
      );
}

class BackupListItem {
  final String fileName;
  final String type;
  final String name;
  final String gameVersion;
  final int sizeBytes;
  final bool verified;

  const BackupListItem({
    required this.fileName,
    required this.type,
    required this.name,
    required this.gameVersion,
    required this.sizeBytes,
    required this.verified,
  });

  factory BackupListItem.fromJson(Map<String, dynamic> j) => BackupListItem(
        fileName: (j['fileName'] ?? '').toString(),
        type: (j['type'] ?? 'save').toString(),
        name: (j['name'] ?? '').toString(),
        gameVersion: (j['gameVersion'] ?? '').toString(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
        verified: j['verified'] == true,
      );
}

class LauncherSettings {
  final String theme; // md3 | bay | lava
  final String darkMode; // system | light | dark
  final String navStyle; // liquid | classic
  final bool enable8msBudgetPatch;
  final bool enableAdbLogThrottle;
  final bool enableMemoryOverlay;
  final bool enableDroitongFix;
  final bool enableGameThreadOrientation;
  final bool enableLaunchPreflight;
  final String activeProfile;
  final bool useSharedStorage;

  const LauncherSettings({
    this.theme = 'md3',
    this.darkMode = 'system',
    this.navStyle = 'liquid',
    this.enable8msBudgetPatch = true,
    this.enableAdbLogThrottle = true,
    this.enableMemoryOverlay = false,
    this.enableDroitongFix = true,
    this.enableGameThreadOrientation = true,
    this.enableLaunchPreflight = true,
    this.activeProfile = '默认配置',
    this.useSharedStorage = false,
  });

  factory LauncherSettings.fromJson(Map<String, dynamic> j) {
    final rawTheme = (j['theme'] ?? 'md3').toString();
    final normTheme = (rawTheme == 'bay' || rawTheme == 'lava') ? rawTheme : 'md3';
    return LauncherSettings(
      theme: normTheme,
      darkMode: (j['darkMode'] ?? 'system').toString(),
      navStyle: (j['navStyle'] ?? 'liquid').toString(),
      enable8msBudgetPatch: j['enable8msBudgetPatch'] != false,
      enableAdbLogThrottle: j['enableAdbLogThrottle'] != false,
      enableMemoryOverlay: j['enableMemoryOverlay'] == true,
      enableDroitongFix: j['enableDroitongFix'] != false,
      enableGameThreadOrientation: j['enableGameThreadOrientation'] != false,
      enableLaunchPreflight: j['enableLaunchPreflight'] != false,
      activeProfile: (j['activeProfile'] ?? '默认配置').toString(),
      useSharedStorage: j['useSharedStorage'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': theme,
        'darkMode': darkMode,
        'navStyle': navStyle,
        'enable8msBudgetPatch': enable8msBudgetPatch,
        'enableAdbLogThrottle': enableAdbLogThrottle,
        'enableMemoryOverlay': enableMemoryOverlay,
        'enableDroitongFix': enableDroitongFix,
        'enableGameThreadOrientation': enableGameThreadOrientation,
        'enableLaunchPreflight': enableLaunchPreflight,
        'activeProfile': activeProfile,
        'useSharedStorage': useSharedStorage,
      };

  LauncherSettings copyWith({
    String? theme,
    String? darkMode,
    String? navStyle,
    bool? enable8msBudgetPatch,
    bool? enableAdbLogThrottle,
    bool? enableMemoryOverlay,
    bool? enableDroitongFix,
    bool? enableGameThreadOrientation,
    bool? enableLaunchPreflight,
    bool? useSharedStorage,
  }) =>
      LauncherSettings(
        theme: theme ?? this.theme,
        darkMode: darkMode ?? this.darkMode,
        navStyle: navStyle ?? this.navStyle,
        enable8msBudgetPatch: enable8msBudgetPatch ?? this.enable8msBudgetPatch,
        enableAdbLogThrottle: enableAdbLogThrottle ?? this.enableAdbLogThrottle,
        enableMemoryOverlay: enableMemoryOverlay ?? this.enableMemoryOverlay,
        enableDroitongFix: enableDroitongFix ?? this.enableDroitongFix,
        enableGameThreadOrientation: enableGameThreadOrientation ?? this.enableGameThreadOrientation,
        enableLaunchPreflight: enableLaunchPreflight ?? this.enableLaunchPreflight,
        activeProfile: activeProfile,
        useSharedStorage: useSharedStorage ?? this.useSharedStorage,
      );
}

class StorageInfo {
  final int assembliesBytes;
  final int assetsBytes;
  final int modsBytes;
  final int modFixesBytes;
  final int savesBytes;
  final int backupsBytes;
  final int cacheBytes;
  final String externalDir;
  final String activeDataRoot;
  final String storageMode;
  final bool hasAllFilesAccess;

  const StorageInfo({
    required this.assembliesBytes,
    required this.assetsBytes,
    required this.modsBytes,
    required this.modFixesBytes,
    required this.savesBytes,
    required this.backupsBytes,
    required this.cacheBytes,
    required this.externalDir,
    required this.activeDataRoot,
    required this.storageMode,
    required this.hasAllFilesAccess,
  });

  factory StorageInfo.fromJson(Map<String, dynamic> j) => StorageInfo(
        assembliesBytes: (j['assembliesBytes'] as num?)?.toInt() ?? 0,
        assetsBytes: (j['assetsBytes'] as num?)?.toInt() ?? 0,
        modsBytes: (j['modsBytes'] as num?)?.toInt() ?? 0,
        modFixesBytes: (j['modFixesBytes'] as num?)?.toInt() ?? 0,
        savesBytes: (j['savesBytes'] as num?)?.toInt() ?? 0,
        backupsBytes: (j['backupsBytes'] as num?)?.toInt() ?? 0,
        cacheBytes: (j['cacheBytes'] as num?)?.toInt() ?? 0,
        externalDir: (j['externalDir'] ?? '').toString(),
        activeDataRoot: (j['activeDataRoot'] ?? '').toString(),
        storageMode: (j['storageMode'] ?? 'private').toString(),
        hasAllFilesAccess: j['hasAllFilesAccess'] == true,
      );
}

class DiagnosticsSnapshot {
  final String latestLog;
  final String crashSummary;
  final String exitReasons;
  final String redactedReport;
  final int errorCount;
  final int warnCount;

  const DiagnosticsSnapshot({
    required this.latestLog,
    required this.crashSummary,
    required this.exitReasons,
    required this.redactedReport,
    required this.errorCount,
    required this.warnCount,
  });

  factory DiagnosticsSnapshot.fromJson(Map<String, dynamic> j) => DiagnosticsSnapshot(
        latestLog: (j['latestLog'] ?? '').toString(),
        crashSummary: (j['crashSummary'] ?? '').toString(),
        exitReasons: (j['exitReasons'] ?? '').toString(),
        redactedReport: (j['redactedReport'] ?? '').toString(),
        errorCount: (j['errorCount'] as num?)?.toInt() ?? 0,
        warnCount: (j['warnCount'] as num?)?.toInt() ?? 0,
      );
}

class LaunchProgress {
  final String message;
  final int percent;
  final bool done;
  final String? error;

  const LaunchProgress({
    required this.message,
    required this.percent,
    this.done = false,
    this.error,
  });

  factory LaunchProgress.fromJson(Map<String, dynamic> j) => LaunchProgress(
        message: (j['message'] ?? '').toString(),
        percent: (j['percent'] as num?)?.toInt() ?? 0,
        done: j['done'] == true,
        error: j['error']?.toString(),
      );
}
