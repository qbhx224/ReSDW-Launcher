part of '../settings_page.dart';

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
      final loaded = await LauncherApi.instance.system.getStorageInfo();
      if (loaded != null && mounted) {
        setState(() => _storage = loaded);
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.clearCache();
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast('已清理临时缓存与旧重编译缓存，下次进游戏会自动重建');
    } catch (e) {
      widget.onToast('清理失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetClone() async {
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.resetCloneState();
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
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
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
                  InfoLine(label: '兼容性补丁', value: _fmtBytes(s?.modFixesBytes ?? 0)),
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
                    label: const Text('修复游戏文件'),
                  ),
                ),
              ],
            ),
          ],
          ),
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
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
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
                    value: (status?.smapiVersion ?? '').isNotEmpty
                        ? 'v${status!.smapiVersion}'
                        : (status?.smapiInstalled == true ? '已安装' : '未安装'),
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
                        LauncherApi.instance.haptic();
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
                    '• SMAPI-Android 与 SDWModFixes 兼容性补丁\n'
                    '• Flutter、.NET 与 Rust 开源生态',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.6),
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

