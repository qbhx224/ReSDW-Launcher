part of '../smapi_page.dart';

class _ModFixesSubPage extends StatefulWidget {
  final List<ModFixPlugin> initialFixes;
  final int initialPluginUpdateCount;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _ModFixesSubPage({
    required this.initialFixes,
    this.initialPluginUpdateCount = 0,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_ModFixesSubPage> createState() => _ModFixesSubPageState();
}

class _ModFixesSubPageState extends State<_ModFixesSubPage> {
  late List<ModFixPlugin> _fixes;
  StreamSubscription<NativeEvent>? _eventSub;

  int _tab = 0; // 0 = 已安装, 1 = 在线下载中心
  OnlineRegistryData? _registry;
  bool _loadingOnline = false;
  bool _checkingUpdates = false;
  String? _onlineError;
  final Map<String, int> _downloadingPct = {};
  final Set<String> _expandedInstalled = {};
  final Set<String> _expandedOnline = {};
  bool _batchInstalling = false;

  @override
  void initState() {
    super.initState();
    _fixes = List.of(widget.initialFixes);
    _eventSub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'refresh') {
        _reload(syncParent: false);
      } else if (ev.name == 'downloadProgress') {
        final targetId = (ev.payload['targetId'] ?? '').toString();
        final pct = (ev.payload['percent'] as num?)?.toInt() ?? 0;
        final done = ev.payload['done'] == true;
        if (targetId.isNotEmpty && targetId != 'smapi') {
          setState(() {
            if (done) {
              _downloadingPct.remove(targetId);
            } else {
              _downloadingPct[targetId] = pct;
            }
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _reload({bool syncParent = true}) async {
    final loaded = await LauncherApi.instance.smapi.getModFixes();
    if (mounted) {
      setState(() => _fixes = loaded);
    }
    if (_registry != null) {
      _loadOnlineRegistry(force: false);
    }
    if (syncParent) await widget.onRefresh();
  }

  Future<void> _loadOnlineRegistry({bool force = false, bool refreshLocal = false}) async {
    setState(() {
      _loadingOnline = true;
      _onlineError = null;
    });
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: force);
      if (reg != null && mounted) {
        setState(() => _registry = reg);
      }
      if (refreshLocal) {
        final local = await LauncherApi.instance.smapi.getModFixes();
        if (mounted) {
          setState(() => _fixes = local);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _onlineError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingOnline = false);
    }
  }

  Future<void> _installOnlinePlugin(OnlinePluginItem item) async {
    if (_downloadingPct.containsKey(item.id)) return;
    LauncherApi.instance.haptic('confirm');

    // If plugin is already installed, verify latest cloud version before downloading
    if (item.installed) {
      try {
        final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
        if (reg != null && mounted) {
          setState(() => _registry = reg);
          final latest = reg.plugins.where((p) => p.id.toLowerCase() == item.id.toLowerCase()).firstOrNull;
          if (latest != null && latest.status == 'up_to_date') {
            widget.onToast('「${item.name}」已是最新版 (v${latest.version})');
            return;
          }
        }
      } catch (_) {}
    }

    setState(() => _downloadingPct[item.id] = 5);
    try {
      await LauncherApi.instance.smapi.installOnlineModFix(item.id);
      widget.onToast(item.status == 'update_available' ? '已更新「${item.name}」' : '已安装「${item.name}」');
      await _reload();
      await _loadOnlineRegistry(force: false);
    } catch (e) {
      widget.onToast('下载「${item.name}」失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _downloadingPct.remove(item.id));
    }
  }

  Future<void> _checkPluginUpdates() async {
    if (_checkingUpdates || _batchInstalling) return;
    LauncherApi.instance.haptic();
    setState(() => _checkingUpdates = true);
    OnlineRegistryData? reg;
    try {
      final fetched = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      if (fetched != null && mounted) {
        reg = fetched;
        setState(() => _registry = reg);
      }
    } catch (e) {
      widget.onToast('检查更新失败：${formatRpcError(e)}');
      if (mounted) setState(() => _checkingUpdates = false);
      return;
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }

    if (!mounted || reg == null) return;
    final updatable = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    if (updatable.isEmpty) {
      widget.onToast('已安装的 ${_fixes.length} 个补丁均已是最新版本');
      return;
    }

    final lines = updatable
        .map((p) => '· ${p.name.isNotEmpty ? p.name : p.id}：v${p.installedVersion} → v${p.version}')
        .join('\n');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('发现 ${updatable.length} 个补丁可更新'),
        content: SingleChildScrollView(child: Text(lines)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('暂不更新')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('立即更新 (${updatable.length})'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _installBatch(updatable, isUpdateOnly: true);
    }
  }

  Future<void> _installBatch(List<OnlinePluginItem> targets, {bool isUpdateOnly = false}) async {
    if (targets.isEmpty || _batchInstalling) return;
    LauncherApi.instance.haptic('confirm');
    setState(() => _batchInstalling = true);
    int okCount = 0;
    try {
      for (final item in targets) {
        if (!mounted) break;
        setState(() => _downloadingPct[item.id] = 5);
        try {
          await LauncherApi.instance.smapi.installOnlineModFix(item.id);
          okCount++;
        } catch (e) {
          widget.onToast(
            '「${item.name}」${isUpdateOnly ? '更新' : '安装'}失败：${formatRpcError(e)}',
          );
        } finally {
          if (mounted) setState(() => _downloadingPct.remove(item.id));
        }
      }
      widget.onToast('已完成 $okCount / ${targets.length} 个兼容性补丁${isUpdateOnly ? '更新' : '安装'}');
      await _reload();
      await _loadOnlineRegistry(force: false);
    } finally {
      if (mounted) setState(() => _batchInstalling = false);
    }
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _toggle(ModFixPlugin item, bool val) async {
    LauncherApi.instance.haptic();
    setState(() {
      _fixes = _fixes
          .map((f) => f.id == item.id
              ? ModFixPlugin(
                  id: f.id,
                  name: f.name,
                  description: f.description,
                  targetModId: f.targetModId,
                  version: f.version,
                  enabled: val,
                  configurable: f.configurable,
                  configEditor: f.configEditor,
                  hotReload: f.hotReload,
                )
              : f)
          .toList();
    });
    try {
      await LauncherApi.instance.smapi.toggleModFix(item.id, val);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('切换插件失败：${formatRpcError(e)}');
      await _reload();
    }
  }

  Future<void> _openPluginSettings(ModFixPlugin item) async {
    LauncherApi.instance.haptic();
    if (item.configEditor == 'screen_key_overlay') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ScreenKeyPage(onToast: widget.onToast)),
      );
      return;
    }

    try {
      final payload = await LauncherApi.instance.smapi.getPluginConfig(item.id);
      if (!mounted || payload == null) return;
      final cfg = payload['config'] is Map
          ? Map<String, dynamic>.from(payload['config'] as Map)
          : <String, dynamic>{};
      final schema = (payload['schema'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final hotReload = payload['hotReload'] == true || item.hotReload;
      if (schema.isEmpty) {
        widget.onToast('此插件暂无可调整的配置项');
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => _PluginConfigSheet(
          plugin: item,
          hotReload: hotReload,
          schema: schema,
          initialConfig: cfg,
          onSaved: () => widget.onToast('已保存「${item.name}」设置'),
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast('读取补丁设置失败：${formatRpcError(e)}');
    }
  }

  Future<void> _deletePlugin(ModFixPlugin item) async {
    final displayName = item.name.isNotEmpty ? item.name : item.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('卸载兼容性补丁'),
        content: Text('确定卸载「$displayName」吗？该插件的配置及关联数据（如快存备份或快捷键预设）也会一并清理，不会影响你的模组与主存档。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('卸载'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.smapi.deleteModFix(item.id);
      widget.onToast('已卸载「$displayName」');
      await _reload();
    } catch (e) {
      widget.onToast('卸载失败：${formatRpcError(e)}');
    }
  }

  Future<void> _importPlugin() async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.smapi.pickAndImportModFix();
    } catch (e) {
      widget.onToast('无法打开文件选择器：${formatRpcError(e)}');
    }
  }

  void _switchTab(int next) {
    LauncherApi.instance.haptic();
    setState(() => _tab = next);
    if (next == 1 && !_loadingOnline) {
      _loadOnlineRegistry(force: true, refreshLocal: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('兼容性补丁', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            if (_tab == 0 && _fixes.isNotEmpty) ...[
              HeaderActionButton(
                icon: Icons.system_update_alt_rounded,
                tooltip: '检查已安装补丁更新',
                showBadge: (_registry != null
                        ? _registry!.plugins.where((p) => p.installed && p.status == 'update_available').length
                        : widget.initialPluginUpdateCount) >
                    0,
                onPressed: (_checkingUpdates || _batchInstalling) ? null : _checkPluginUpdates,
              ),
              const SizedBox(width: 8),
            ],
            if (_tab == 1) ...[
              HeaderActionButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新在线列表',
                onPressed: _loadingOnline ? null : () => _loadOnlineRegistry(force: true, refreshLocal: true),
              ),
              const SizedBox(width: 8),
            ],
            HeaderActionButton(
              icon: Icons.add_rounded,
              tooltip: '本地导入补丁 ZIP',
              onPressed: _importPlugin,
            ),
            const SizedBox(width: 14),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(Responsive.hPad(context), 4, Responsive.hPad(context), 10),
              child: ResponsiveCenter(
                maxWidth: 460,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 0,
                        icon: const Icon(Icons.inventory_2_outlined, size: 17),
                        label: Text('已安装 (${_fixes.length})'),
                      ),
                      const ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.cloud_download_outlined, size: 17),
                        label: Text('在线下载中心'),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => _switchTab(s.first),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _tab == 0 ? _buildInstalledTab(cs) : _buildOnlineTab(cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstalledTab(ColorScheme cs) {
    if (_fixes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EmptyStateCard(
              icon: Icons.build_circle_outlined,
              title: '暂未安装兼容性补丁',
              subtitle: '前往「在线下载中心」自由挑选需要的补丁，或点击右上角 + 号导入本地压缩包。',
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _switchTab(1),
              icon: const Icon(Icons.cloud_download_outlined, size: 18),
              label: const Text('前往在线下载中心'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(Responsive.hPad(context), 4, Responsive.hPad(context), 36),
        children: [
          ResponsiveCenter(
            child: ResponsiveTwoColumn(
              gap: 10,
              columnGap: 14,
              children: [
                for (final f in _fixes) _buildInstalledPluginCard(cs, f),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedPluginCard({
    required ColorScheme cs,
    required String title,
    required String metaLine,
    required String description,
    required bool active,
    required bool expanded,
    required VoidCallback onToggleExpand,
    required Widget trailing,
    bool dimmed = false,
    bool highlightMeta = false,
    String? badgeLabel,
    int? downloadPct,
    Widget? expandedFooter,
  }) {
    return Opacity(
      opacity: dimmed ? 0.72 : 1.0,
      child: GlassSurfaceCard(
        lightweight: true,
        borderRadius: 20,
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onToggleExpand,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    LetterAvatar(letter: title, size: 38, active: active),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  metaLine,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: highlightMeta ? FontWeight.w600 : FontWeight.w500,
                                    color: highlightMeta ? cs.primary : cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              if (badgeLabel != null && badgeLabel.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badgeLabel,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    trailing,
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: Text(
                      description,
                      maxLines: expanded ? null : 2,
                      overflow: expanded ? null : TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurfaceVariant,
                        height: 1.48,
                      ),
                    ),
                  ),
                ],
                if (downloadPct != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(value: (downloadPct.clamp(5, 100)) / 100.0, minHeight: 5),
                  ),
                ],
                if (expandedFooter != null)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: expanded ? expandedFooter : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstalledPluginCard(ColorScheme cs, ModFixPlugin f) {
    final displayName = f.name.isNotEmpty ? f.name : f.id;
    final expanded = _expandedInstalled.contains(f.id);
    final metaLine = 'v${f.version}${f.enabled ? '' : ' · 已关闭'}';

    return _buildUnifiedPluginCard(
      cs: cs,
      title: displayName,
      metaLine: metaLine,
      description: f.description,
      active: f.enabled,
      dimmed: !f.enabled,
      expanded: expanded,
      badgeLabel: f.configurable ? '可设置' : null,
      onToggleExpand: () {
        LauncherApi.instance.haptic();
        setState(() {
          if (expanded) {
            _expandedInstalled.remove(f.id);
          } else {
            _expandedInstalled.add(f.id);
          }
        });
      },
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.scale(
            scale: 0.84,
            child: Switch(
              value: f.enabled,
              onChanged: (v) => _toggle(f, v),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          SizedBox(
            width: 22,
            child: AnimatedRotation(
              turns: expanded ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 19,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      expandedFooter: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          children: [
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                if (f.configurable) ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _openPluginSettings(f),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text('补丁设置', style: TextStyle(fontSize: 12.5)),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else
                  const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => _deletePlugin(f),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: cs.error,
                    side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('卸载', style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnlineTab(ColorScheme cs) {
    if (_loadingOnline && _registry == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('正在获取在线补丁清单...'),
          ],
        ),
      );
    }

    if (_onlineError != null && _registry == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyStateCard(
              icon: Icons.cloud_off_rounded,
              title: '无法连接补丁仓库',
              subtitle: _onlineError!,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _loadOnlineRegistry(force: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('重试连接'),
            ),
          ],
        ),
      );
    }

    final reg = _registry;
    if (reg == null || reg.plugins.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: EmptyStateCard(
          icon: Icons.cloud_queue_rounded,
          title: '在线清单暂无可用补丁',
          subtitle: '请稍后下拉刷新重试。',
        ),
      );
    }

    final updatableList = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    final missingList = reg.plugins.where((p) => !p.installed).toList();

    return RefreshIndicator(
      onRefresh: () => _loadOnlineRegistry(force: true, refreshLocal: true),
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(Responsive.hPad(context), 4, Responsive.hPad(context), 36),
        children: [
          ResponsiveCenter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, size: 15, color: cs.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '线路：${reg.activeMirrorName.isNotEmpty ? reg.activeMirrorName : '自动'} · ${reg.plugins.length} 个',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ),
                    if (updatableList.isNotEmpty)
                      TextButton.icon(
                        onPressed: _batchInstalling ? null : () => _installBatch(updatableList, isUpdateOnly: true),
                        icon: _batchInstalling
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.system_update_alt_rounded, size: 16),
                        label: Text(_batchInstalling ? '更新中...' : '一键更新 (${updatableList.length})'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      )
                    else if (missingList.isNotEmpty)
                      TextButton.icon(
                        onPressed: _batchInstalling ? null : () => _installBatch(missingList),
                        icon: _batchInstalling
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download_for_offline_outlined, size: 16),
                        label: Text(_batchInstalling ? '安装中...' : '全部安装 (${missingList.length})'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ResponsiveTwoColumn(
                  gap: 10,
                  columnGap: 14,
                  children: [for (final item in reg.plugins) _buildOnlinePluginCard(cs, item)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnlinePluginCard(ColorScheme cs, OnlinePluginItem item) {
    final pct = _downloadingPct[item.id];
    final isDownloading = pct != null;
    final expanded = _expandedOnline.contains(item.id);
    final sizeText = _fmtSize(item.sizeBytes);
    final hasUpdate = item.status == 'update_available';
    final metaLine = hasUpdate && item.installedVersion.isNotEmpty
        ? 'v${item.installedVersion} → v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}'
        : 'v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}';

    final Widget trailing;
    if (isDownloading) {
      trailing = SizedBox(
        width: 56,
        child: Center(
          child: Text(
            '$pct%',
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ),
      );
    } else if (item.status == 'up_to_date') {
      trailing = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_rounded, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 3),
            Text(
              '已安装',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    } else if (hasUpdate) {
      trailing = FilledButton(
        onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('更新', style: TextStyle(fontSize: 12.5)),
      );
    } else {
      trailing = FilledButton.tonal(
        onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('下载', style: TextStyle(fontSize: 12.5)),
      );
    }

    return _buildUnifiedPluginCard(
      cs: cs,
      title: item.name.isNotEmpty ? item.name : item.id,
      metaLine: metaLine,
      description: item.description,
      active: item.installed,
      expanded: expanded,
      highlightMeta: hasUpdate,
      downloadPct: pct,
      onToggleExpand: () {
        LauncherApi.instance.haptic();
        setState(() {
          if (expanded) {
            _expandedOnline.remove(item.id);
          } else {
            _expandedOnline.add(item.id);
          }
        });
      },
      trailing: trailing,
    );
  }
}

