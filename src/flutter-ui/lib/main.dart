import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'bridge/native_bridge.dart';
import 'models/models.dart';
import 'pages/mods_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/saves_page.dart';
import 'pages/settings_page.dart';
import 'pages/smapi_page.dart';
import 'pages/start_page.dart';
import 'theme/palettes.dart';
import 'widgets/md3_components.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: true,
      brightnessResolver: Theme.maybeBrightnessOf,
      child: const ReSdwApp(),
    ),
  );
}

class ReSdwApp extends StatefulWidget {
  const ReSdwApp({super.key});

  @override
  State<ReSdwApp> createState() => _ReSdwAppState();
}

class _ReSdwAppState extends State<ReSdwApp> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<ModsPageState> _modsKey = GlobalKey<ModsPageState>();
  StreamSubscription<NativeEvent>? _eventSub;

  GameStatus? _status;
  List<ModItem> _mods = const [];
  List<ModFixPlugin> _modFixes = const [];
  List<SaveItem> _saves = const [];
  List<BackupListItem> _backups = const [];
  LauncherSettings _settings = const LauncherSettings();
  StorageInfo? _storage;
  DiagnosticsSnapshot? _diag;
  SystemThemeData? _systemTheme;

  int _tabIndex = 2; // Centered on 启动 (Mod | 存档 | 启动 | SMAPI | 设置)
  String _modFilter = 'all';
  bool _launching = false;
  bool _bootstrapped = false;
  LaunchProgress? _progress;
  String? _lastSyncedBarKey;
  DateTime? _lastBackAt;

  // Silent cloud update check state (non-intrusive red dots)
  bool _smapiUpdateAvailable = false;
  String _latestSmapiVersion = '';
  int _pluginUpdateCount = 0;
  bool _silentChecking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _eventSub = NativeBridge.instance.events.listen(_onNativeEvent);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSub?.cancel();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _loadSystemTheme(),
      _loadSettings(),
    ]);
    if (mounted) setState(() => _bootstrapped = true);
    await _refreshAll();
  }

  Future<void> _loadSystemTheme() async {
    try {
      final raw = await NativeBridge.instance.call('getSystemTheme');
      if (raw is Map && mounted) {
        setState(() {
          _systemTheme = SystemThemeData.fromJson(Map<String, dynamic>.from(raw));
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    try {
      final raw = await NativeBridge.instance.call('getSettings');
      if (raw is Map && mounted) {
        setState(() {
          _settings = LauncherSettings.fromJson(Map<String, dynamic>.from(raw));
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    try {
      final raw = await NativeBridge.instance.call('getLauncherSnapshot');
      if (!mounted || raw is! Map) return;
      final snap = Map<String, dynamic>.from(raw);
      setState(() {
        if (snap['status'] is Map) {
          _status = GameStatus.fromJson(Map<String, dynamic>.from(snap['status'] as Map));
        }
        if (snap['mods'] is List) {
          _mods = (snap['mods'] as List)
              .whereType<Map>()
              .map((e) => ModItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (snap['modFixes'] is List) {
          _modFixes = (snap['modFixes'] as List)
              .whereType<Map>()
              .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (snap['saves'] is List) {
          _saves = (snap['saves'] as List)
              .whereType<Map>()
              .map((e) => SaveItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (snap['backups'] is List) {
          _backups = (snap['backups'] as List)
              .whereType<Map>()
              .map((e) => BackupListItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (snap['storage'] is Map) {
          _storage = StorageInfo.fromJson(Map<String, dynamic>.from(snap['storage'] as Map));
        }
        if (snap['diagnostics'] is Map) {
          _diag = DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(snap['diagnostics'] as Map));
        }
      });
      // Fire-and-forget silent update check (reuses 3-min registry cache, always compares live local versions)
      unawaited(_silentCheckUpdates());
    } catch (e) {
      _showToast('刷新状态失败：$e');
    }
  }

  Future<void> _silentCheckUpdates() async {
    if (_silentChecking) return;
    _silentChecking = true;
    try {
      final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': false});
      if (!mounted || raw is! Map) return;
      final reg = OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
      final smapiHasUpdate = reg.smapi != null && reg.smapi!.status == 'update_available';
      final smapiLatest = reg.smapi?.version ?? '';
      final pluginUpdates = reg.plugins.where((p) => p.installed && p.status == 'update_available').length;
      if (_smapiUpdateAvailable != smapiHasUpdate ||
          _pluginUpdateCount != pluginUpdates ||
          _latestSmapiVersion != smapiLatest) {
        setState(() {
          _smapiUpdateAvailable = smapiHasUpdate;
          _latestSmapiVersion = smapiLatest;
          _pluginUpdateCount = pluginUpdates;
        });
      }
    } catch (_) {
      // Silent failure on offline / timeout — never disturb the user
    } finally {
      _silentChecking = false;
    }
  }

  void _onNativeEvent(NativeEvent ev) {
    if (!mounted) return;
    switch (ev.name) {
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
          _showToast('启动失败：${p.error}');
        }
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
    }
  }

  Future<void> _saveSettings(LauncherSettings updated) async {
    setState(() => _settings = updated);
    try {
      await NativeBridge.instance.call('saveSettings', updated.toJson());
    } catch (e) {
      _showToast('保存设置失败：$e');
    }
  }

  Future<void> _launchGame() async {
    if (_launching) return;
    setState(() {
      _launching = true;
      _progress = const LaunchProgress(message: '正在准备启动游戏...', percent: 5);
    });
    try {
      await NativeBridge.instance.call('launchGame');
    } catch (e) {
      if (mounted) {
        setState(() => _launching = false);
        _showToast('启动失败：$e');
      }
    }
  }

  void _handleRootBack() {
    // Priority 1: Cancel Mod multi-select mode if active
    if (_tabIndex == 0 && (_modsKey.currentState?.handleBack() ?? false)) {
      return;
    }
    // Priority 2: Return to Start tab (index 2) from any other root tab
    if (_tabIndex != 2) {
      NativeBridge.instance.haptic();
      setState(() => _tabIndex = 2);
      return;
    }
    // Priority 3: Double-back within 2s on Start tab to exit cleanly
    final now = DateTime.now();
    if (_lastBackAt == null || now.difference(_lastBackAt!) > const Duration(seconds: 2)) {
      _lastBackAt = now;
      NativeBridge.instance.haptic();
      _showToast('再按一次返回退出');
    } else {
      SystemNavigator.pop();
    }
  }

  void _showToast(String msg) {
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 114),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        duration: const Duration(seconds: 2),
      ),
    );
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
    NativeBridge.instance.call('syncSystemBars', {'isDark': isDark, 'background': hex});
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

    final isLiquid = _settings.navStyle != 'classic';
    final issueCount = _status?.issueModCount ?? 0;

    return LiquidStyleScope(
      isLiquid: isLiquid,
      child: MaterialApp(
        title: 'ReSDW Launcher',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messengerKey,
        theme: buildMd3Theme(scheme, isLiquid: isLiquid),
        home: !_bootstrapped
            ? const AmbientGlassBackdrop(
                child: Scaffold(
                  backgroundColor: Colors.transparent,
                  body: Center(child: CircularProgressIndicator()),
                ),
              )
            : !_settings.onboardingCompleted
                ? OnboardingPage(
                    key: const ValueKey('onboarding_wizard'),
                    status: _status,
                    settings: _settings,
                    onRefreshStatus: _refreshAll,
                    onSaveSettings: _saveSettings,
                    onComplete: () async {
                      await _saveSettings(_settings.copyWith(onboardingCompleted: true));
                    },
                  )
                : PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (didPop, _) {
                      if (!didPop) _handleRootBack();
                    },
                    child: _LauncherShell(
            tabIndex: _tabIndex,
            isLiquid: isLiquid,
            issueCount: issueCount,
            hasSmapiUpdates: _smapiUpdateAvailable || _pluginUpdateCount > 0,
            onTabSelected: (idx) {
              NativeBridge.instance.haptic();
              setState(() => _tabIndex = idx);
            },
            pages: [
              ModsPage(
                key: _modsKey,
                mods: _mods,
                initialFilter: _modFilter,
                onRefresh: _refreshAll,
                onToast: _showToast,
              ),
              SavesPage(
                saves: _saves,
                onRefresh: _refreshAll,
                onToast: _showToast,
              ),
              StartPage(
                status: _status,
                mods: _mods,
                launching: _launching,
                progress: _progress,
                onLaunch: _launchGame,
                onRefresh: _refreshAll,
                onNavigate: (tab, {modFilter}) {
                  setState(() {
                    if (modFilter != null) _modFilter = modFilter;
                    _tabIndex = tab;
                  });
                },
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
              ),
              SettingsPage(
                status: _status,
                settings: _settings,
                storage: _storage,
                backups: _backups,
                systemTheme: _systemTheme,
                onSaveSettings: _saveSettings,
                onRefresh: _refreshAll,
                onToast: _showToast,
              ),
            ],
          ),
        ),
      ),
    );
  }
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

class _LauncherShell extends StatelessWidget {
  final int tabIndex;
  final bool isLiquid;
  final int issueCount;
  final bool hasSmapiUpdates;
  final ValueChanged<int> onTabSelected;
  final List<Widget> pages;

  const _LauncherShell({
    required this.tabIndex,
    required this.isLiquid,
    required this.issueCount,
    required this.hasSmapiUpdates,
    required this.onTabSelected,
    required this.pages,
  });

  Widget _modIcon(IconData icon) {
    if (issueCount <= 0) return Icon(icon);
    return Badge.count(
      count: issueCount,
      maxCount: 99,
      child: Icon(icon),
    );
  }

  Widget _smapiIcon(IconData icon) {
    if (!hasSmapiUpdates) return Icon(icon);
    return Badge(
      smallSize: 7,
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sysBottom = MediaQuery.of(context).padding.bottom;
    final navBottom = adaptiveNavBottomMargin(sysBottom);

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: AmbientGlassBackdrop(
        forceLiquid: isLiquid,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _AnimatedTabStack(index: tabIndex, children: pages),
            // Zero-cost soft bottom edge vignette behind floating bar (replaces redundant 2nd full-screen GPU blur)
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
                        cs.surface.withValues(alpha: isDark ? 0.55 : 0.45),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !isLiquid
          ? _ClassicCapsuleBar(
              selectedIndex: tabIndex,
              issueCount: issueCount,
              hasSmapiUpdates: hasSmapiUpdates,
              bottomMargin: navBottom,
              onSelected: onTabSelected,
            )
          : Padding(
              padding: EdgeInsets.only(bottom: navBottom),
              child: GlassTabBar.bottom(
                tabs: [
                  GlassTab(
                    icon: _modIcon(Icons.extension_outlined),
                    activeIcon: _modIcon(Icons.extension_rounded),
                    label: 'Mod',
                  ),
                  const GlassTab(
                    icon: Icon(Icons.archive_outlined),
                    activeIcon: Icon(Icons.archive_rounded),
                    label: '存档',
                  ),
                  const GlassTab(
                    icon: Icon(Icons.play_arrow_outlined),
                    activeIcon: Icon(Icons.play_arrow_rounded),
                    label: '启动',
                  ),
                  GlassTab(
                    icon: _smapiIcon(Icons.memory_outlined),
                    activeIcon: _smapiIcon(Icons.memory_rounded),
                    label: 'SMAPI',
                  ),
                  const GlassTab(
                    icon: Icon(Icons.tune_outlined),
                    activeIcon: Icon(Icons.tune_rounded),
                    label: '设置',
                  ),
                ],
                selectedIndex: tabIndex,
                onTabSelected: onTabSelected,
                barHeight: 64,
                horizontalPadding: 14,
                verticalPadding: 0,
                iconSize: 22,
                labelFontSize: 11,
                selectedIconColor: cs.primary,
                unselectedIconColor: cs.onSurfaceVariant,
                selectedLabelColor: cs.primary,
                unselectedLabelColor: cs.onSurfaceVariant,
                indicatorColor: cs.primaryContainer.withValues(alpha: isDark ? 0.58 : 0.74),
              ),
            ),
    );
  }
}

/// Smooth 120Hz entrance transition on tab switch while IndexedStack keeps
/// every tab's scroll state alive and 100% offstages inactive glass surfaces.
class _AnimatedTabStack extends StatelessWidget {
  final int index;
  final List<Widget> children;

  const _AnimatedTabStack({required this.index, required this.children});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(index),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: 0.45 + 0.55 * t,
          child: Transform.scale(
            scale: 0.985 + 0.015 * t,
            child: child,
          ),
        );
      },
      child: IndexedStack(
        index: index,
        children: children,
      ),
    );
  }
}

class _ClassicCapsuleBar extends StatelessWidget {
  final int selectedIndex;
  final int issueCount;
  final bool hasSmapiUpdates;
  final double bottomMargin;
  final ValueChanged<int> onSelected;

  const _ClassicCapsuleBar({
    required this.selectedIndex,
    required this.issueCount,
    required this.hasSmapiUpdates,
    required this.bottomMargin,
    required this.onSelected,
  });

  static const _items = [
    (Icons.extension_outlined, Icons.extension_rounded, 'Mod'),
    (Icons.archive_outlined, Icons.archive_rounded, '存档'),
    (Icons.play_arrow_outlined, Icons.play_arrow_rounded, '启动'),
    (Icons.memory_outlined, Icons.memory_rounded, 'SMAPI'),
    (Icons.tune_outlined, Icons.tune_rounded, '设置'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh.withValues(alpha: 0.84),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / _items.length;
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
                        for (var i = 0; i < _items.length; i++)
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
                                              i == selectedIndex ? _items[i].$2 : _items[i].$1,
                                              size: 21,
                                              color: i == selectedIndex
                                                  ? cs.onPrimaryContainer
                                                  : cs.onSurfaceVariant,
                                            ),
                                          )
                                        : i == 3 && hasSmapiUpdates
                                            ? Badge(
                                                smallSize: 7,
                                                child: Icon(
                                                  i == selectedIndex ? _items[i].$2 : _items[i].$1,
                                                  size: 21,
                                                  color: i == selectedIndex
                                                      ? cs.onPrimaryContainer
                                                      : cs.onSurfaceVariant,
                                                ),
                                              )
                                            : Icon(
                                                i == selectedIndex ? _items[i].$2 : _items[i].$1,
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
                                    child: Text(_items[i].$3),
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
      ),
    );
  }
}
