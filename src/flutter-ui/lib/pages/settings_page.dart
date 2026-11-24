import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../widgets/md3_components.dart';
import 'onboarding_page.dart';

class SettingsPage extends StatelessWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final StorageInfo? storage;
  final List<BackupListItem> backups;
  final SystemThemeData? systemTheme;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const SettingsPage({
    super.key,
    required this.status,
    required this.settings,
    required this.storage,
    required this.backups,
    required this.systemTheme,
    required this.onSaveSettings,
    required this.onRefresh,
    required this.onToast,
  });

  String get _themeName {
    switch (settings.theme) {
      case 'bay':
        return '蔚蓝海湾';
      case 'lava':
        return '熔岩晚霞';
      default:
        return systemTheme?.supported == true ? '跟随壁纸配色' : '晨光鼠尾草';
    }
  }

  String get _darkModeName {
    switch (settings.darkMode) {
      case 'light':
        return '浅色';
      case 'dark':
        return '深色';
      default:
        return '跟随系统';
    }
  }

  String get _mirrorName {
    switch (settings.downloadMirror) {
      case 'cnb':
        return '国内直连 (CNB)';
      case 'r2':
        return '官方加速 (R2)';
      case 'github':
        return 'GitHub 官方';
      default:
        return '自动选择（推荐）';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final navLabel = settings.navStyle == 'classic' ? '简洁纯色' : '液态玻璃';
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(20, topPad + headerContentHeight + 6, 20, bottomPad + 44),
          children: [
            _SettingsHubTile(
              icon: Icons.palette_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: '外观与主题',
              subtitle: '$_darkModeName · $_themeName · $navLabel',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AppearanceSubPage(
                      initialSettings: settings,
                      systemTheme: systemTheme,
                      onSaveSettings: onSaveSettings,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            _SettingsHubTile(
              icon: Icons.backup_outlined,
              iconBg: cs.tertiaryContainer,
              iconFg: cs.onTertiaryContainer,
              title: '备份管理',
              subtitle: backups.isEmpty
                  ? '暂无备份 · 统一管理模组与存档备份'
                  : '共 ${backups.length} 份备份 · 支持随时恢复或删除',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _BackupsSubPage(
                      initialBackups: backups,
                      onRefresh: onRefresh,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            _SettingsHubTile(
              icon: Icons.cloud_download_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: '下载线路与测速',
              subtitle: '当前：$_mirrorName · 支持 CNB / R2 / GitHub 切换',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _MirrorSubPage(
                      initialSettings: settings,
                      onSaveSettings: onSaveSettings,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            _SettingsHubTile(
              icon: Icons.folder_outlined,
              iconBg: cs.secondaryContainer,
              iconFg: cs.onSecondaryContainer,
              title: '存储与清理',
              subtitle: '查看占用空间、清理缓存或修复游戏文件',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _StorageSubPage(
                      initialStorage: storage,
                      onRefresh: onRefresh,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            _SettingsHubTile(
              icon: Icons.info_outline_rounded,
              iconBg: cs.surfaceContainerHighest,
              iconFg: cs.onSurface,
              title: '关于软件',
              subtitle:
                  '${(status?.launcherVersion ?? '').isNotEmpty ? '版本 v${status!.launcherVersion} · ' : ''}新手引导与鸣谢',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AboutSubPage(
                      status: status,
                      settings: settings,
                      onRefresh: onRefresh,
                      onSaveSettings: onSaveSettings,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: const PinnedBlurHeader(
            enableGpuBlur: false,
            child: ScreenHeader(
              title: '设置',
              subtitle: '界面外观、备份管理、空间清理与关于',
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsHubTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconFg, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _AppearanceSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final SystemThemeData? systemTheme;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _AppearanceSubPage({
    required this.initialSettings,
    required this.systemTheme,
    required this.onSaveSettings,
  });

  @override
  State<_AppearanceSubPage> createState() => _AppearanceSubPageState();
}

class _AppearanceSubPageState extends State<_AppearanceSubPage> {
  late LauncherSettings _s;

  @override
  void initState() {
    super.initState();
    _s = widget.initialSettings;
  }

  Future<void> _update(LauncherSettings next) async {
    NativeBridge.instance.haptic();
    setState(() => _s = next);
    await widget.onSaveSettings(next);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dynamicSupported = widget.systemTheme?.supported == true;
    final md3Preview = resolveColorScheme(
      theme: 'md3',
      brightness: isDark ? Brightness.dark : Brightness.light,
      sys: widget.systemTheme,
    );
    final bayPreview = isDark ? bayDark : bayLight;
    final lavaPreview = isDark ? lavaDark : lavaLight;

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('外观与主题', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Text('深浅色模式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'system', label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_rounded, size: 17)),
                ButtonSegment(value: 'light', label: Text('浅色'), icon: Icon(Icons.light_mode_outlined, size: 17)),
                ButtonSegment(value: 'dark', label: Text('深色'), icon: Icon(Icons.dark_mode_outlined, size: 17)),
              ],
              selected: {_s.darkMode},
              onSelectionChanged: (set) => _update(_s.copyWith(darkMode: set.first)),
            ),
            const SizedBox(height: 22),

            Text('主题配色', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            _PaletteCard(
              title: dynamicSupported ? '跟随壁纸配色' : '晨光鼠尾草',
              subtitle: dynamicSupported ? '自动提取手机壁纸颜色，与系统融为一体' : '柔和清新的田园暖灰绿',
              selected: _s.theme == 'md3',
              swatches: [md3Preview.primary, md3Preview.primaryContainer, md3Preview.tertiary],
              onTap: () => _update(_s.copyWith(theme: 'md3')),
            ),
            const SizedBox(height: 10),
            _PaletteCard(
              title: '蔚蓝海湾',
              subtitle: '清透舒爽的海蓝色主题',
              selected: _s.theme == 'bay',
              swatches: [bayPreview.primary, bayPreview.primaryContainer, bayPreview.tertiary],
              onTap: () => _update(_s.copyWith(theme: 'bay')),
            ),
            const SizedBox(height: 10),
            _PaletteCard(
              title: '熔岩晚霞',
              subtitle: '温暖明快的落日橙红主题',
              selected: _s.theme == 'lava',
              swatches: [lavaPreview.primary, lavaPreview.primaryContainer, lavaPreview.tertiary],
              onTap: () => _update(_s.copyWith(theme: 'lava')),
            ),
            const SizedBox(height: 22),

            Text('界面风格', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            _NavStyleCard(
              icon: Icons.water_drop_outlined,
              title: '液态玻璃',
              subtitle: '柔和光晕背景搭配通透玻璃卡片与浮动导航栏',
              selected: _s.navStyle != 'classic',
              onTap: () => _update(_s.copyWith(navStyle: 'liquid')),
            ),
            const SizedBox(height: 10),
            _NavStyleCard(
              icon: Icons.blur_on_rounded,
              title: '简洁纯色',
              subtitle: '清爽利落的纯色卡片与轻量悬浮导航栏',
              selected: _s.navStyle == 'classic',
              onTap: () => _update(_s.copyWith(navStyle: 'classic')),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final List<Color> swatches;
  final VoidCallback onTap;

  const _PaletteCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.swatches,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: selected ? cs.primary : null,
      borderWidth: selected ? 2.0 : 1.0,
      onTap: onTap,
      child: Row(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in swatches)
                Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4), width: 0.8),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
        ],
      ),
    );
  }
}

class _NavStyleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _NavStyleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: selected ? cs.primary : null,
      borderWidth: selected ? 2.0 : 1.0,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: selected ? cs.primary : cs.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
        ],
      ),
    );
  }
}

class _MirrorSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final void Function(String msg) onToast;

  const _MirrorSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
    required this.onToast,
  });

  @override
  State<_MirrorSubPage> createState() => _MirrorSubPageState();
}

class _MirrorSubPageState extends State<_MirrorSubPage> {
  late String _mirror;
  bool _testing = false;
  Map<String, int> _latencies = {};

  static const _options = [
    ('auto', '自动选择（推荐）', '优先国内 CNB，失败自动切至 R2 或 GitHub'),
    ('cnb', '国内直连 (CNB)', '中国大陆服务器，延迟最低、下载极快'),
    ('r2', '官方加速 (R2)', '自有域名 Cloudflare R2，海内外均稳定'),
    ('github', 'GitHub 官方', '官方原始仓库，适合海外或代理环境'),
  ];

  @override
  void initState() {
    super.initState();
    _mirror = widget.initialSettings.downloadMirror;
  }

  Future<void> _select(String id) async {
    NativeBridge.instance.haptic();
    setState(() => _mirror = id);
    await widget.onSaveSettings(widget.initialSettings.copyWith(downloadMirror: id));
  }

  Future<void> _testAll() async {
    if (_testing) return;
    setState(() => _testing = true);
    NativeBridge.instance.haptic();
    try {
      final raw = await NativeBridge.instance.call('testDownloadMirrors');
      if (raw is List && mounted) {
        final next = <String, int>{};
        for (final item in raw.whereType<Map>()) {
          final id = (item['id'] ?? '').toString();
          final ok = item['ok'] == true;
          final ms = (item['latencyMs'] as num?)?.toInt() ?? -1;
          next[id] = ok ? ms : -1;
        }
        setState(() => _latencies = next);
      }
    } catch (e) {
      widget.onToast('测速失败：$e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('下载线路与测速', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            TextButton.icon(
              onPressed: _testing ? null : _testAll,
              icon: _testing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.speed_rounded, size: 18),
              label: Text(_testing ? '测速中' : '一键测速'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            for (final opt in _options) ...[
              GlassSurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                borderColor: _mirror == opt.$1 ? cs.primary : null,
                borderWidth: _mirror == opt.$1 ? 2.0 : 1.0,
                onTap: () => _select(opt.$1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(opt.$2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(opt.$3, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    if (_latencies.containsKey(opt.$1)) ...[
                      const SizedBox(width: 8),
                      Text(
                        _latencies[opt.$1]! >= 0 ? '${_latencies[opt.$1]} ms' : '超时',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: _latencies[opt.$1]! >= 0 ? cs.primary : cs.error,
                        ),
                      ),
                    ],
                    if (_mirror == opt.$1) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _StorageSubPage extends StatefulWidget {
  final StorageInfo? initialStorage;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _StorageSubPage({
    required this.initialStorage,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_StorageSubPage> createState() => _StorageSubPageState();
}

class _StorageSubPageState extends State<_StorageSubPage> {
  StorageInfo? _storage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _storage = widget.initialStorage;
    _reloadStorage();
  }

  Future<void> _reloadStorage() async {
    try {
      final raw = await NativeBridge.instance.call('getStorageInfo');
      if (raw is Map && mounted) {
        setState(() => _storage = StorageInfo.fromJson(Map<String, dynamic>.from(raw)));
      }
    } catch (_) {}
  }

  String _fmtBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _clearCache() async {
    setState(() => _busy = true);
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('clearCache');
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast('已清理临时缓存');
    } catch (e) {
      widget.onToast('清理失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetClone() async {
    setState(() => _busy = true);
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('resetCloneState');
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast('已重置完成，下次启动游戏会自动重新准备文件');
    } catch (e) {
      widget.onToast('操作失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _storage;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('存储与清理', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            GlassSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('应用空间占用', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  InfoLine(label: '游戏运行文件', value: _fmtBytes(s?.assembliesBytes ?? 0)),
                  InfoLine(label: '游戏画面与音效', value: _fmtBytes(s?.assetsBytes ?? 0)),
                  InfoLine(label: '已装模组', value: _fmtBytes(s?.modsBytes ?? 0)),
                  InfoLine(label: '兼容补丁', value: _fmtBytes(s?.modFixesBytes ?? 0)),
                  InfoLine(label: '游戏存档', value: _fmtBytes(s?.savesBytes ?? 0)),
                  InfoLine(label: '备份文件', value: _fmtBytes(s?.backupsBytes ?? 0)),
                  InfoLine(label: '临时缓存', value: _fmtBytes(s?.cacheBytes ?? 0)),
                  const Divider(height: 18),
                  InfoLine(label: '存放位置', value: s?.activeDataRoot ?? '-', mono: true),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : _clearCache,
                    icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                    label: const Text('清理缓存'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _resetClone,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('重装游戏文件'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutSubPage extends StatelessWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final Future<void> Function() onRefresh;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _AboutSubPage({
    required this.status,
    required this.settings,
    required this.onRefresh,
    required this.onSaveSettings,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('关于软件', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            GlassSurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(Icons.grass_rounded, size: 36, color: cs.primary),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ReSDW Launcher',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '星露谷物语安卓模组启动器${(status?.launcherVersion ?? '').isNotEmpty ? ' · v${status!.launcherVersion}' : ''}',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 8),
                  InfoLine(
                    label: '软件版本',
                    value: (status?.launcherVersion ?? '').isNotEmpty ? 'v${status!.launcherVersion}' : '-',
                  ),
                  InfoLine(
                    label: 'SMAPI 版本',
                    value: (status?.smapiVersion ?? '').isNotEmpty ? 'v${status!.smapiVersion}' : '待准备',
                  ),
                  InfoLine(
                    label: '支持游戏',
                    value: (status?.minSupportedGameVersion ?? '').isNotEmpty
                        ? '《星露谷物语》${status!.minSupportedGameVersion}+ 正版'
                        : '《星露谷物语》正版',
                  ),
                  const InfoLine(label: '使用权限', value: '免 Root · 免 Shizuku · 免额外授权'),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        NativeBridge.instance.haptic();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (ctx) => OnboardingPage(
                              status: status,
                              settings: settings,
                              onRefreshStatus: onRefresh,
                              onSaveSettings: onSaveSettings,
                              isReplay: true,
                              onComplete: () async {
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.explore_outlined, size: 18),
                      label: const Text('重新查看新手引导'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('鸣谢', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                    '• Pathoschild SMAPI 与安卓移植社区\n'
                    '• SMAPI-Android 与 SDWModFixes 兼容补丁\n'
                    '• Flutter、.NET 与 Rust 开源生态',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.6),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupsSubPage extends StatefulWidget {
  final List<BackupListItem> initialBackups;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _BackupsSubPage({
    required this.initialBackups,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_BackupsSubPage> createState() => _BackupsSubPageState();
}

class _BackupsSubPageState extends State<_BackupsSubPage> {
  late List<BackupListItem> _backups;
  String _typeFilter = 'all'; // all | save | mod
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _backups = List.of(widget.initialBackups);
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _reload() async {
    try {
      final raw = await NativeBridge.instance.call('listBackups');
      if (raw is List && mounted) {
        setState(() {
          _backups = raw
              .whereType<Map>()
              .map((e) => BackupListItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      }
      await widget.onRefresh();
    } catch (_) {}
  }

  Future<void> _restore(BackupListItem bk) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复备份'),
        content: Text('将把「${bk.name}」（${bk.type == 'mod' ? '模组' : '存档'}）恢复到当前列表中，是否继续？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('立即恢复')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('restoreBackup', {
        'fileName': bk.fileName,
        'type': bk.type,
      });
      final n = res is Map ? (res['restoredCount'] ?? 1) : 1;
      widget.onToast('已恢复 $n 项内容');
      await _reload();
    } catch (e) {
      widget.onToast('恢复失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(BackupListItem bk) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除备份'),
        content: Text('将永久删除备份「${bk.name}」(${_fmtSize(bk.sizeBytes)})，删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('永久删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteBackup', {'fileName': bk.fileName});
      widget.onToast('已删除备份 ${bk.name}');
      await _reload();
    } catch (e) {
      widget.onToast('删除失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final saveCount = _backups.where((b) => b.type != 'mod').length;
    final modCount = _backups.where((b) => b.type == 'mod').length;
    final filtered = _backups.where((b) {
      if (_typeFilter == 'save') return b.type != 'mod';
      if (_typeFilter == 'mod') return b.type == 'mod';
      return true;
    }).toList();

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('备份管理', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final chip in [
                      ('all', '全部 (${_backups.length})'),
                      ('save', '存档 ($saveCount)'),
                      ('mod', '模组 ($modCount)'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(chip.$2),
                          selected: _typeFilter == chip.$1,
                          onSelected: (_) {
                            NativeBridge.instance.haptic();
                            setState(() => _typeFilter = chip.$1);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const EmptyStateCard(
                  icon: Icons.backup_outlined,
                  title: '还没有备份记录',
                  subtitle: '在「Mod 管理」或「存档管理」里点击备份后，文件都会保存在这里，随时可以恢复。',
                )
              else
                for (final bk in filtered) ...[
                  GlassSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: bk.type == 'mod'
                                    ? cs.tertiaryContainer
                                    : cs.primaryContainer,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                bk.type == 'mod' ? '模组' : '存档',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: bk.type == 'mod'
                                      ? cs.onTertiaryContainer
                                      : cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bk.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_fmtSize(bk.sizeBytes)}${bk.gameVersion.isNotEmpty ? ' · v${bk.gameVersion}' : ''} · ${bk.fileName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _busy ? null : () => _restore(bk),
                                icon: const Icon(Icons.restore_rounded, size: 17),
                                label: const Text('恢复'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _delete(bk),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cs.error,
                                side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, size: 17),
                              label: const Text('删除'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
