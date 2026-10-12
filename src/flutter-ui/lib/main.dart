import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'bridge/native_bridge.dart';
import 'models/models.dart';
import 'pages/mods_page.dart';
import 'pages/saves_page.dart';
import 'pages/settings_page.dart';
import 'pages/smapi_page.dart';
import 'pages/start_page.dart';
import 'theme/palettes.dart';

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
  LaunchProgress? _progress;
  String? _lastSyncedBarKey;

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
      final results = await Future.wait([
        NativeBridge.instance.call('getStatus'),
        NativeBridge.instance.call('getMods'),
        NativeBridge.instance.call('getModFixes'),
        NativeBridge.instance.call('getSaves'),
        NativeBridge.instance.call('listBackups'),
        NativeBridge.instance.call('getStorageInfo'),
        NativeBridge.instance.call('getDiagnostics'),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is Map) {
          _status = GameStatus.fromJson(Map<String, dynamic>.from(results[0] as Map));
        }
        if (results[1] is Map && (results[1] as Map)['mods'] is List) {
          _mods = ((results[1] as Map)['mods'] as List)
              .whereType<Map>()
              .map((e) => ModItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (results[2] is List) {
          _modFixes = (results[2] as List)
              .whereType<Map>()
              .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (results[3] is List) {
          _saves = (results[3] as List)
              .whereType<Map>()
              .map((e) => SaveItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (results[4] is List) {
          _backups = (results[4] as List)
              .whereType<Map>()
              .map((e) => BackupListItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (results[5] is Map) {
          _storage = StorageInfo.fromJson(Map<String, dynamic>.from(results[5] as Map));
        }
        if (results[6] is Map) {
          _diag = DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(results[6] as Map));
        }
      });
    } catch (e) {
      _showToast('刷新状态失败：$e');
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
      _progress = const LaunchProgress(message: '正在准备启动环境...', percent: 5);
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

  void _showToast(String msg) {
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 98),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 3),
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

    final issueCount = _mods.where((m) => m.hasIssue).length;

    return MaterialApp(
      title: 'ReSDW Launcher',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: buildMd3Theme(scheme),
      home: _LauncherShell(
        tabIndex: _tabIndex,
        navStyle: _settings.navStyle,
        issueCount: issueCount,
        onTabSelected: (idx) {
          NativeBridge.instance.haptic();
          setState(() => _tabIndex = idx);
        },
        pages: [
          ModsPage(
            mods: _mods,
            initialFilter: _modFilter,
            onRefresh: _refreshAll,
            onToast: _showToast,
          ),
          SavesPage(
            saves: _saves,
            backups: _backups,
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
            onRefresh: _refreshAll,
            onSaveSettings: _saveSettings,
            onToast: _showToast,
          ),
          SettingsPage(
            status: _status,
            settings: _settings,
            storage: _storage,
            systemTheme: _systemTheme,
            onSaveSettings: _saveSettings,
            onRefresh: _refreshAll,
            onToast: _showToast,
          ),
        ],
      ),
    );
  }
}

class _LauncherShell extends StatelessWidget {
  final int tabIndex;
  final String navStyle;
  final int issueCount;
  final ValueChanged<int> onTabSelected;
  final List<Widget> pages;

  const _LauncherShell({
    required this.tabIndex,
    required this.navStyle,
    required this.issueCount,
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: tabIndex,
        children: pages,
      ),
      bottomNavigationBar: navStyle == 'classic'
          ? _ClassicCapsuleBar(
              selectedIndex: tabIndex,
              issueCount: issueCount,
              onSelected: onTabSelected,
            )
          : GlassTabBar.bottom(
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
                const GlassTab(
                  icon: Icon(Icons.memory_outlined),
                  activeIcon: Icon(Icons.memory_rounded),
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
              verticalPadding: 10,
              iconSize: 22,
              labelFontSize: 11,
              selectedIconColor: cs.primary,
              unselectedIconColor: cs.onSurfaceVariant,
              selectedLabelColor: cs.primary,
              unselectedLabelColor: cs.onSurfaceVariant,
              indicatorColor: cs.primaryContainer.withValues(alpha: isDark ? 0.55 : 0.72),
            ),
    );
  }
}

class _ClassicCapsuleBar extends StatelessWidget {
  final int selectedIndex;
  final int issueCount;
  final ValueChanged<int> onSelected;

  const _ClassicCapsuleBar({
    required this.selectedIndex,
    required this.issueCount,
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
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 12),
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
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(26),
                      onTap: () => onSelected(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: i == selectedIndex ? cs.primaryContainer : Colors.transparent,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            i == 0 && issueCount > 0
                                ? Badge.count(
                                    count: issueCount,
                                    maxCount: 99,
                                    child: Icon(
                                      i == selectedIndex ? _items[i].$2 : _items[i].$1,
                                      size: 21,
                                      color: i == selectedIndex ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                                    ),
                                  )
                                : Icon(
                                    i == selectedIndex ? _items[i].$2 : _items[i].$1,
                                    size: 21,
                                    color: i == selectedIndex ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                                  ),
                            const SizedBox(height: 2),
                            Text(
                              _items[i].$3,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w500,
                                color: i == selectedIndex ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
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
