class GameStatus {
  final bool gameInstalled;
  final String gamePackage;
  final String gameVersion;
  final bool gameSupported;
  final String minSupportedGameVersion;
  final String gameStore;
  final bool smapiInstalled;
  final String smapiVersion;
  final bool cloneReady;
  final String rustCoreVersion;
  final int androidApi;
  final int totalModCount;
  final int enabledModCount;
  final int disabledModCount;
  final int brokenModCount;
  final int issueModCount;
  final int modFixEnabledCount;
  final int modFixTotalCount;
  final int saveCount;
  final String activeDataRoot;
  final String launcherVersion;
  final int launcherVersionCode;

  const GameStatus({
    required this.gameInstalled,
    required this.gamePackage,
    required this.gameVersion,
    required this.gameSupported,
    required this.minSupportedGameVersion,
    required this.gameStore,
    required this.smapiInstalled,
    required this.smapiVersion,
    required this.cloneReady,
    required this.rustCoreVersion,
    required this.androidApi,
    required this.totalModCount,
    required this.enabledModCount,
    required this.disabledModCount,
    required this.brokenModCount,
    required this.issueModCount,
    required this.modFixEnabledCount,
    required this.modFixTotalCount,
    required this.saveCount,
    required this.activeDataRoot,
    required this.launcherVersion,
    this.launcherVersionCode = 0,
  });

  factory GameStatus.fromJson(Map<String, dynamic> j) => GameStatus(
        gameInstalled: j['gameInstalled'] == true,
        gamePackage: (j['gamePackage'] ?? '').toString(),
        gameVersion: (j['gameVersion'] ?? '').toString(),
        gameSupported: j['gameSupported'] == true,
        minSupportedGameVersion: (j['minSupportedGameVersion'] ?? '').toString(),
        gameStore: (j['gameStore'] ?? 'play').toString(),
        smapiInstalled: j['smapiInstalled'] == true,
        smapiVersion: (j['smapiVersion'] ?? '').toString(),
        cloneReady: j['cloneReady'] == true,
        rustCoreVersion: (j['rustCoreVersion'] ?? '').toString(),
        androidApi: (j['androidApi'] as num?)?.toInt() ?? 0,
        totalModCount: (j['totalModCount'] as num?)?.toInt() ?? 0,
        enabledModCount: (j['enabledModCount'] as num?)?.toInt() ?? 0,
        disabledModCount: (j['disabledModCount'] as num?)?.toInt() ?? 0,
        brokenModCount: (j['brokenModCount'] as num?)?.toInt() ?? 0,
        issueModCount: (j['issueModCount'] as num?)?.toInt() ?? 0,
        modFixEnabledCount: (j['modFixEnabledCount'] as num?)?.toInt() ?? 0,
        modFixTotalCount: (j['modFixTotalCount'] as num?)?.toInt() ?? 0,
        saveCount: (j['saveCount'] as num?)?.toInt() ?? 0,
        activeDataRoot: (j['activeDataRoot'] ?? '').toString(),
        launcherVersion: (j['launcherVersion'] ?? '').toString(),
        launcherVersionCode: (j['launcherVersionCode'] as num?)?.toInt() ?? 0,
      );
}

class ModCompatPluginAction {
  final String pluginId;
  final String pluginName;
  final bool installed;
  final bool enabled;

  const ModCompatPluginAction({
    required this.pluginId,
    this.pluginName = '',
    this.installed = false,
    this.enabled = false,
  });

  String get displayName => pluginName.isNotEmpty ? pluginName : pluginId;

  factory ModCompatPluginAction.fromJson(Map<String, dynamic> json) =>
      ModCompatPluginAction(
        pluginId: (json['pluginId'] ?? '').toString(),
        pluginName: (json['pluginName'] ?? '').toString().trim(),
        installed: json['installed'] == true,
        enabled: json['enabled'] == true,
      );
}

class ModCompatInfo {
  final String status;
  final String severity;
  final bool hasIssue;
  final String title;
  final String reason;
  final String suggestion;
  final String? minSmapiVersion;
  final bool smapiTooOld;
  final List<ModCompatPluginAction> plugins;

  const ModCompatInfo({
    required this.status,
    this.severity = 'info',
    this.hasIssue = false,
    this.title = '',
    this.reason = '',
    this.suggestion = '',
    this.minSmapiVersion,
    this.smapiTooOld = false,
    this.plugins = const [],
  });

  factory ModCompatInfo.fromJson(Map<String, dynamic> json) => ModCompatInfo(
    status: (json['status'] ?? '').toString(),
    severity: (json['severity'] ?? 'info').toString(),
    hasIssue: json['hasIssue'] == true,
    title: (json['title'] ?? '').toString(),
    reason: (json['reason'] ?? '').toString(),
    suggestion: (json['suggestion'] ?? '').toString(),
    minSmapiVersion: json['minSmapiVersion']?.toString(),
    smapiTooOld: json['smapiTooOld'] == true,
    plugins: (json['plugins'] is List ? json['plugins'] as List : const [])
        .whereType<Map<String, dynamic>>()
        .map(ModCompatPluginAction.fromJson)
        .where((plugin) => plugin.pluginId.isNotEmpty)
        .toList(),
  );
}

class LaunchCompatMod {
  final String uniqueId;
  final String name;
  final String folderPath;
  final String title;
  final String reason;
  final String suggestion;

  LaunchCompatMod.fromJson(Map<String, dynamic> json)
    : uniqueId = (json['uniqueId'] ?? '').toString(),
      name = (json['name'] ?? '').toString(),
      folderPath = (json['folderPath'] ?? '').toString(),
      title = (json['title'] ?? '').toString(),
      reason = (json['reason'] ?? '').toString(),
      suggestion = (json['suggestion'] ?? '').toString();
}

class LaunchCompatCheckResult {
  final bool hasCritical;
  final List<LaunchCompatMod> mods;

  LaunchCompatCheckResult.fromJson(Map<String, dynamic> json)
    : hasCritical = json['hasCritical'] == true,
      mods = (json['mods'] is List ? json['mods'] as List : const [])
          .whereType<Map<String, dynamic>>()
          .map(LaunchCompatMod.fromJson)
          .toList();
}

class ModScanResult {
  final List<ModItem> mods;
  final String compatVersion;
  final int compatIncompatibleCount;
  final int compatNeedsAttentionCount;

  const ModScanResult({
    this.mods = const [],
    this.compatVersion = '',
    this.compatIncompatibleCount = 0,
    this.compatNeedsAttentionCount = 0,
  });

  factory ModScanResult.fromJson(Map<String, dynamic> json) => ModScanResult(
    mods: (json['mods'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => ModItem.fromJson(Map<String, dynamic>.from(item)))
        .toList(),
    compatVersion: (json['compatVersion'] ?? '').toString(),
    compatIncompatibleCount: (json['compatIncompatibleCount'] as num?)?.toInt() ?? 0,
    compatNeedsAttentionCount: (json['compatNeedsAttentionCount'] as num?)?.toInt() ?? 0,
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
  final String? contentPackFor;
  final List<String> missingDependencies;
  final List<String> disabledDependencies;
  final bool isDuplicate;
  final bool broken;
  final String? brokenReason;
  final int installedAtMs;
  final ModCompatInfo? compat;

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
    this.contentPackFor,
    this.brokenReason,
    this.installedAtMs = 0,
    this.compat,
  });

  bool get hasCompatIssue => compat?.hasIssue == true;

  bool get hasIssue => broken || isDuplicate || missingDependencies.isNotEmpty || hasCompatIssue;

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
        contentPackFor: () {
          final value = j['contentPackFor']?.toString().trim();
          return value == null || value.isEmpty ? null : value;
        }(),
        missingDependencies:
            (j['missingDependencies'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        disabledDependencies:
            (j['disabledDependencies'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        isDuplicate: j['isDuplicate'] == true,
        broken: j['broken'] == true,
        brokenReason: j['brokenReason']?.toString(),
        installedAtMs: (j['installedAtMs'] as num?)?.toInt() ?? 0,
        compat: j['compat'] is Map
            ? ModCompatInfo.fromJson(Map<String, dynamic>.from(j['compat'] as Map))
            : null,
      );
}

class ModFixPlugin {
  final String id;
  final String name;
  final String description;
  final String targetModId;
  final String version;
  final bool enabled;
  final bool configurable;
  final String configEditor; // none | schema | screen_key_overlay
  final bool hotReload;

  const ModFixPlugin({
    required this.id,
    required this.name,
    required this.description,
    required this.targetModId,
    required this.version,
    required this.enabled,
    this.configurable = false,
    this.configEditor = 'none',
    this.hotReload = false,
  });

  factory ModFixPlugin.fromJson(Map<String, dynamic> j) => ModFixPlugin(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        targetModId: (j['targetModId'] ?? '').toString(),
        version: (j['version'] ?? '1.0.0').toString(),
        enabled: j['enabled'] == true,
        configurable: j['configurable'] == true,
        configEditor: (j['configEditor'] ?? 'none').toString(),
        hotReload: j['hotReload'] == true,
      );
}

class QuickSaveSnapshot {
  final String saveFolderName;
  final String locationName;
  final String locationDisplayName;
  final int timeOfDay;
  final double stamina;
  final int health;
  final int dayOfMonth;
  final String season;
  final int year;
  final String savedAtUtc;

  const QuickSaveSnapshot({
    required this.saveFolderName,
    required this.locationName,
    required this.locationDisplayName,
    required this.timeOfDay,
    required this.stamina,
    required this.health,
    required this.dayOfMonth,
    required this.season,
    required this.year,
    required this.savedAtUtc,
  });

  String get formattedTime {
    final h = timeOfDay ~/ 100;
    final m = timeOfDay % 100;
    final period = h < 12 ? '上午' : (h < 18 ? '下午' : (h < 24 ? '晚上' : '凌晨'));
    final displayH = h >= 24 ? h - 24 : h;
    return '$period ${displayH.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  String get displayLocation =>
      locationDisplayName.isNotEmpty ? locationDisplayName : locationName;

  factory QuickSaveSnapshot.fromJson(Map<String, dynamic> j) => QuickSaveSnapshot(
        saveFolderName: (j['SaveFolderName'] ?? '').toString(),
        locationName: (j['LocationName'] ?? '').toString(),
        locationDisplayName: (j['LocationDisplayName'] ?? '').toString(),
        timeOfDay: (j['TimeOfDay'] as num?)?.toInt() ?? 600,
        stamina: (j['Stamina'] as num?)?.toDouble() ?? 0,
        health: (j['Health'] as num?)?.toInt() ?? 0,
        dayOfMonth: (j['DayOfMonth'] as num?)?.toInt() ?? 1,
        season: (j['Season'] ?? 'spring').toString(),
        year: (j['Year'] as num?)?.toInt() ?? 1,
        savedAtUtc: (j['SavedAtUtc'] ?? '').toString(),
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
  final QuickSaveSnapshot? quickSave;
  final bool hasMorningBackup;
  final String morningBackupTime;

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
    this.quickSave,
    this.hasMorningBackup = false,
    this.morningBackupTime = '',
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
        quickSave: j['quickSave'] is Map
            ? QuickSaveSnapshot.fromJson(Map<String, dynamic>.from(j['quickSave'] as Map))
            : null,
        hasMorningBackup: j['hasMorningBackup'] == true,
        morningBackupTime: (j['morningBackupTime'] ?? '').toString(),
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
  final String theme; // bay | lava | md3
  final String darkMode; // system | light | dark
  final String navStyle; // classic
  final bool enable8msBudgetPatch;
  final bool enableAdbLogThrottle;
  final bool enableMemoryOverlay;
  final bool enableGameThreadOrientation;
  final bool enableLaunchPreflight;
  final String downloadMirror; // auto | cnb | r2 | github
  // TODO(modpack): 预留给后续整合包/多套 Mod 配置功能
  // final String activeProfile;
  final bool onboardingCompleted;
  final int ignoredLauncherVersionCode;

  const LauncherSettings({
    this.theme = 'bay',
    this.darkMode = 'system',
    this.navStyle = 'classic',
    this.enable8msBudgetPatch = true,
    this.enableAdbLogThrottle = true,
    this.enableMemoryOverlay = false,
    this.enableGameThreadOrientation = true,
    this.enableLaunchPreflight = true,
    this.downloadMirror = 'auto',
    // this.activeProfile = '默认配置',
    this.onboardingCompleted = false,
    this.ignoredLauncherVersionCode = 0,
  });

  factory LauncherSettings.fromJson(Map<String, dynamic> j) {
    final rawTheme = (j['theme'] ?? 'bay').toString();
    final normTheme = (rawTheme == 'md3' || rawTheme == 'lava') ? rawTheme : 'bay';
    return LauncherSettings(
      theme: normTheme,
      darkMode: (j['darkMode'] ?? 'system').toString(),
      navStyle: 'classic',
      enable8msBudgetPatch: j['enable8msBudgetPatch'] != false,
      enableAdbLogThrottle: j['enableAdbLogThrottle'] != false,
      enableMemoryOverlay: j['enableMemoryOverlay'] == true,
      enableGameThreadOrientation: j['enableGameThreadOrientation'] != false,
      enableLaunchPreflight: j['enableLaunchPreflight'] != false,
      downloadMirror: (j['downloadMirror'] ?? 'auto').toString(),
      // activeProfile: (j['activeProfile'] ?? '默认配置').toString(),
      onboardingCompleted: j['onboardingCompleted'] == true,
      ignoredLauncherVersionCode: (j['ignoredLauncherVersionCode'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': theme,
        'darkMode': darkMode,
        'navStyle': navStyle,
        'enable8msBudgetPatch': enable8msBudgetPatch,
        'enableAdbLogThrottle': enableAdbLogThrottle,
        'enableMemoryOverlay': enableMemoryOverlay,
        'enableGameThreadOrientation': enableGameThreadOrientation,
        'enableLaunchPreflight': enableLaunchPreflight,
        'downloadMirror': downloadMirror,
        // 'activeProfile': activeProfile,
        'onboardingCompleted': onboardingCompleted,
        'ignoredLauncherVersionCode': ignoredLauncherVersionCode,
      };

  LauncherSettings copyWith({
    String? theme,
    String? darkMode,
    String? navStyle,
    bool? enable8msBudgetPatch,
    bool? enableAdbLogThrottle,
    bool? enableMemoryOverlay,
    bool? enableGameThreadOrientation,
    bool? enableLaunchPreflight,
    String? downloadMirror,
    bool? onboardingCompleted,
    int? ignoredLauncherVersionCode,
  }) =>
      LauncherSettings(
        theme: theme ?? this.theme,
        darkMode: darkMode ?? this.darkMode,
        navStyle: navStyle ?? this.navStyle,
        enable8msBudgetPatch: enable8msBudgetPatch ?? this.enable8msBudgetPatch,
        enableAdbLogThrottle: enableAdbLogThrottle ?? this.enableAdbLogThrottle,
        enableMemoryOverlay: enableMemoryOverlay ?? this.enableMemoryOverlay,
        enableGameThreadOrientation: enableGameThreadOrientation ?? this.enableGameThreadOrientation,
        enableLaunchPreflight: enableLaunchPreflight ?? this.enableLaunchPreflight,
        downloadMirror: downloadMirror ?? this.downloadMirror,
        // activeProfile: activeProfile,
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
        ignoredLauncherVersionCode: ignoredLauncherVersionCode ?? this.ignoredLauncherVersionCode,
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
      );
}

class OnlineSmapiInfo {
  final String version;
  final String minGameVersion;
  final String changelog;
  final int sizeBytes;
  final bool installed;
  final String installedVersion;
  final String status; // not_installed | update_available | up_to_date

  const OnlineSmapiInfo({
    required this.version,
    required this.minGameVersion,
    required this.changelog,
    required this.sizeBytes,
    required this.installed,
    required this.installedVersion,
    required this.status,
  });

  factory OnlineSmapiInfo.fromJson(Map<String, dynamic> j) => OnlineSmapiInfo(
        version: (j['version'] ?? '').toString(),
        minGameVersion: (j['minGameVersion'] ?? '').toString(),
        changelog: (j['changelog'] ?? '').toString(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
        installed: j['installed'] == true,
        installedVersion: (j['installedVersion'] ?? '').toString(),
        status: (j['status'] ?? 'not_installed').toString(),
      );
}

class OnlinePluginItem {
  final String id;
  final String name;
  final String version;
  final String description;
  final String targetModId;
  final int sizeBytes;
  final bool installed;
  final String installedVersion;
  final String status; // not_installed | update_available | up_to_date

  const OnlinePluginItem({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.targetModId,
    required this.sizeBytes,
    required this.installed,
    required this.installedVersion,
    required this.status,
  });

  factory OnlinePluginItem.fromJson(Map<String, dynamic> j) => OnlinePluginItem(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        version: (j['version'] ?? '1.0.0').toString(),
        description: (j['description'] ?? '').toString(),
        targetModId: (j['targetModId'] ?? '').toString(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
        installed: j['installed'] == true,
        installedVersion: (j['installedVersion'] ?? '').toString(),
        status: (j['status'] ?? 'not_installed').toString(),
      );
}

class OnlineLauncherInfo {
  final String version;
  final int versionCode;
  final String publishedAt;
  final String changelog;
  final String path;
  final String downloadUrl;
  final int sizeBytes;
  final String sha256;
  final String installedVersion;
  final int installedVersionCode;
  final String status; // update_available | up_to_date

  const OnlineLauncherInfo({
    required this.version,
    required this.versionCode,
    required this.publishedAt,
    required this.changelog,
    required this.path,
    required this.downloadUrl,
    required this.sizeBytes,
    required this.sha256,
    required this.installedVersion,
    required this.installedVersionCode,
    required this.status,
  });

  bool get hasUpdate => status == 'update_available';

  factory OnlineLauncherInfo.fromJson(Map<String, dynamic> j) => OnlineLauncherInfo(
        version: (j['version'] ?? '').toString(),
        versionCode: (j['versionCode'] as num?)?.toInt() ?? 0,
        publishedAt: (j['publishedAt'] ?? '').toString(),
        changelog: (j['changelog'] ?? '').toString(),
        path: (j['path'] ?? '').toString(),
        downloadUrl: (j['downloadUrl'] ?? '').toString(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
        sha256: (j['sha256'] ?? '').toString(),
        installedVersion: (j['installedVersion'] ?? '').toString(),
        installedVersionCode: (j['installedVersionCode'] as num?)?.toInt() ?? 0,
        status: (j['status'] ?? 'up_to_date').toString(),
      );
}

class OnlineRegistryData {
  final String updatedAt;
  final String activeMirrorId;
  final String activeMirrorName;
  final OnlineLauncherInfo? launcher;
  final OnlineSmapiInfo? smapi;
  final List<OnlinePluginItem> plugins;

  const OnlineRegistryData({
    required this.updatedAt,
    required this.activeMirrorId,
    required this.activeMirrorName,
    this.launcher,
    required this.smapi,
    required this.plugins,
  });

  factory OnlineRegistryData.fromJson(Map<String, dynamic> j) => OnlineRegistryData(
        updatedAt: (j['updatedAt'] ?? '').toString(),
        activeMirrorId: (j['activeMirrorId'] ?? '').toString(),
        activeMirrorName: (j['activeMirrorName'] ?? '').toString(),
        launcher: j['launcher'] is Map
            ? OnlineLauncherInfo.fromJson(Map<String, dynamic>.from(j['launcher'] as Map))
            : null,
        smapi: j['smapi'] is Map
            ? OnlineSmapiInfo.fromJson(Map<String, dynamic>.from(j['smapi'] as Map))
            : null,
        plugins: (j['plugins'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => OnlinePluginItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class LogLine {
  final String text;
  final String level; // error | warn | trace | info

  const LogLine({required this.text, this.level = 'info'});

  factory LogLine.fromJson(Map<String, dynamic> j) => LogLine(
        text: (j['text'] ?? '').toString(),
        level: (j['level'] ?? 'info').toString(),
      );
}

class TranslatedIssue {
  final String severity; // error | warn
  final String title;
  final String explanation;
  final String suggestion;
  final String modName;
  final String folderPath;
  final bool canDisableMod;

  const TranslatedIssue({
    required this.severity,
    required this.title,
    required this.explanation,
    required this.suggestion,
    required this.modName,
    required this.folderPath,
    required this.canDisableMod,
  });

  factory TranslatedIssue.fromJson(Map<String, dynamic> j) => TranslatedIssue(
        severity: (j['severity'] ?? 'error').toString(),
        title: (j['title'] ?? '').toString(),
        explanation: (j['explanation'] ?? '').toString(),
        suggestion: (j['suggestion'] ?? '').toString(),
        modName: (j['modName'] ?? '').toString(),
        folderPath: (j['folderPath'] ?? '').toString(),
        canDisableMod: j['canDisableMod'] == true,
      );
}

class ModProfileHint {
  final String uniqueId;
  final String name;
  final String version;

  const ModProfileHint({
    required this.uniqueId,
    required this.name,
    required this.version,
  });

  factory ModProfileHint.fromJson(Map<String, dynamic> j) => ModProfileHint(
        uniqueId: (j['uniqueId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        version: (j['version'] ?? '').toString(),
      );
}

class ModProfile {
  final String id;
  final String name;
  final bool builtin;
  final List<String> enabledModIds;
  final List<ModProfileHint> modHints;

  const ModProfile({
    required this.id,
    required this.name,
    required this.builtin,
    required this.enabledModIds,
    this.modHints = const [],
  });

  ModProfileHint? hintFor(String uniqueId) {
    final lower = uniqueId.toLowerCase();
    for (final h in modHints) {
      if (h.uniqueId.toLowerCase() == lower) return h;
    }
    return null;
  }

  factory ModProfile.fromJson(Map<String, dynamic> j) => ModProfile(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        builtin: j['builtin'] == true,
        enabledModIds: (j['enabledModIds'] as List? ?? const []).map((e) => e.toString()).toList(),
        modHints: (j['modHints'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => ModProfileHint.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class ModProfilesState {
  final String activeProfileId;
  final List<ModProfile> profiles;
  final Map<String, String> saveBindings;

  const ModProfilesState({
    this.activeProfileId = 'default',
    this.profiles = const [],
    this.saveBindings = const {},
  });

  bool get isCustomUnsaved => activeProfileId == 'custom';

  ModProfile? get activeProfile {
    if (isCustomUnsaved) return null;
    for (final p in profiles) {
      if (p.id == activeProfileId) return p;
    }
    return profiles.isNotEmpty ? profiles.first : null;
  }

  ModProfile? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Every save defaults to the built-in 'default' profile unless explicitly bound to another.
  ModProfile? effectiveProfileForSave(String folderName) {
    final bound = findById(saveBindings[folderName]);
    if (bound != null) return bound;
    return findById('default') ?? (profiles.isNotEmpty ? profiles.first : null);
  }

  factory ModProfilesState.fromJson(Map<String, dynamic> j) => ModProfilesState(
        activeProfileId: (j['activeProfileId'] ?? 'default').toString(),
        profiles: (j['profiles'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => ModProfile.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        saveBindings: (j['saveBindings'] is Map)
            ? (j['saveBindings'] as Map).map((k, v) => MapEntry(k.toString(), v.toString()))
            : const {},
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
