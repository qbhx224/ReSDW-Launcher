import '../l10n/l10n.dart';

class GameStatus {
  final bool gameInstalled;
  final String gamePackage;
  final String gameVersion;
  final bool gameSupported;
  final String gameUnsupportedReason;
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
    this.gameUnsupportedReason = '',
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
        gameUnsupportedReason: (j['gameUnsupportedReason'] ?? '').toString(),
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

  String unsupportedTitle(AppLocalizations l10n) => switch (gameUnsupportedReason) {
        'missing_arm64_32bit' => l10n.game32BitTitle,
        'missing_arm64' => l10n.missing64BitGamePackage,
        'missing_content' => l10n.missingGameAssets,
        'not_64bit_device' => l10n.deviceLacks64BitSupport,
        'apk_unreadable' => l10n.cannotReadGamePackage,
        _ => l10n.unsupportedGameVersion,
      };

  String unsupportedDetail(AppLocalizations l10n, String fallbackMinVer) {
    final minVer = minSupportedGameVersion.isNotEmpty ? minSupportedGameVersion : fallbackMinVer;
    final verText = gameVersion.isNotEmpty ? ' $gameVersion' : '';
    return switch (gameUnsupportedReason) {
      'missing_arm64_32bit' => l10n.game32BitDetail(verText),
      'missing_arm64' => l10n.gameMissingArmDetail(verText),
      'missing_content' => l10n.gameMissingContentDetail(verText),
      'not_64bit_device' => l10n.device32BitDetail,
      'apk_unreadable' => l10n.gameUnreadableDetail(verText),
      _ => l10n.gameVersionDetail(gameVersion, minVer),
    };
  }

  String unsupportedBadgeLabel(AppLocalizations l10n) => switch (gameUnsupportedReason) {
        'missing_arm64_32bit' => l10n.game32BitBadge(gameVersion),
        'missing_arm64' => l10n.gameMissingArmBadge(gameVersion),
        'missing_content' => l10n.gameMissingContentBadge(gameVersion),
        'not_64bit_device' => l10n.game32BitDevice,
        'apk_unreadable' => l10n.gameUnreadableBadge(gameVersion),
        _ => l10n.gameUpdateBadge(gameVersion),
      };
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
  final String? testedMaxVersion;
  final bool untestedVersion;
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
    this.testedMaxVersion,
    this.untestedVersion = false,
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
    testedMaxVersion: json['testedMaxVersion']?.toString(),
    untestedVersion: json['untestedVersion'] == true,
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

final _nexusModPath = RegExp(r'^/stardewvalley/mods/([0-9]+)(?:/|$)', caseSensitive: false);
final _nexusUpdateKey = RegExp(r'^\s*nexus\s*:\s*([0-9]+)(?:@.*)?\s*$', caseSensitive: false);
final _modVersion = RegExp(r'^[vV]?([0-9]+(?:\.[0-9]+){0,3})(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$');

String? _extractNexusId(List<String> updateKeys, String url) {
  for (final key in updateKeys) {
    final raw = _nexusUpdateKey.firstMatch(key)?.group(1);
    final id = raw != null ? int.tryParse(raw) : null;
    if (id != null && id > 0) return '$id';
  }
  final uri = Uri.tryParse(url.trim());
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      (uri.host == 'nexusmods.com' || uri.host.endsWith('.nexusmods.com'))) {
    final raw = _nexusModPath.firstMatch(uri.path)?.group(1);
    final id = raw != null ? int.tryParse(raw) : null;
    if (id != null && id > 0) return '$id';
  }
  return null;
}

String _modDownloadPage(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https') &&
      (uri.host == 'nexusmods.com' || uri.host.endsWith('.nexusmods.com'))) {
    final id = _nexusModPath.firstMatch(uri.path)?.group(1);
    if (id != null) return 'https://www.nexusmods.com/stardewvalley/mods/$id?tab=files';
  }
  return url;
}

class ModUpdateInfo {
  final String uniqueId;
  final String installedVersion;
  final String latestVersion;
  final String url;
  final String source;
  final String? testedMaxVersion;
  final bool untestedUpdate;

  ModUpdateInfo.fromJson(Map<String, dynamic> json)
    : uniqueId = (json['uniqueId'] ?? '').toString(),
      installedVersion = (json['installedVersion'] ?? '').toString(),
      latestVersion = (json['latestVersion'] ?? '').toString().trim(),
      url = _modDownloadPage((json['url'] ?? '').toString()),
      source = (json['source'] ?? 'web').toString(),
      testedMaxVersion = json['testedMaxVersion']?.toString(),
      untestedUpdate = json['untestedUpdate'] == true;

  bool isNewerThan(String installed) {
    final local = installed.trim();
    final a = _modVersion.firstMatch(latestVersion);
    final b = _modVersion.firstMatch(local);
    if (a == null || b == null) {
      return latestVersion.toLowerCase() != local.toLowerCase();
    }

    final left = a.group(1)!.split('.');
    final right = b.group(1)!.split('.');
    for (var i = 0; i < 4; i++) {
      final order = _compareNumeric(i < left.length ? left[i] : '0', i < right.length ? right[i] : '0');
      if (order != 0) return order > 0;
    }

    final leftPre = a.group(2)?.split('.');
    final rightPre = b.group(2)?.split('.');
    if (leftPre == null || rightPre == null) return leftPre == null && rightPre != null;
    final numeric = RegExp(r'^[0-9]+$');
    for (var i = 0; i < leftPre.length && i < rightPre.length; i++) {
      final leftId = leftPre[i];
      final rightId = rightPre[i];
      final leftIsNumber = numeric.hasMatch(leftId);
      final rightIsNumber = numeric.hasMatch(rightId);
      if (leftIsNumber != rightIsNumber) return rightIsNumber;
      final order = leftIsNumber ? _compareNumeric(leftId, rightId) : leftId.compareTo(rightId);
      if (order != 0) return order > 0;
    }
    return leftPre.length > rightPre.length;
  }

  static int _compareNumeric(String a, String b) => BigInt.parse(a).compareTo(BigInt.parse(b));
}

class ModUpdateIgnoreRule {
  final String mode;
  final String version;

  ModUpdateIgnoreRule.fromJson(Map<String, dynamic> json)
    : mode = (json['mode'] ?? '').toString(),
      version = (json['version'] ?? '').toString();
}

class ModUpdateCheckResult {
  final int checkedAtMs;
  final int checkedCount;
  final Map<String, ModUpdateInfo> updates;
  final Map<String, ModUpdateIgnoreRule> ignored;

  int get updateCount => updates.length;

  const ModUpdateCheckResult._({
    required this.checkedAtMs,
    required this.checkedCount,
    required this.updates,
    required this.ignored,
  });

  ModUpdateCheckResult.fromJson(Map<String, dynamic> json)
    : checkedAtMs = (json['checkedAtMs'] as num?)?.toInt() ?? 0,
      checkedCount = (json['checkedCount'] as num?)?.toInt() ?? 0,
      updates = _parseById(json['updates'], ModUpdateInfo.fromJson),
      ignored = _parseById(json['ignored'], ModUpdateIgnoreRule.fromJson);

  Map<String, ModItem> applicableMods(Iterable<ModItem> mods) {
    final preferred = <String, ModItem>{};
    for (final mod in mods) {
      final id = mod.uniqueId.toLowerCase();
      if (mod.broken || !updates.containsKey(id)) continue;
      final previous = preferred[id];
      if (previous == null || (mod.enabled && !previous.enabled)) {
        preferred[id] = mod;
      }
    }
    preferred.removeWhere((id, mod) {
      final update = updates[id]!;
      return update.latestVersion.isEmpty ||
          update.url.isEmpty ||
          !update.isNewerThan(mod.version);
    });
    return preferred;
  }

  ModUpdateCheckResult forInstalledMods(Iterable<ModItem> mods) {
    if (updates.isEmpty) return this;
    final applicable = applicableMods(mods);
    if (applicable.length == updates.length) return this;
    return ModUpdateCheckResult._(
      checkedAtMs: checkedAtMs,
      checkedCount: checkedCount,
      updates: {for (final id in applicable.keys) id: updates[id]!},
      ignored: ignored,
    );
  }

  static Map<String, T> _parseById<T>(
    Object? json,
    T Function(Map<String, dynamic>) parse,
  ) {
    if (json is! Map) return const {};
    return {
      for (final entry in json.entries)
        if (entry.key is String && entry.value is Map<String, dynamic>)
          (entry.key as String).toLowerCase(): parse(entry.value as Map<String, dynamic>),
    };
  }
}

class ModItem {
  final String uniqueId;
  final String name;
  final String alias;
  final String author;
  final String version;
  final String description;
  final List<String> updateKeys;
  final String url;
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
    this.alias = '',
    required this.author,
    required this.version,
    required this.description,
    this.updateKeys = const [],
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
    this.url = '',
  });

  bool get hasAlias => alias.isNotEmpty;

  String get displayName => alias.isNotEmpty ? alias : (name.isNotEmpty ? name : uniqueId);

  String? get nexusId => _extractNexusId(updateKeys, url);

  String get downloadPageUrl => _modDownloadPage(url);

  bool get hasCompatIssue => compat?.hasIssue == true;

  bool get hasIssue => broken || isDuplicate || missingDependencies.isNotEmpty || hasCompatIssue;

  factory ModItem.fromJson(Map<String, dynamic> j) => ModItem(
        uniqueId: (j['uniqueId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        alias: (j['alias'] ?? '').toString().trim(),
        author: (j['author'] ?? 'Unknown').toString(),
        version: (j['version'] ?? '0.0.0').toString(),
        description: (j['description'] ?? '').toString(),
        updateKeys:
            (j['updateKeys'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        url: (j['url'] ?? '').toString(),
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

  String formattedTime(AppLocalizations l10n) {
    final h = timeOfDay ~/ 100;
    final m = timeOfDay % 100;
    final period = h < 12 ? l10n.morning : (h < 18 ? l10n.afternoon : (h < 24 ? l10n.evening : l10n.lateNight));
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

// Apply each edit to the last successfully saved settings, even during fast taps.
typedef SettingsEdit = LauncherSettings Function(LauncherSettings current);
typedef SaveSettings = Future<LauncherSettings?> Function(SettingsEdit edit);

class LauncherSettings {
  final String language;
  final String theme; // bay | lava | md3
  final String darkMode; // system | light | dark
  final String navStyle; // classic
  final bool enable8msBudgetPatch;
  final bool enableAdbLogThrottle;
  final bool enableMemoryOverlay;
  final bool enableGameThreadOrientation;
  final bool enableLaunchPreflight;
  final String downloadMirror; // auto | cnb | r2 | github
  final bool onboardingCompleted;
  final int ignoredLauncherVersionCode;
  final bool enableRemoteCoop;
  final double fontScale;

  const LauncherSettings({
    String language = 'system',
    this.theme = 'bay',
    this.darkMode = 'system',
    this.navStyle = 'classic',
    this.enable8msBudgetPatch = true,
    this.enableAdbLogThrottle = true,
    this.enableMemoryOverlay = false,
    this.enableGameThreadOrientation = true,
    this.enableLaunchPreflight = true,
    this.downloadMirror = 'auto',
    this.onboardingCompleted = false,
    this.ignoredLauncherVersionCode = 0,
    this.enableRemoteCoop = false,
    this.fontScale = 1.0,
  }) : language = language == 'zh_Hans' || language == 'zh_Hant' || language == 'en'
          ? language
          : 'system';

  factory LauncherSettings.fromJson(Map<String, dynamic> j) {
    final rawTheme = (j['theme'] ?? 'bay').toString();
    final normTheme = (rawTheme == 'md3' || rawTheme == 'lava') ? rawTheme : 'bay';
    final rawScale = (j['fontScale'] as num?)?.toDouble() ?? 1.0;
    final normScale = rawScale.isFinite ? rawScale.clamp(0.80, 2.00).toDouble() : 1.0;
    return LauncherSettings(
      language: j['language'] is String ? j['language'] as String : 'system',
      theme: normTheme,
      darkMode: (j['darkMode'] ?? 'system').toString(),
      navStyle: 'classic',
      enable8msBudgetPatch: j['enable8msBudgetPatch'] != false,
      enableAdbLogThrottle: j['enableAdbLogThrottle'] != false,
      enableMemoryOverlay: j['enableMemoryOverlay'] == true,
      enableGameThreadOrientation: j['enableGameThreadOrientation'] != false,
      enableLaunchPreflight: j['enableLaunchPreflight'] != false,
      downloadMirror: (j['downloadMirror'] ?? 'auto').toString(),
      onboardingCompleted: j['onboardingCompleted'] == true,
      ignoredLauncherVersionCode: (j['ignoredLauncherVersionCode'] as num?)?.toInt() ?? 0,
      enableRemoteCoop: j['enableRemoteCoop'] == true,
      fontScale: normScale,
    );
  }

  Map<String, dynamic> toJson() => {
        'language': language,
        'theme': theme,
        'darkMode': darkMode,
        'navStyle': navStyle,
        'enable8msBudgetPatch': enable8msBudgetPatch,
        'enableAdbLogThrottle': enableAdbLogThrottle,
        'enableMemoryOverlay': enableMemoryOverlay,
        'enableGameThreadOrientation': enableGameThreadOrientation,
        'enableLaunchPreflight': enableLaunchPreflight,
        'downloadMirror': downloadMirror,
        'onboardingCompleted': onboardingCompleted,
        'ignoredLauncherVersionCode': ignoredLauncherVersionCode,
        'enableRemoteCoop': enableRemoteCoop,
        'fontScale': fontScale,
      };

  LauncherSettings copyWith({
    String? language,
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
    bool? enableRemoteCoop,
    double? fontScale,
  }) =>
      LauncherSettings(
        language: language ?? this.language,
        theme: theme ?? this.theme,
        darkMode: darkMode ?? this.darkMode,
        navStyle: navStyle ?? this.navStyle,
        enable8msBudgetPatch: enable8msBudgetPatch ?? this.enable8msBudgetPatch,
        enableAdbLogThrottle: enableAdbLogThrottle ?? this.enableAdbLogThrottle,
        enableMemoryOverlay: enableMemoryOverlay ?? this.enableMemoryOverlay,
        enableGameThreadOrientation: enableGameThreadOrientation ?? this.enableGameThreadOrientation,
        enableLaunchPreflight: enableLaunchPreflight ?? this.enableLaunchPreflight,
        downloadMirror: downloadMirror ?? this.downloadMirror,
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
        ignoredLauncherVersionCode: ignoredLauncherVersionCode ?? this.ignoredLauncherVersionCode,
        enableRemoteCoop: enableRemoteCoop ?? this.enableRemoteCoop,
        fontScale: fontScale ?? this.fontScale,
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

  String displayName(AppLocalizations l10n) => switch (id) {
    'vanilla' => l10n.vanillaGame,
    'default' => l10n.defaultAllMods,
    _ => name,
  };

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

class ImportProgress {
  final String stage;
  final String message;
  final int percent;
  final int fileIndex;
  final int totalFiles;
  final String fileName;
  final int extractedEntries;
  final int totalEntries;
  final bool done;

  const ImportProgress({
    required this.stage,
    required this.message,
    required this.percent,
    this.fileIndex = 1,
    this.totalFiles = 1,
    this.fileName = '',
    this.extractedEntries = 0,
    this.totalEntries = 0,
    this.done = false,
  });

  factory ImportProgress.fromJson(Map<String, dynamic> j) => ImportProgress(
        stage: (j['stage'] ?? '').toString(),
        message: (j['message'] ?? '').toString(),
        percent: (j['percent'] as num?)?.toInt() ?? 0,
        fileIndex: (j['fileIndex'] as num?)?.toInt() ?? 1,
        totalFiles: (j['totalFiles'] as num?)?.toInt() ?? 1,
        fileName: (j['fileName'] ?? '').toString(),
        extractedEntries: (j['extractedEntries'] as num?)?.toInt() ?? 0,
        totalEntries: (j['totalEntries'] as num?)?.toInt() ?? 0,
        done: j['done'] == true,
      );
}
