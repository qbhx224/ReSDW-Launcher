import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../widgets/md3_components.dart';

class SettingsPage extends StatelessWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final StorageInfo? storage;
  final SystemThemeData? systemTheme;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final VoidCallback onRefresh;
  final void Function(String msg) onToast;

  const SettingsPage({
    super.key,
    required this.status,
    required this.settings,
    required this.storage,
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
        return systemTheme?.supported == true ? 'Material You 动态取色' : '晨光鼠尾草';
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final navLabel = settings.navStyle == 'classic' ? '经典毛玻璃' : '液态玻璃';

    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        MediaQuery.of(context).padding.bottom + 116,
      ),
      children: [
        ScreenHeader(
          title: '设置',
          subtitle: '外观主题、数据存储与版本信息',
          onRefresh: onRefresh,
        ),
        const SizedBox(height: 16),

        _SettingsHubTile(
          icon: Icons.palette_outlined,
          iconBg: cs.primaryContainer,
          iconFg: cs.onPrimaryContainer,
          title: '外观与导航栏',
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
          icon: Icons.folder_outlined,
          iconBg: cs.secondaryContainer,
          iconFg: cs.onSecondaryContainer,
          title: '存储空间与数据目录',
          subtitle: storage?.storageMode == 'shared'
              ? '共享模式 (/sdcard/ReSDW)'
              : 'App 私有目录 (免额外存储权限)',
          onTap: () {
            NativeBridge.instance.haptic();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _StorageSubPage(
                  initialSettings: settings,
                  initialStorage: storage,
                  onSaveSettings: onSaveSettings,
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
          iconBg: cs.tertiaryContainer,
          iconFg: cs.onTertiaryContainer,
          title: '关于 ReSDW Launcher',
          subtitle: 'v${status?.launcherVersion ?? '0.2.0'} · Flutter Impeller + .NET 9 + Rust',
          onTap: () {
            NativeBridge.instance.haptic();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _AboutSubPage(status: status),
              ),
            );
          },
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
        ),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('外观与导航栏', style: TextStyle(fontWeight: FontWeight.w700)),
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

          Text('Material 3 配色方案', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          _PaletteCard(
            title: dynamicSupported ? 'Material You 动态取色' : '晨光鼠尾草 (MD3)',
            subtitle: dynamicSupported ? '自动跟随 Android 12+ 系统壁纸莫奈色板' : '低饱和暖灰绿，贴合星露谷田园氛围',
            selected: _s.theme == 'md3',
            swatches: [md3Preview.primary, md3Preview.primaryContainer, md3Preview.tertiary],
            onTap: () => _update(_s.copyWith(theme: 'md3')),
          ),
          const SizedBox(height: 10),
          _PaletteCard(
            title: '蔚蓝海湾',
            subtitle: '清透海蓝主色配冷灰表面层级',
            selected: _s.theme == 'bay',
            swatches: [bayPreview.primary, bayPreview.primaryContainer, bayPreview.tertiary],
            onTap: () => _update(_s.copyWith(theme: 'bay')),
          ),
          const SizedBox(height: 10),
          _PaletteCard(
            title: '熔岩晚霞',
            subtitle: '赤陶橙红主色配暖白/炭棕背景',
            selected: _s.theme == 'lava',
            swatches: [lavaPreview.primary, lavaPreview.primaryContainer, lavaPreview.tertiary],
            onTap: () => _update(_s.copyWith(theme: 'lava')),
          ),
          const SizedBox(height: 22),

          Text('底部悬浮导航栏材质', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          _NavStyleCard(
            icon: Icons.water_drop_outlined,
            title: '液态玻璃 (Liquid Glass)',
            subtitle: 'Impeller GPU 实时光学折射、菲涅尔高光与果冻拖拽物理',
            selected: _s.navStyle != 'classic',
            onTap: () => _update(_s.copyWith(navStyle: 'liquid')),
          ),
          const SizedBox(height: 10),
          _NavStyleCard(
            icon: Icons.blur_on_rounded,
            title: '经典悬浮毛玻璃',
            subtitle: '轻量 BackdropFilter 磨砂胶囊与 Material 3 滑块',
            selected: _s.navStyle == 'classic',
            onTap: () => _update(_s.copyWith(navStyle: 'classic')),
          ),
        ],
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
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.4),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
        ),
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
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.4),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
        ),
      ),
    );
  }
}

class _StorageSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final StorageInfo? initialStorage;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final VoidCallback onRefresh;
  final void Function(String msg) onToast;

  const _StorageSubPage({
    required this.initialSettings,
    required this.initialStorage,
    required this.onSaveSettings,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_StorageSubPage> createState() => _StorageSubPageState();
}

class _StorageSubPageState extends State<_StorageSubPage> {
  late LauncherSettings _s;
  StorageInfo? _storage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _s = widget.initialSettings;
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

  Future<void> _toggleShared(bool val) async {
    NativeBridge.instance.haptic();
    if (val && _storage?.hasAllFilesAccess != true) {
      await NativeBridge.instance.call('requestAllFilesPermission');
      widget.onToast('请授予“所有文件访问权限”后再切换共享目录');
      return;
    }
    final next = _s.copyWith(useSharedStorage: val);
    setState(() => _s = next);
    await widget.onSaveSettings(next);
    await _reloadStorage();
    widget.onRefresh();
    widget.onToast(val ? '已切换至共享目录 /sdcard/ReSDW/' : '已切换回 App 私有目录');
  }

  Future<void> _clearCache() async {
    setState(() => _busy = true);
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('clearCache');
      await _reloadStorage();
      widget.onRefresh();
      widget.onToast('已清理临时缓存与解压暂存区');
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
      widget.onRefresh();
      widget.onToast('已重置游戏克隆状态，下次启动将自动重新提取');
    } catch (e) {
      widget.onToast('操作失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _storage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('存储空间与数据目录', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(onPressed: _reloadStorage, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('使用共享目录 (/sdcard/ReSDW/)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('开启后可直接用第三方文件管理器访问 Mods、存档与日志'),
                  value: _s.useSharedStorage,
                  onChanged: _toggleShared,
                ),
                if (s != null && !s.hasAllFilesAccess) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () async {
                          NativeBridge.instance.haptic();
                          await NativeBridge.instance.call('requestAllFilesPermission');
                        },
                        icon: const Icon(Icons.security_rounded, size: 18),
                        label: const Text('申请所有文件访问权限'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('目录空间占用', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  InfoLine(label: '游戏程序集 (Assemblies)', value: _fmtBytes(s?.assembliesBytes ?? 0)),
                  InfoLine(label: '游戏资源 (Content)', value: _fmtBytes(s?.assetsBytes ?? 0)),
                  InfoLine(label: 'Mods 模组', value: _fmtBytes(s?.modsBytes ?? 0)),
                  InfoLine(label: 'SDWModFixes 插件', value: _fmtBytes(s?.modFixesBytes ?? 0)),
                  InfoLine(label: '游戏存档 (Saves)', value: _fmtBytes(s?.savesBytes ?? 0)),
                  InfoLine(label: '归档备份 (Backups)', value: _fmtBytes(s?.backupsBytes ?? 0)),
                  InfoLine(label: '临时缓存 (Cache)', value: _fmtBytes(s?.cacheBytes ?? 0)),
                  const Divider(height: 18),
                  InfoLine(label: '活跃数据根目录', value: s?.activeDataRoot ?? '-', mono: true),
                ],
              ),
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
                  label: const Text('重置克隆'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AboutSubPage extends StatelessWidget {
  final GameStatus? status;

  const _AboutSubPage({required this.status});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('关于 ReSDW Launcher', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Card(
            child: Padding(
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
                    'v${status?.launcherVersion ?? '0.2.0'} · Flutter Liquid Glass Edition',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 8),
                  const InfoLine(label: '界面渲染引擎', value: 'Flutter Impeller + Liquid Glass'),
                  const InfoLine(label: '宿主与游戏运行时', value: '.NET 9 for Android (:game 隔离)'),
                  InfoLine(label: 'SMAPI 核心', value: 'SMAPI-Android v${status?.smapiVersion ?? '4.5.2.0'}'),
                  InfoLine(label: '原生核心加速', value: status?.rustCoreVersion ?? 'resdw_core/0.2.0', mono: true),
                  const InfoLine(label: '16 KB 页对齐', value: 'ARM64 ELF 0x4000 (Android 15+)'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('开源致谢', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                    '• SMAPI (Pathoschild) & SMAPI-Android / SDWModFixes\n'
                    '• Flutter Engine & liquid_glass_widgets (Impeller Shaders)\n'
                    '• .NET 9 for Android / MonoMod / Lib.Harmony\n'
                    '• Rust zip / miniz_oxide / walkdir / serde',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.6),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
