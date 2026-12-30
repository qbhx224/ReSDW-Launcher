import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api/launcher_api.dart';
import 'l10n/l10n.dart';
import 'models/models.dart';
import 'pages/mods_page.dart';
import 'pages/mods/mod_downloads_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/saves_page.dart';
import 'pages/settings_page.dart';
import 'pages/smapi_page.dart';
import 'pages/start_page.dart';
import 'theme/palettes.dart';
import 'widgets/launcher_spotlight_guide.dart';
import 'widgets/launcher_toast.dart';
import 'widgets/launcher_update_dialog.dart';
import 'widgets/md3_components.dart';
import 'widgets/mod_profiles_sheet.dart' show profileExtrasSummary;

Future<BootstrapState?> _fetchInitialBootstrap() async {
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      return await LauncherApi.instance.system
          .getBootstrapState()
          .timeout(const Duration(milliseconds: 1500), onTimeout: () => null);
    } on MissingPluginException {
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        continue;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
  return null;
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();
  BootstrapState? initialBootstrap;
  try {
    initialBootstrap = await _fetchInitialBootstrap();
    if (initialBootstrap != null &&
        initialBootstrap.snapshot?.status == null &&
        (initialBootstrap.settings?.onboardingCompleted ?? false)) {
      final live = await LauncherApi.instance.system
          .getLauncherSnapshot()
          .timeout(const Duration(milliseconds: 900), onTimeout: () => null);
      if (live != null && live.status != null) {
        initialBootstrap = BootstrapState(
          settings: initialBootstrap.settings,
          systemTheme: initialBootstrap.systemTheme,
          snapshot: live,
          isLive: true,
        );
      }
    }
  } catch (_) {}
  runApp(ReSdwApp(initialBootstrap: initialBootstrap));
  binding.allowFirstFrame();
}

@pragma('vm:entry-point')
Future<void> downloadsMain() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();
  BootstrapState? initialBootstrap;
  try {
    initialBootstrap = await _fetchInitialBootstrap();
  } catch (_) {}
  runApp(_StandaloneDownloadsApp(initialBootstrap: initialBootstrap));
  binding.allowFirstFrame();
}

class _StandaloneDownloadsApp extends StatefulWidget {
  final BootstrapState? initialBootstrap;

  const _StandaloneDownloadsApp({this.initialBootstrap});

  @override
  State<_StandaloneDownloadsApp> createState() => _StandaloneDownloadsAppState();
}

class _StandaloneDownloadsAppState extends State<_StandaloneDownloadsApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  final LauncherToastController _toastController = LauncherToastController();
  late LauncherSettings _settings;
  SystemThemeData? _systemTheme;
  StreamSubscription<NativeEvent>? _eventSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings = widget.initialBootstrap?.settings ?? const LauncherSettings();
    _systemTheme = widget.initialBootstrap?.systemTheme;
    _eventSub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'systemThemeChanged') {
        setState(() => _systemTheme = SystemThemeData.fromJson(ev.payload));
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _toastController.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (_settings.darkMode == 'system' && mounted) {
      setState(() {});
    }
  }

  Brightness _resolveBrightness() {
    if (_settings.darkMode == 'dark') return Brightness.dark;
    if (_settings.darkMode == 'light') return Brightness.light;
    if (_systemTheme != null) {
      return _systemTheme!.systemDark ? Brightness.dark : Brightness.light;
    }
    return WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  void _showToast(String msg) {
    _toastController.show(
      navigatorState: _navKey.currentState,
      message: msg,
      adaptiveBottomMargin: (_) => 24.0,
    );
  }

  static String _colorHex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  @override
  Widget build(BuildContext context) {
    final brightness = _resolveBrightness();
    final scheme = resolveColorScheme(
      theme: _settings.theme,
      brightness: brightness,
      sys: _systemTheme,
    );
    final l10n = lookupAppLocalizations(
      resolveLauncherLocale(
        _settings.language,
        WidgetsBinding.instance.platformDispatcher.locales.firstOrNull,
      ),
    );
    return MaterialApp(
      title: 'ReSDW Downloads',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navKey,
      locale: _settings.language == 'system'
          ? null
          : resolveLauncherLocale(_settings.language, null),
      supportedLocales: launcherLocales,
      localeResolutionCallback: (locale, _) =>
          resolveLauncherLocale('system', locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildMd3Theme(scheme),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final scale = _settings.fontScale.clamp(0.80, 2.00).toDouble();
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: ModDownloadsPage(
        onModsChanged: () async {},
        onOpenBrowser: () async {
          final isDark = scheme.brightness == Brightness.dark;
          try {
            await LauncherApi.instance.system.openModBrowser(
              'https://www.nexusmods.com/stardewvalley/mods/',
              title: l10n.browseModsOnline,
              theme: {
                'isDark': isDark,
                'primary': _colorHex(scheme.primary),
                'onPrimary': _colorHex(scheme.onPrimary),
                'primaryContainer': _colorHex(scheme.primaryContainer),
                'onPrimaryContainer': _colorHex(scheme.onPrimaryContainer),
                'surface': _colorHex(scheme.surface),
                'surfaceContainer': _colorHex(scheme.surfaceContainer),
                'surfaceContainerHigh': _colorHex(scheme.surfaceContainerHigh),
                'onSurface': _colorHex(scheme.onSurface),
                'onSurfaceVariant': _colorHex(scheme.onSurfaceVariant),
                'outlineVariant': _colorHex(scheme.outlineVariant),
                'error': _colorHex(scheme.error),
              },
            );
          } catch (_) {}
          SystemNavigator.pop();
        },
        onToast: _showToast,
      ),
    );
  }
}

class ReSdwApp extends StatefulWidget {
  final BootstrapState? initialBootstrap;

  const ReSdwApp({super.key, this.initialBootstrap});

  @override
  State<ReSdwApp> createState() => _ReSdwAppState();
}

class _ReSdwAppState extends State<ReSdwApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<ModsPageState> _modsKey = GlobalKey<ModsPageState>();
  final GlobalKey<LauncherSpotlightOverlayState> _guideKey =
      GlobalKey<LauncherSpotlightOverlayState>();
  final LauncherGuideTargets _guideTargets = LauncherGuideTargets();
  final LauncherToastController _toastController = LauncherToastController();
  StreamSubscription<NativeEvent>? _eventSub;

  // This state sits above MaterialApp, including during bootstrap.
  AppLocalizations get l10n => lookupAppLocalizations(resolveLauncherLocale(
    _settings.language, WidgetsBinding.instance.platformDispatcher.locales.firstOrNull,
  ));

  GameStatus? _status;
  List<ModItem> _mods = const [];
  ModUpdateCheckResult? _modUpdates;
  bool _checkingModUpdates = true;
  int _modUpdateRevision = 0;
  List<ModFixPlugin> _modFixes = const [];
  List<SaveItem> _saves = const [];
  List<BackupListItem>? _backups;
  LauncherSettings _settings = const LauncherSettings();
  StorageInfo? _storage;
  DiagnosticsSnapshot? _diag;
  ModProfilesState _profiles = const ModProfilesState();
  SystemThemeData? _systemTheme;

  int _tabIndex = 2; // Centered on 启动 (Mod | 存档 | 启动 | SMAPI | 设置)
  bool _showSpotlightGuide = false;
  String _modFilter = 'all';
  bool _launching = false;
  bool _bootstrapped = false;
  bool _primaryLoadFailed = false;
  int _refreshGeneration = 0;
  int _primaryRequest = 0;
  int _backupsRequest = 0;
  LaunchProgress? _progress;
  ImportProgress? _importProgress;
  String? _lastSyncedBarKey;
  DateTime? _lastBackAt;
  double _lastKeyboardInset = 0;

  // Silent cloud update check state (non-intrusive red dots)
  bool _smapiUpdateAvailable = false;
  String _latestSmapiVersion = '';
  int _pluginUpdateCount = 0;
  OnlineLauncherInfo? _launcherUpdateInfo;
  bool _launcherUpdatePromptShown = false;
  int _localeRevision = 0;
  int? _checkingLocale;
  Future<LauncherSettings?> _pendingSave = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _eventSub = LauncherApi.instance.events.listen(_onNativeEvent);

    final boot = widget.initialBootstrap;
    if (boot != null) {
      if (boot.settings != null) _settings = boot.settings!;
      if (boot.systemTheme != null) _systemTheme = boot.systemTheme;
      final snap = boot.snapshot;
      if (snap != null && snap.status != null) {
        _status = snap.status;
        _mods = snap.mods;
        _modFixes = snap.modFixes;
        _saves = snap.saves;
        if (snap.backups != null) _backups = snap.backups;
        if (snap.storage != null) _storage = snap.storage;
        if (snap.diagnostics != null) _diag = snap.diagnostics;
        if (snap.profiles case final profiles?) _profiles = profiles;
      }
      _bootstrapped = true;
      final generation = ++_refreshGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_checkModUpdatesOnStartup());
        if (boot.isLive && _status != null) {
          unawaited(_refreshSecondary(generation));
          unawaited(_silentCheckUpdates());
        } else {
          unawaited(_refreshAll());
        }
      });
    } else {
      _bootstrap();
    }
  }

  @override
  void dispose() {
    _toastController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _eventSub?.cancel();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!mounted || _settings.language != 'system') return;
    unawaited(_refreshLocalizedData());
  }

  Future<void> _bootstrap() async {
    final generation = ++_refreshGeneration;
    await Future.wait<void>([
      _loadSystemTheme(),
      _loadSettings(),
      _refreshPrimary(generation).timeout(
        const Duration(milliseconds: 600),
        onTimeout: () {},
      ),
    ]);
    if (!mounted) return;
    setState(() => _bootstrapped = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_checkModUpdatesOnStartup());
      unawaited(_refreshSecondary(_refreshGeneration));
      unawaited(_silentCheckUpdates());
    });
  }

  Future<void> _loadSystemTheme() async {
    try {
      final raw = await LauncherApi.instance.system.getSystemTheme();
      if (raw != null && mounted) {
        setState(() {
          _systemTheme = SystemThemeData.fromJson(raw);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    try {
      final loaded = await LauncherApi.instance.system.getSettings();
      if (loaded != null && mounted) {
        setState(() {
          _settings = loaded;
        });
      }
    } catch (_) {}
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    double bottomInset = 0;
    for (final view in WidgetsBinding.instance.platformDispatcher.views) {
      if (view.viewInsets.bottom > bottomInset) {
        bottomInset = view.viewInsets.bottom;
      }
    }
    if (_lastKeyboardInset > 0 && bottomInset == 0) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    _lastKeyboardInset = bottomInset;
  }

  DateTime? _lastPullCompatSync;

  Future<void> _refreshModsAndCompat() async {
    final now = DateTime.now();
    if (_lastPullCompatSync == null || now.difference(_lastPullCompatSync!) >= const Duration(seconds: 60)) {
      _lastPullCompatSync = now;
      try {
        await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      } catch (_) {}
    }
    await _refreshAll();
  }

  Future<void> _refreshAll() async {
    final generation = ++_refreshGeneration;
    await _refreshPrimary(generation);
    if (!mounted || !_bootstrapped || generation != _refreshGeneration) return;
    unawaited(_refreshSecondary(generation));
    unawaited(_silentCheckUpdates());
  }

  Future<void> _refreshPrimary(int generation) async {
    final request = ++_primaryRequest;
    final backupsRequest = _backupsRequest;
    if (_primaryLoadFailed) setState(() => _primaryLoadFailed = false);
    try {
      final snap = await LauncherApi.instance.system.getLauncherSnapshot();
      if (!mounted || request != _primaryRequest || generation != _refreshGeneration) return;
      if (snap == null || snap.status == null) {
        throw StateError(l10n.missingLauncherStatus);
      }

      setState(() {
        _status = snap.status;
        _mods = snap.mods;
        _modFixes = snap.modFixes;
        _saves = snap.saves;
        if (snap.backups != null && backupsRequest == _backupsRequest) {
          _backups = snap.backups;
        }
        if (snap.storage != null) _storage = snap.storage;
        if (snap.diagnostics != null) _diag = snap.diagnostics;
        if (snap.profiles case final profiles?) _profiles = profiles;
      });
    } catch (e) {
      if (!mounted || request != _primaryRequest || generation != _refreshGeneration) return;
      if (_status == null) {
        setState(() => _primaryLoadFailed = true);
      } else {
        _showToast(l10n.refreshFailed(formatRpcError(e, l10n)));
      }
    }
  }

  Future<void> _refreshSecondary(int generation) async {
    await Future.wait<void>([
      _refreshBackups(generation),
      _refreshDiagnostics(generation),
    ]);
  }

  Future<void> _refreshBackups(int generation) async {
    final request = ++_backupsRequest;
    try {
      final backups = await LauncherApi.instance.saves.listBackups();
      if (!mounted ||
          request != _backupsRequest ||
          generation != _refreshGeneration) {
        return;
      }
      setState(() => _backups = backups);
    } catch (_) {}
  }

  Future<void> _refreshDiagnostics(int generation) async {
    try {
      final diag = await LauncherApi.instance.system.getDiagnostics();
      if (!mounted || generation != _refreshGeneration || diag == null) return;
      setState(() => _diag = diag);
    } catch (_) {}
  }

  Future<void> _checkModUpdatesOnStartup() async {
    await _readModUpdateCache(_modUpdateRevision);
    if (!mounted) return;
    final revision = _modUpdateRevision;
    try {
      final result = await LauncherApi.instance.mods.checkModUpdates();
      if (!mounted) return;
      if (revision == _modUpdateRevision) {
        setState(() => _modUpdates = result);
      } else {
        await _readModUpdateCache(_modUpdateRevision);
      }
    } catch (_) {
      // Keep the cached results when the update service is unavailable.
    } finally {
      if (mounted) setState(() => _checkingModUpdates = false);
    }
  }

  Future<void> _readModUpdateCache(int revision) async {
    try {
      final result = await LauncherApi.instance.mods.getCachedModUpdates();
      if (!mounted || revision != _modUpdateRevision || result == null) return;
      setState(() => _modUpdates = result);
    } catch (_) {
      // Older hosts may not support the update cache RPC.
    }
  }

  void _onModUpdatesChanged(ModUpdateCheckResult result) {
    final revision = ++_modUpdateRevision;
    final previousCheck = _modUpdates?.checkedAtMs ?? 0;
    setState(() => _modUpdates = result);
    if (result.checkedAtMs < previousCheck) {
      unawaited(_readModUpdateCache(revision));
    }
  }

  Future<void> _silentCheckUpdates() async {
    final revision = _localeRevision;
    if (_checkingLocale == revision) return;
    _checkingLocale = revision;
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: false);
      if (!mounted || revision != _localeRevision || reg == null) return;
      final smapiHasUpdate = reg.smapi != null && reg.smapi!.status == 'update_available';
      final smapiLatest = reg.smapi?.version ?? '';
      final pluginUpdates = reg.plugins.where((p) => p.installed && p.status == 'update_available').length;
      final launcherInfo = reg.launcher;
      final launcherChanged = _launcherUpdateInfo?.version != launcherInfo?.version ||
          _launcherUpdateInfo?.versionCode != launcherInfo?.versionCode ||
          _launcherUpdateInfo?.status != launcherInfo?.status ||
          _launcherUpdateInfo?.changelog != launcherInfo?.changelog;
      if (_smapiUpdateAvailable != smapiHasUpdate ||
          _pluginUpdateCount != pluginUpdates ||
          _latestSmapiVersion != smapiLatest ||
          launcherChanged) {
        setState(() {
          _smapiUpdateAvailable = smapiHasUpdate;
          _latestSmapiVersion = smapiLatest;
          _pluginUpdateCount = pluginUpdates;
          _launcherUpdateInfo = launcherInfo;
        });
      }

      if (launcherInfo != null &&
          launcherInfo.hasUpdate &&
          _settings.onboardingCompleted &&
          !_launcherUpdatePromptShown &&
          (launcherInfo.versionCode <= 0 ||
              launcherInfo.versionCode != _settings.ignoredLauncherVersionCode)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navCtx = _navKey.currentContext;
          if (!mounted || revision != _localeRevision || navCtx == null || _launcherUpdatePromptShown) return;
          _launcherUpdatePromptShown = true;
          showLauncherUpdateDialog(
            navCtx,
            info: launcherInfo,
            allowIgnore: true,
            onIgnoreVersion: (code) async {
              if (await _saveSettings((s) => s.copyWith(ignoredLauncherVersionCode: code)) == null) return;
              _showToast(l10n.launcherSkipped(launcherInfo.version));
            },
            onToast: _showToast,
          );
        });
      }
    } catch (_) {
      // Silent failure on offline / timeout — never disturb the user
    } finally {
      if (_checkingLocale == revision) _checkingLocale = null;
    }
  }

  void _onNativeEvent(NativeEvent ev) {
    if (!mounted) return;
    switch (ev.name) {
      case 'openModDownloads':
        if (_tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
        break;
      case 'launchProgress':
        final p = LaunchProgress.fromJson(ev.payload);
        setState(() {
          _progress = p;
          if (p.error != null && p.error!.isNotEmpty) {
            _launching = false;
          } else if (p.done) {
            _launching = false;
          } else {
            _launching = true;
          }
        });
        if (p.error != null && p.error!.isNotEmpty) {
          _showToast(l10n.launchFailed(p.error!));
        }
        break;
      case 'importProgress':
        final imp = ImportProgress.fromJson(ev.payload);
        setState(() {
          _importProgress = imp.done ? null : imp;
        });
        break;
      case 'toast':
        final msg = ev.payload['message']?.toString();
        if (msg != null && msg.isNotEmpty) _showToast(msg);
        break;
      case 'refresh':
        _refreshAll();
        break;
      case 'systemThemeChanged':
        setState(() {
          _systemTheme = SystemThemeData.fromJson(ev.payload);
        });
        break;
      case 'modProfileImported':
        _showMissingProfileModsSheet(ev.payload);
        break;
      case 'translationTargetRequired':
        _showTranslationTargetSheet(ev.payload);
        break;
      case 'legacyXnbRejected':
        _showLegacyXnbRejectedDialog(ev.payload);
        break;
    }
  }

  Future<void> _showLegacyXnbRejectedDialog(Map<String, dynamic> payload) async {
    final navCtx = _navKey.currentContext;
    if (navCtx == null || !mounted) return;
    final files = (payload['files'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    await showDialog<void>(
      context: navCtx,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          icon: Icon(Icons.warning_amber_rounded, color: cs.error, size: 32),
          title: Text(l10n.legacyXnbModsUnsupported),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.legacyXnbDetail,
                ),
                if (files.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.blockedFiles(files.length),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...files.take(6).map(
                              (f) => Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '• $f',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                            ),
                        if (files.length > 6)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.totalFiles(files.length),
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.gotIt),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showTranslationTargetSheet(Map<String, dynamic> payload) async {
    final navCtx = _navKey.currentContext;
    if (navCtx == null || !mounted) return;
    final pendingId = (payload['pendingId'] ?? '').toString();
    final sourceName = (payload['sourceName'] ?? l10n.translationPack).toString();
    final fileCount = (payload['fileCount'] as num?)?.toInt() ?? 1;
    final rawCandidates = (payload['candidates'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (pendingId.isEmpty || rawCandidates.isEmpty) return;

    final chosenUniqueId = await showModalBottomSheet<String>(
      context: navCtx,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => _TranslationTargetPickerSheet(
        sourceName: sourceName,
        fileCount: fileCount,
        candidates: rawCandidates,
      ),
    );

    if (chosenUniqueId == null || chosenUniqueId.isEmpty) {
      unawaited(LauncherApi.instance.mods.cancelPendingTranslation(pendingId));
      return;
    }

    try {
      final res = await LauncherApi.instance.mods.applyPendingTranslation(pendingId, chosenUniqueId);
      final targetName = (res['targetName'] ?? chosenUniqueId).toString();
      _showToast(l10n.appliedTranslationTo(targetName));
      await _refreshAll();
    } catch (e) {
      _showToast(l10n.couldNotApplyTranslation(formatRpcError(e, l10n)));
    }
  }

  Future<void> _showMissingProfileModsSheet(Map<String, dynamic> payload) async {
    final navCtx = _navKey.currentContext;
    if (navCtx == null || !mounted) return;
    final profileMap = payload['profile'] is Map
        ? Map<String, dynamic>.from(payload['profile'] as Map)
        : const <String, dynamic>{};
    final profileName = (profileMap['name'] ?? l10n.importedProfile).toString();
    final matchedCount = (payload['matchedCount'] as num?)?.toInt() ?? 0;
    final rawMissing = (payload['missingMods'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final hasExtras = payload['hasExtras'] == true;
    if (rawMissing.isEmpty && !hasExtras) return;
    final summary = hasExtras ? profileExtrasSummary(l10n, payload) : '';
    if (rawMissing.isEmpty) {
      await showDialog<void>(
        context: navCtx,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(profileName),
          content: Text(summary),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.ok))],
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: navCtx,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(ctx)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer, size: 22),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AutoMarqueeText(
                          l10n.missingProfileMods(profileName, rawMissing.length),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.installMissingMods(matchedCount),
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (hasExtras) Text(summary),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: rawMissing.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final m = rawMissing[idx];
                    final name = (m['name'] ?? m['uniqueId'] ?? '').toString();
                    final ver = (m['version'] ?? '').toString();
                    final uid = (m['uniqueId'] ?? '').toString();
                    return GlassSurfaceCard(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AutoMarqueeText(
                                  name,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                                if (uid.isNotEmpty && uid != name) ...[
                                  const SizedBox(height: 2),
                                  AutoMarqueeText(
                                    uid,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (ver.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: cs.secondaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'v$ver',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        LauncherApi.instance.haptic('confirm');
                        final lines = rawMissing.asMap().entries.map((e) {
                          final m = e.value;
                          final n = (m['name'] ?? m['uniqueId'] ?? '').toString();
                          final v = (m['version'] ?? '').toString();
                          final uid = (m['uniqueId'] ?? '').toString();
                          return '${e.key + 1}. $n${v.isNotEmpty ? ' (v$v)' : ''}${uid.isNotEmpty && uid != n ? ' [$uid]' : ''}';
                        }).join('\n');
                        final text = l10n.missingModList(profileName, lines);
                        await LauncherApi.instance.system.copyText(text);
                        _showToast(l10n.missingModsCopied);
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(l10n.copyList),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l10n.ok),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _refreshLocalizedData() {
    _localeRevision++;
    setState(() {
      _diag = null;
      _launcherUpdateInfo = null;
    });
    return _refreshAll();
  }

  Future<LauncherSettings?> _saveSettings(SettingsEdit edit) {
    return _pendingSave = _pendingSave.then((_) async {
      try {
        final updated = edit(_settings);
        await LauncherApi.instance.system.saveSettings(updated);
        if (!mounted) return null;
        final languageChanged = updated.language != _settings.language;
        setState(() => _settings = updated);
        if (languageChanged) unawaited(_refreshLocalizedData());
        return updated;
      } catch (e) {
        if (mounted) _showToast(l10n.saveSettingsFailed(formatRpcError(e, l10n)));
        return null;
      }
    });
  }

  Future<void> _launchGame({String? profileId, String? saveFolderName}) async {
    if (_launching) return;
    setState(() {
      _launching = true;
      _progress = LaunchProgress(message: l10n.preparingToLaunch, percent: 5);
    });
    try {
      LaunchCompatCheckResult? compat;
      try {
        compat = await LauncherApi.instance.mods.checkLaunchCompat(
          profileId: profileId,
          saveFolderName: saveFolderName,
        );
      } catch (_) {
        // An unavailable compatibility check should not prevent launch.
      }
      if (!mounted) return;

      var disableCriticalMods = false;
      if (compat != null && compat.hasCritical) {
        final dialogHostContext = _navKey.currentContext;
        if (dialogHostContext == null || !dialogHostContext.mounted) return;
        final mods = compat.mods;
        final choice = await showDialog<bool>(
          context: dialogHostContext,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.modsMayCrashTheGame),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final mod in mods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${mod.name}\n', style: const TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(text: mod.reason.isEmpty ? mod.title : mod.reason),
                    ])),
                  ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.cancel)),
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.launchAnyway)),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.disableAndPlay)),
            ],
          ),
        );
        if (!mounted) return;
        if (choice == null) {
          setState(() {
            _launching = false;
            _progress = null;
          });
          return;
        }
        disableCriticalMods = choice;
      }

      await LauncherApi.instance.system.launchGame(
        profileId: profileId,
        saveFolderName: saveFolderName,
        disableCriticalMods: disableCriticalMods,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _launching = false;
          _progress = null;
        });
        _showToast(l10n.launchFailed(formatRpcError(e, l10n)));
      }
    }
  }

  Future<void> _viewModFromLog(String path) async {
    try {
      final exists = await LauncherApi.instance.mods.modDirectoryExists(path);
      if (!mounted) return;
      if (!exists) {
        _showToast(l10n.modFolderNoLongerExists);
        return;
      }
      setState(() => _tabIndex = 0);
      await _modsKey.currentState?.revealMod(path);
    } catch (e) {
      if (mounted) _showToast(l10n.couldNotOpenMod(formatRpcError(e, l10n)));
    }
  }

  Future<void> _installOnboardingPlugins(List<String> pluginIds) async {
    if (pluginIds.isEmpty) return;
    _showToast(l10n.onboardingPluginsInstallingToast(pluginIds.length));
    var installed = 0;
    var failed = 0;
    for (final id in pluginIds) {
      try {
        await LauncherApi.instance.smapi.installOnlineModFix(id);
        installed++;
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    if (installed > 0) {
      await _refreshPrimary(_refreshGeneration);
    }
    if (!mounted) return;
    if (failed == 0 && installed > 0) {
      _showToast(l10n.onboardingPluginsInstalledToast(installed));
    } else if (installed > 0) {
      _showToast(l10n.onboardingPluginsPartialToast(installed, failed));
    }
  }

  void _handleRootBack() {
    // Priority 0: Step back or dismiss interactive spotlight guide if active
    if (_showSpotlightGuide && (_guideKey.currentState?.handleBack() ?? false)) {
      return;
    }
    // Priority 1: Cancel Mod multi-select mode if active
    if (_tabIndex == 0 && (_modsKey.currentState?.handleBack() ?? false)) {
      return;
    }
    // Priority 2: Return to Start tab (index 2) from any other root tab
    if (_tabIndex != 2) {
      LauncherApi.instance.haptic();
      setState(() => _tabIndex = 2);
      return;
    }
    // Priority 3: Double-back within 2s on Start tab to exit cleanly
    final now = DateTime.now();
    if (_lastBackAt == null || now.difference(_lastBackAt!) > const Duration(seconds: 2)) {
      _lastBackAt = now;
      LauncherApi.instance.haptic();
      _showToast(l10n.pressBackAgainToExit);
    } else {
      SystemNavigator.pop();
    }
  }

  void _showToast(String msg) {
    final shown = _toastController.show(
      navigatorState: _navKey.currentState,
      message: msg,
      adaptiveBottomMargin: adaptiveNavBottomMargin,
    );
    if (shown) return;

    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    final ctx = messenger.context;
    final isTab = Responsive.isTablet(ctx);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(buildLauncherSnackBar(msg, isTablet: isTab));
  }

  Brightness _resolveBrightness() {
    if (_settings.darkMode == 'dark') return Brightness.dark;
    if (_settings.darkMode == 'light') return Brightness.light;
    if (_systemTheme != null) {
      return _systemTheme!.systemDark ? Brightness.dark : Brightness.light;
    }
    return WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  void _syncSystemBars(ColorScheme cs) {
    final isDark = cs.brightness == Brightness.dark;
    final hex = '#${(cs.surface.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final key = '$isDark:$hex';
    if (_lastSyncedBarKey == key) return;
    _lastSyncedBarKey = key;
    LauncherApi.instance.system.syncSystemBars(isDark: isDark, background: hex);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = _resolveBrightness();
    final scheme = resolveColorScheme(
      theme: _settings.theme,
      brightness: brightness,
      sys: _systemTheme,
    );
    _syncSystemBars(scheme);

    final issueCount = _status?.issueModCount ?? 0;
    final modUpdates = _modUpdates?.forInstalledMods(_mods);

    return MaterialApp(
      title: 'ReSDW Launcher',
      debugShowCheckedModeBanner: false,
      locale: _settings.language == 'system'
          ? null
          : resolveLauncherLocale(_settings.language, null),
      supportedLocales: launcherLocales,
      // Flutter also caches the platform result while locale is overridden.
      // Manual locales are already resolved and carry their own script.
      localeResolutionCallback: (locale, _) =>
          resolveLauncherLocale('system', locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      navigatorKey: _navKey,
      scaffoldMessengerKey: _messengerKey,
      theme: buildMd3Theme(scheme),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final scale = _settings.fontScale.clamp(0.80, 2.00).toDouble();
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: GlobalTaskProgressOverlay(
            progress: _importProgress,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: !_bootstrapped
          ? const AmbientGlassBackdrop(
              child: Center(child: CircularProgressIndicator()),
            )
          : !_settings.onboardingCompleted
              ? OnboardingPage(
                  key: const ValueKey('onboarding_wizard'),
                  status: _status,
                  settings: _settings,
                  installedModFixes: _modFixes,
                  onRefreshStatus: _refreshAll,
                  onSaveSettings: _saveSettings,
                  onComplete: (selectedPluginIds) async {
                    await _saveSettings((s) => s.copyWith(onboardingCompleted: true));
                    if (mounted) {
                      setState(() {
                        _tabIndex = 2;
                        _showSpotlightGuide = true;
                      });
                      if (selectedPluginIds.isNotEmpty) {
                        unawaited(_installOnboardingPlugins(selectedPluginIds));
                      }
                    }
                  },
                )
              : PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) _handleRootBack();
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      LauncherShell(
                        tabIndex: _tabIndex,
                        issueCount: issueCount,
                        hasSmapiUpdates: _smapiUpdateAvailable || _pluginUpdateCount > 0,
                        hasSettingsUpdates: _launcherUpdateInfo?.hasUpdate == true,
                        onTabSelected: (idx) {
                          LauncherApi.instance.haptic();
                          setState(() => _tabIndex = idx);
                        },
                        pages: [
                          ModsPage(
                            key: _modsKey,
                            mods: _mods,
                            profiles: _profiles,
                            initialFilter: _modFilter,
                            modUpdates: modUpdates,
                            checkingModUpdates: _checkingModUpdates,
                            onModUpdatesChanged: _onModUpdatesChanged,
                            onRefresh: _refreshModsAndCompat,
                            onModsChanged: () => _refreshPrimary(_refreshGeneration),
                            onToast: _showToast,
                            headerActionsKey: _guideTargets.modsActionsKey,
                          ),
                          SavesPage(
                            saves: _saves,
                            profiles: _profiles,
                            onRefresh: _refreshAll,
                            onLaunchWithProfile: (pid, saveFolderName) {
                              setState(() => _tabIndex = 2);
                              _launchGame(profileId: pid, saveFolderName: saveFolderName);
                            },
                            onToast: _showToast,
                            importButtonKey: _guideTargets.savesImportKey,
                          ),
                          if (_status == null)
                            Center(
                              child: _primaryLoadFailed
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 20),
                                      child: ResponsiveCenter(
                                        maxWidth: 480,
                                        child: ErrorBanner(
                                          title: l10n.couldNotLoadGameStatus,
                                          subtitle: l10n.retryStatusHint,
                                          actionLabel: l10n.retry,
                                          onAction: _refreshAll,
                                        ),
                                      ),
                                    )
                                  : const CircularProgressIndicator(),
                            )
                          else
                            StartPage(
                              visible: _tabIndex == 2,
                              remoteCoopEnabled: _settings.enableRemoteCoop,
                              status: _status,
                              mods: _mods,
                              profiles: _profiles,
                              modUpdates: modUpdates,
                              launching: _launching,
                              progress: _progress,
                              onLaunch: () => _launchGame(),
                              onRefresh: _refreshAll,
                              onToast: _showToast,
                              onNavigate: (tab, {modFilter}) {
                                if (tab == 0 && modFilter != null) {
                                  _modsKey.currentState?.showFilter(modFilter);
                                }
                                setState(() {
                                  if (modFilter != null) _modFilter = modFilter;
                                  _tabIndex = tab;
                                });
                              },
                              heroCardKey: _guideTargets.startHeroKey,
                            ),
                          SmapiPage(
                            status: _status,
                            modFixes: _modFixes,
                            settings: _settings,
                            diag: _diag,
                            smapiUpdateAvailable: _smapiUpdateAvailable,
                            latestSmapiVersion: _latestSmapiVersion,
                            pluginUpdateCount: _pluginUpdateCount,
                            onRefresh: _refreshAll,
                            onSaveSettings: _saveSettings,
                            onToast: _showToast,
                            onViewMod: _viewModFromLog,
                            coreCardKey: _guideTargets.smapiCoreKey,
                            hubTilesKey: _guideTargets.smapiHubKey,
                          ),
                          SettingsPage(
                            status: _status,
                            settings: _settings,
                            storage: _storage,
                            backups: _backups,
                            onBackupsChanged: (updated) {
                              if (!mounted) return;
                              ++_backupsRequest;
                              setState(() => _backups = updated);
                            },
                            onDataRestored: () async {
                              if (mounted) await _refreshPrimary(_refreshGeneration);
                            },
                            systemTheme: _systemTheme,
                            launcherUpdateInfo: _launcherUpdateInfo,
                            onLauncherUpdateChecked: (info) {
                              if (!mounted) return;
                              setState(() => _launcherUpdateInfo = info);
                            },
                            onSaveSettings: _saveSettings,
                            onRefresh: _refreshAll,
                            onToast: _showToast,
                            guideTileKey: _guideTargets.settingsGuideKey,
                            onStartGuide: () {
                              setState(() {
                                _tabIndex = 2;
                                _showSpotlightGuide = true;
                              });
                            },
                          ),
                        ],
                      ),
                      if (_showSpotlightGuide)
                        LauncherSpotlightOverlay(
                          key: _guideKey,
                          targets: _guideTargets,
                          onSwitchTab: (idx) {
                            if (mounted && _tabIndex != idx) {
                              setState(() => _tabIndex = idx);
                            }
                          },
                          onPrepareModsTab: () {
                            _modsKey.currentState?.handleBack();
                          },
                          onFinish: () {
                            if (mounted) {
                              setState(() {
                                _showSpotlightGuide = false;
                                _tabIndex = 2;
                              });
                            }
                          },
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _TranslationTargetPickerSheet extends StatefulWidget {
  final String sourceName;
  final int fileCount;
  final List<Map<String, dynamic>> candidates;

  const _TranslationTargetPickerSheet({
    required this.sourceName,
    required this.fileCount,
    required this.candidates,
  });

  @override
  State<_TranslationTargetPickerSheet> createState() => _TranslationTargetPickerSheetState();
}

class _TranslationTargetPickerSheetState extends State<_TranslationTargetPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.candidates
        : widget.candidates.where((c) {
            final name = (c['displayName'] ?? c['name'] ?? '').toString().toLowerCase();
            final rawName = (c['name'] ?? '').toString().toLowerCase();
            final uid = (c['uniqueId'] ?? '').toString().toLowerCase();
            return name.contains(q) || rawName.contains(q) || uid.contains(q);
          }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        2,
        20,
        sheetBottomPadding(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.translate_rounded, color: cs.onPrimaryContainer, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.chooseAModToTranslate,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    AutoMarqueeText(
                      context.l10n.chooseTranslationTarget(widget.sourceName, widget.fileCount),
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LauncherSearchField(
            controller: _searchCtrl,
            hintText: context.l10n.installedModSearchHint,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        context.l10n.noMatchingInstalledMods,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final c = filtered[idx];
                      final uid = (c['uniqueId'] ?? '').toString();
                      final displayName = (c['displayName'] ?? c['name'] ?? uid).toString();
                      final reason = (c['reason'] ?? '').toString();
                      final score = (c['score'] as num?)?.toDouble() ?? 0.0;
                      return GlassSurfaceCard(
                        borderRadius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                        onTap: () => Navigator.pop(context, uid),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AutoMarqueeText(
                                    displayName,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  AutoMarqueeText(
                                    uid,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (score >= 0.45 && reason.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: cs.secondaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  reason,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Builds the launcher floating toast SnackBar.
///
/// Flutter's [Scaffold] already positions floating snack bars above
/// [Scaffold.bottomNavigationBar] (on root tabs) and above system bottom
/// insets / keyboard (on pushed sub-pages), so only a compact breathing margin
/// is needed here.
SnackBar buildLauncherSnackBar(String msg, {required bool isTablet}) {
  return SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    width: isTablet ? 440 : null,
    margin: isTablet ? null : const EdgeInsets.fromLTRB(16, 0, 16, 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    duration: const Duration(seconds: 2),
  );
}

/// Adapts floating bottom navigation bar elevation to the device's physical navigation mode:
/// - Classic 3-button nav bar (>=36dp): clears system bar + 8dp
/// - Edge-to-edge gesture indicator pill ("小白条", 1..35dp): clears indicator pill + 12dp
/// - Fullscreen hidden indicator (0dp): comfortable 16dp bottom float
double adaptiveNavBottomMargin(double sysBottomInset) {
  if (sysBottomInset >= 36) return sysBottomInset + 8;
  if (sysBottomInset > 0) return sysBottomInset + 12;
  return 16;
}

class LauncherShell extends StatelessWidget {
  final int tabIndex;
  final int issueCount;
  final bool hasSmapiUpdates;
  final bool hasSettingsUpdates;
  final ValueChanged<int> onTabSelected;
  final List<Widget> pages;

  const LauncherShell({
    super.key,
    required this.tabIndex,
    required this.issueCount,
    required this.hasSmapiUpdates,
    this.hasSettingsUpdates = false,
    required this.onTabSelected,
    required this.pages,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTablet = Responsive.isTablet(context);
    final sysBottom = MediaQuery.of(context).padding.bottom;
    final navBottom = adaptiveNavBottomMargin(sysBottom);

    if (isTablet) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: AmbientGlassBackdrop(
          child: Row(
            children: [
              RepaintBoundary(
                child: _AdaptiveSideRail(
                  selectedIndex: tabIndex,
                  issueCount: issueCount,
                  hasSmapiUpdates: hasSmapiUpdates,
                  hasSettingsUpdates: hasSettingsUpdates,
                  onSelected: onTabSelected,
                ),
              ),
              Expanded(
                child: IndexedStack(index: tabIndex, children: pages),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: AmbientGlassBackdrop(
        child: Stack(
          fit: StackFit.expand,
          children: [
            IndexedStack(index: tabIndex, children: pages),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: navBottom + 56,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        cs.surface.withValues(alpha: 0.0),
                        cs.surface.withValues(alpha: isDark ? 0.65 : 0.55),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: RepaintBoundary(
        child: _ClassicCapsuleBar(
          selectedIndex: tabIndex,
          issueCount: issueCount,
          hasSmapiUpdates: hasSmapiUpdates,
          hasSettingsUpdates: hasSettingsUpdates,
          bottomMargin: navBottom,
          onSelected: onTabSelected,
        ),
      ),
    );
  }
}

class GlobalTaskProgressOverlay extends StatelessWidget {
  final ImportProgress? progress;
  final Widget child;

  const GlobalTaskProgressOverlay({
    super.key,
    required this.progress,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final active = progress != null && !progress!.done ? progress : null;
    if (active == null) return child;
    final media = MediaQuery.of(context);
    final isTablet = Responsive.isTablet(context);
    final navBottom = adaptiveNavBottomMargin(media.padding.bottom);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          left: isTablet ? 24 : 16,
          right: isTablet ? 24 : 16,
          bottom: isTablet
              ? media.padding.bottom + 18
              : navBottom + kLauncherCapsuleBarHeight + 12,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? 460 : double.infinity,
              ),
              child: _ImportProgressBanner(progress: active),
            ),
          ),
        ),
      ],
    );
  }
}

class _ImportProgressBanner extends StatelessWidget {
  final ImportProgress progress;

  const _ImportProgressBanner({required this.progress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = progress.percent.clamp(0, 100);
    final determinate = pct > 0 && pct <= 100;
    final batchPrefix = progress.totalFiles > 1
        ? context.l10n.batchSuffix(progress.fileIndex, progress.totalFiles)
        : '';
    final stage = progress.stage.toLowerCase();
    final hasName = progress.fileName.isNotEmpty;
    final String title;
    final String fallbackDetail;
    if (stage == 'backup') {
      title = hasName
          ? context.l10n.backingUpFile(batchPrefix, progress.fileName)
          : context.l10n.backingUpArchive(batchPrefix);
      fallbackDetail = context.l10n.processingTask;
    } else if (stage == 'export') {
      title = hasName
          ? context.l10n.exportingFile(batchPrefix, progress.fileName)
          : context.l10n.exportingArchive(batchPrefix);
      fallbackDetail = context.l10n.processingTask;
    } else if (stage == 'restore') {
      title = hasName
          ? context.l10n.restoringFile(progress.fileName)
          : context.l10n.restoringArchive;
      fallbackDetail = context.l10n.processingTask;
    } else {
      title = hasName
          ? context.l10n.importingFile(batchPrefix, progress.fileName)
          : context.l10n.importingArchive(batchPrefix);
      fallbackDetail = context.l10n.processingArchive;
    }
    final detail = progress.message.isNotEmpty ? progress.message : fallbackDetail;

    return Material(
      key: const ValueKey('import-progress-banner'),
      color: cs.surfaceContainerHigh,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AutoMarqueeText(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                if (determinate) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            AutoMarqueeText(
              detail,
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: determinate ? pct / 100.0 : null,
                backgroundColor: cs.surfaceContainerHighest,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              (stage == 'backup' || stage == 'export')
                  ? context.l10n.largePackHint
                  : context.l10n.largeArchiveHint,
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurfaceVariant.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<(IconData, IconData, String)> _navigationItems(AppLocalizations l10n) => [
    (Icons.extension_outlined, Icons.extension_rounded, l10n.navMods),
    (Icons.archive_outlined, Icons.archive_rounded, l10n.saves),
    (Icons.play_arrow_outlined, Icons.play_arrow_rounded, l10n.play),
    (Icons.memory_outlined, Icons.memory_rounded, 'SMAPI'),
    (Icons.tune_outlined, Icons.tune_rounded, l10n.settings),
  ];

class _ClassicCapsuleBar extends StatelessWidget {
  final int selectedIndex;
  final int issueCount;
  final bool hasSmapiUpdates;
  final bool hasSettingsUpdates;
  final double bottomMargin;
  final ValueChanged<int> onSelected;

  const _ClassicCapsuleBar({
    required this.selectedIndex,
    required this.issueCount,
    required this.hasSmapiUpdates,
    required this.hasSettingsUpdates,
    required this.bottomMargin,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = _navigationItems(context.l10n);
    final cs = Theme.of(context).colorScheme;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.45),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / items.length;
                return Stack(
                  children: [
                    // Smooth horizontal sliding MD3 capsule indicator
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      left: selectedIndex * slotWidth,
                      top: 0,
                      bottom: 0,
                      width: slotWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(26),
                              onTap: () => onSelected(i),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AnimatedScale(
                                    scale: i == selectedIndex ? 1.08 : 1.0,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutBack,
                                    child: i == 0 && issueCount > 0
                                        ? Badge.count(
                                            count: issueCount,
                                            maxCount: 99,
                                            child: Icon(
                                              i == selectedIndex ? items[i].$2 : items[i].$1,
                                              size: 21,
                                              color: i == selectedIndex
                                                  ? cs.onPrimaryContainer
                                                  : cs.onSurfaceVariant,
                                            ),
                                          )
                                        : ((i == 3 && hasSmapiUpdates) ||
                                                (i == 4 && hasSettingsUpdates))
                                            ? Badge(
                                                smallSize: 7,
                                                child: Icon(
                                                  i == selectedIndex ? items[i].$2 : items[i].$1,
                                                  size: 21,
                                                  color: i == selectedIndex
                                                      ? cs.onPrimaryContainer
                                                      : cs.onSurfaceVariant,
                                                ),
                                              )
                                            : Icon(
                                                i == selectedIndex ? items[i].$2 : items[i].$1,
                                                size: 21,
                                                color: i == selectedIndex
                                                    ? cs.onPrimaryContainer
                                                    : cs.onSurfaceVariant,
                                              ),
                                  ),
                                  const SizedBox(height: 2),
                                  AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 180),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w500,
                                      color: i == selectedIndex
                                          ? cs.onPrimaryContainer
                                          : cs.onSurfaceVariant,
                                    ),
                                    child: AutoMarqueeText(items[i].$3, textAlign: TextAlign.center),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
  }
}

/// Floating vertical MD3 Navigation Rail for tablets & unfolded foldables (>=720dp).
class _AdaptiveSideRail extends StatelessWidget {
  final int selectedIndex;
  final int issueCount;
  final bool hasSmapiUpdates;
  final bool hasSettingsUpdates;
  final ValueChanged<int> onSelected;

  const _AdaptiveSideRail({
    required this.selectedIndex,
    required this.issueCount,
    required this.hasSmapiUpdates,
    required this.hasSettingsUpdates,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = _navigationItems(context.l10n);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pad = MediaQuery.of(context).padding;
    final availHeight = MediaQuery.sizeOf(context).height - pad.top - pad.bottom;
    final compact = availHeight < 440;
    final outerVPad = compact ? 8.0 : 16.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(pad.left + 14, pad.top + outerVPad, 6, pad.bottom + outerVPad),
      child: Container(
        width: 82,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(compact ? 24 : 28),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45), width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.06),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 14, horizontal: compact ? 6 : 8),
        child: Column(
          children: [
            if (!compact) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/icons/app_icon.png',
                  width: 42,
                  height: 42,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        _RailItem(
                          icon: i == selectedIndex ? items[i].$2 : items[i].$1,
                          label: items[i].$3,
                          selected: i == selectedIndex,
                          compact: compact,
                          badgeCount: i == 0 ? issueCount : 0,
                          showDot: (i == 3 && hasSmapiUpdates) ||
                              (i == 4 && hasSettingsUpdates),
                          onTap: () => onSelected(i),
                        ),
                        if (i < items.length - 1) SizedBox(height: compact ? 4 : 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final int badgeCount;
  final bool showDot;
  final VoidCallback onTap;

  const _RailItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.badgeCount,
    required this.showDot,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = selected ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    Widget iconWidget = Icon(icon, size: compact ? 20 : 22, color: fg);
    if (badgeCount > 0) {
      iconWidget = Badge.count(count: badgeCount, maxCount: 99, child: iconWidget);
    } else if (showDot) {
      iconWidget = Badge(smallSize: 7, child: iconWidget);
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Material(
      color: selected ? cs.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(compact ? 16 : 18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          height: compact ? 48 : 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              SizedBox(height: compact ? 2 : 3),
              AutoMarqueeText(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 10.5 : 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
