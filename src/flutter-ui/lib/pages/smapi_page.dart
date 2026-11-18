import 'dart:async';
import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';
import 'screen_key_page.dart';

class SmapiPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModFixPlugin> modFixes;
  final LauncherSettings settings;
  final DiagnosticsSnapshot? diag;
  final Future<void> Function() onRefresh;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final void Function(String msg) onToast;

  const SmapiPage({
    super.key,
    required this.status,
    required this.modFixes,
    required this.settings,
    required this.diag,
    required this.onRefresh,
    required this.onSaveSettings,
    required this.onToast,
  });

  Future<void> _resetClone(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重新准备游戏文件'),
        content: const Text(
          '将重新提取游戏本体与 SMAPI 文件，适合解决更新游戏后进不去或文件损坏的情况。你的模组和存档完全不会丢失。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认修复')),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('resetCloneState');
      onToast('已重置完成，下次启动游戏时会自动重新准备');
      await onRefresh();
    } catch (e) {
      onToast('操作失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabledFixes = modFixes.where((f) => f.enabled).length;
    ModFixPlugin? screenKeyPlugin;
    for (final f in modFixes) {
      if (f.configEditor == 'screen_key_overlay') {
        screenKeyPlugin = f;
        break;
      }
    }
    final errCount = diag?.errorCount ?? 0;
    final warnCount = diag?.warnCount ?? 0;
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(20, topPad + headerContentHeight + 6, 20, bottomPad + 44),
          children: [
            // Core status hero glass card
          GlassSurfaceCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.memory_rounded, color: cs.primary, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (status?.smapiVersion ?? '').isNotEmpty
                                ? 'SMAPI v${status!.smapiVersion}'
                                : 'SMAPI 模组核心',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '模组加载核心 · 独立运行更稳定',
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: status?.cloneReady == true
                            ? cs.primaryContainer
                            : cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        status?.cloneReady == true ? '已就绪' : '待准备',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: status?.cloneReady == true
                              ? cs.onPrimaryContainer
                              : cs.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 8),
                InfoLine(
                  label: '游戏版本',
                  value: status?.gameInstalled == true ? status!.gameVersion : '未检测到',
                ),
                InfoLine(
                  label: '手机适配补丁',
                  value: '$enabledFixes / ${modFixes.length} 已开启',
                ),
                InfoLine(
                  label: '系统版本接口',
                  value: status != null ? 'Android (API ${status!.androidApi})' : '-',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => _resetClone(context),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('修复并重新准备游戏文件'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (screenKeyPlugin != null) ...[
            _HubTile(
              icon: Icons.keyboard_alt_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: screenKeyPlugin.name.isNotEmpty ? screenKeyPlugin.name : '屏幕快捷键',
              subtitle: screenKeyPlugin.enabled
                  ? '自定义游戏内悬浮按键与预设方案'
                  : '插件当前已关闭，开启后在游戏内生效',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ScreenKeyPage(onToast: onToast),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          _HubTile(
            icon: Icons.build_circle_outlined,
            iconBg: cs.secondaryContainer,
            iconFg: cs.onSecondaryContainer,
            title: '模组兼容补丁',
            subtitle: '$enabledFixes / ${modFixes.length} 个手机端适配补丁已开启',
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _ModFixesSubPage(
                    initialFixes: modFixes,
                    onRefresh: onRefresh,
                    onToast: onToast,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _HubTile(
            icon: Icons.tune_rounded,
            iconBg: cs.secondaryContainer,
            iconFg: cs.onSecondaryContainer,
            title: '流畅度与兼容设置',
            subtitle: '防卡顿优化、启动检查与机型适配',
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _RuntimePatchesSubPage(
                    initialSettings: settings,
                    onSaveSettings: onSaveSettings,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _HubTile(
            icon: Icons.article_outlined,
            iconBg: errCount > 0 ? cs.errorContainer : cs.tertiaryContainer,
            iconFg: errCount > 0 ? cs.onErrorContainer : cs.onTertiaryContainer,
            title: '运行日志与排错',
            subtitle: errCount > 0 || warnCount > 0
                ? '发现 $errCount 条错误 · $warnCount 条提醒'
                : '查看运行记录，闪退时可一键求助',
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _LogsSubPage(
                    initialDiag: diag,
                    onToast: onToast,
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
        child: PinnedBlurHeader(
          child: const ScreenHeader(
            title: 'SMAPI',
            subtitle: '兼容补丁、运行选项与问题排查',
          ),
        ),
      ),
    ],
  );
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubTile({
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

class _ModFixesSubPage extends StatefulWidget {
  final List<ModFixPlugin> initialFixes;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _ModFixesSubPage({
    required this.initialFixes,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_ModFixesSubPage> createState() => _ModFixesSubPageState();
}

class _ModFixesSubPageState extends State<_ModFixesSubPage> {
  late List<ModFixPlugin> _fixes;
  StreamSubscription<NativeEvent>? _eventSub;

  @override
  void initState() {
    super.initState();
    _fixes = List.of(widget.initialFixes);
    _eventSub = NativeBridge.instance.events.listen((ev) {
      if (ev.name == 'refresh' && mounted) {
        _reload(syncParent: false);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _reload({bool syncParent = true}) async {
    final raw = await NativeBridge.instance.call('getModFixes');
    if (raw is List && mounted) {
      setState(() {
        _fixes = raw
            .whereType<Map>()
            .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });
    }
    if (syncParent) await widget.onRefresh();
  }

  Future<void> _toggle(ModFixPlugin item, bool val) async {
    NativeBridge.instance.haptic();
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
      await NativeBridge.instance.call('toggleModFix', {'id': item.id, 'enable': val});
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('切换插件失败：$e');
      await _reload();
    }
  }

  Future<void> _openPluginSettings(ModFixPlugin item) async {
    NativeBridge.instance.haptic();
    if (item.configEditor == 'screen_key_overlay') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ScreenKeyPage(onToast: widget.onToast)),
      );
      return;
    }

    try {
      final raw = await NativeBridge.instance.call('getPluginConfig', {'pluginId': item.id});
      if (!mounted || raw is! Map) return;
      final payload = Map<String, dynamic>.from(raw);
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
      widget.onToast('读取补丁设置失败：$e');
    }
  }

  Future<void> _deletePlugin(ModFixPlugin item) async {
    final displayName = item.name.isNotEmpty ? item.name : item.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('卸载兼容补丁'),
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
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteModFix', {'id': item.id});
      widget.onToast('已卸载「$displayName」');
      await _reload();
    } catch (e) {
      widget.onToast('卸载失败：$e');
    }
  }

  Future<void> _restoreBundled() async {
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('restoreBundledModFixes');
      await _reload();
      final cnt = (res is Map ? res['count'] : null) ?? _fixes.length;
      widget.onToast('已恢复 $cnt 个内置兼容补丁');
    } catch (e) {
      widget.onToast('恢复失败：$e');
    }
  }

  Future<void> _importPlugin() async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('pickAndImportModFix');
    } catch (e) {
      widget.onToast('无法打开文件选择器：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('模组兼容补丁', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        floatingActionButton: GlassFab(
          icon: Icons.add_rounded,
          tooltip: '导入兼容补丁',
          onPressed: _importPlugin,
        ),
        body: _fixes.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const EmptyStateCard(
                      icon: Icons.build_circle_outlined,
                      title: '暂无兼容补丁',
                      subtitle: '点击右下角 + 号导入补丁包，或恢复启动器自带的默认补丁。',
                    ),
                    const SizedBox(height: 14),
                    FilledButton.tonalIcon(
                      onPressed: _restoreBundled,
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('恢复内置适配补丁'),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: _reload,
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  itemCount: _fixes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final f = _fixes[i];
                    final displayName = f.name.isNotEmpty ? f.name : f.id;
                    return GlassSurfaceCard(
                      lightweight: true,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LetterAvatar(letter: displayName, active: f.enabled),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                ),
                                if (f.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    f.description,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 2),
                          if (f.configurable)
                            IconButton(
                              onPressed: () => _openPluginSettings(f),
                              icon: Icon(Icons.tune_rounded, size: 19, color: cs.primary),
                              tooltip: '配置此补丁',
                              visualDensity: VisualDensity.compact,
                            ),
                          IconButton(
                            onPressed: () => _deletePlugin(f),
                            icon: Icon(Icons.delete_outline_rounded, size: 19, color: cs.onSurfaceVariant),
                            tooltip: '卸载此补丁',
                            visualDensity: VisualDensity.compact,
                          ),
                          Transform.scale(
                            scale: 0.84,
                            child: Switch(
                              value: f.enabled,
                              onChanged: (v) => _toggle(f, v),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _RuntimePatchesSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _RuntimePatchesSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
  });

  @override
  State<_RuntimePatchesSubPage> createState() => _RuntimePatchesSubPageState();
}

class _RuntimePatchesSubPageState extends State<_RuntimePatchesSubPage> {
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
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('流畅度与兼容设置', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('加载防卡顿优化', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('分散大型模组加载压力，减少切图和游玩时的掉帧'),
                    value: _s.enable8msBudgetPatch,
                    onChanged: (v) => _update(_s.copyWith(enable8msBudgetPatch: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('减少后台日志开销', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('过滤多余调试记录，降低手机发热与卡顿'),
                    value: _s.enableAdbLogThrottle,
                    onChanged: (v) => _update(_s.copyWith(enableAdbLogThrottle: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('启动前检查模组问题', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('进游戏前自动排查缺少前置或重复安装的模组'),
                    value: _s.enableLaunchPreflight,
                    onChanged: (v) => _update(_s.copyWith(enableLaunchPreflight: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('横屏显示防卡死', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('避免部分新系统手机在旋转屏幕时画面卡住'),
                    value: _s.enableGameThreadOrientation,
                    onChanged: (v) => _update(_s.copyWith(enableGameThreadOrientation: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('华为 / 鸿蒙容器兼容', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('在鸿蒙卓易通等特殊环境下自动开启防闪退适配'),
                    value: _s.enableDroitongFix,
                    onChanged: (v) => _update(_s.copyWith(enableDroitongFix: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('游戏内显示帧率与内存', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('在游戏画面右上角显示实时帧率（FPS）与内存占用'),
                    value: _s.enableMemoryOverlay,
                    onChanged: (v) => _update(_s.copyWith(enableMemoryOverlay: v)),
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

class _LogsSubPage extends StatefulWidget {
  final DiagnosticsSnapshot? initialDiag;
  final void Function(String msg) onToast;

  const _LogsSubPage({
    required this.initialDiag,
    required this.onToast,
  });

  @override
  State<_LogsSubPage> createState() => _LogsSubPageState();
}

class _LogsSubPageState extends State<_LogsSubPage> {
  final _searchCtrl = TextEditingController();
  DiagnosticsSnapshot? _diag;
  String _level = 'all';
  List<LogLine> _lines = const [];
  int _errorCount = 0;
  int _warnCount = 0;
  int _matchedLines = 0;
  int _totalLines = 0;
  bool _loading = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _diag = widget.initialDiag;
    _lines = const [LogLine(text: '正在读取 SMAPI 日志...', level: 'info')];
    _errorCount = widget.initialDiag?.errorCount ?? 0;
    _warnCount = widget.initialDiag?.warnCount ?? 0;
    _refreshLogs();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshLogs() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        NativeBridge.instance.call('getDiagnostics'),
        NativeBridge.instance.call('analyzeLog', {
          'keyword': _searchCtrl.text.trim(),
          'levelFilter': _level,
        }),
      ]);
      if (!mounted) return;
      final diagRaw = results[0];
      final logRaw = results[1];
      setState(() {
        if (diagRaw is Map) {
          _diag = DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(diagRaw));
        }
        if (logRaw is Map) {
          final rawLines = logRaw['lines'];
          if (rawLines is List && rawLines.isNotEmpty) {
            _lines = rawLines
                .whereType<Map>()
                .map((e) => LogLine.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          } else {
            final text = (logRaw['filteredText'] ?? '').toString();
            _lines = text.isEmpty
                ? const [LogLine(text: '(无匹配日志行)', level: 'info')]
                : text.split('\n').map((t) => LogLine(text: t, level: 'info')).toList();
          }
          _errorCount = (logRaw['errorCount'] as num?)?.toInt() ?? _diag?.errorCount ?? 0;
          _warnCount = (logRaw['warnCount'] as num?)?.toInt() ?? _diag?.warnCount ?? 0;
          _matchedLines = (logRaw['matchedLines'] as num?)?.toInt() ?? _lines.length;
          _totalLines = (logRaw['totalLines'] as num?)?.toInt() ?? _lines.length;
        }
      });
    } catch (e) {
      widget.onToast('读取日志失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyReport() async {
    NativeBridge.instance.haptic('confirm');
    final report = _diag?.redactedReport ?? _lines.map((l) => l.text).join('\n');
    try {
      await NativeBridge.instance.call('copyText', {'text': report});
      widget.onToast('已复制排错信息，可直接发给他人求助');
    } catch (e) {
      widget.onToast('复制失败：$e');
    }
  }

  Future<void> _copyLine(String line) async {
    NativeBridge.instance.haptic();
    try {
      await NativeBridge.instance.call('copyText', {'text': line});
      widget.onToast('已复制该行记录');
    } catch (_) {}
  }

  Future<void> _uploadSmapiIo() async {
    setState(() => _uploading = true);
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('uploadLog');
      final url = res is Map ? res['url']?.toString() : null;
      widget.onToast(url != null ? '已生成并复制链接：$url' : '上传完成');
    } catch (e) {
      widget.onToast('生成日志链接失败：$e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  static ({Color fg, Color? bg, FontWeight weight}) _styleForLevel(
    String level,
    ColorScheme cs,
    bool isDark,
  ) {
    switch (level) {
      case 'error':
        return (
          fg: cs.error,
          bg: cs.errorContainer.withValues(alpha: isDark ? 0.34 : 0.48),
          weight: FontWeight.w600,
        );
      case 'warn':
        final amber = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
        return (
          fg: amber,
          bg: amber.withValues(alpha: isDark ? 0.14 : 0.12),
          weight: FontWeight.w600,
        );
      case 'trace':
        return (
          fg: cs.onSurfaceVariant.withValues(alpha: 0.72),
          bg: null,
          weight: FontWeight.w400,
        );
      default:
        return (
          fg: cs.onSurface,
          bg: null,
          weight: FontWeight.w500,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('运行日志与排错', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              onPressed: _loading ? null : _refreshLogs,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新记录',
            ),
          ],
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Row(
              children: [
                _Pill(
                  label: '错误 $_errorCount',
                  bg: _errorCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                  fg: _errorCount > 0 ? cs.onErrorContainer : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                _Pill(
                  label: '提醒 $_warnCount',
                  bg: _warnCount > 0
                      ? (isDark ? const Color(0xFF4D3800) : const Color(0xFFFFEDC2))
                      : cs.surfaceContainerHighest,
                  fg: _warnCount > 0
                      ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E))
                      : cs.onSurfaceVariant,
                ),
                const Spacer(),
                if (_totalLines > 0)
                  Text(
                    '$_matchedLines / $_totalLines 行',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _copyReport,
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('复制排错信息'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _uploading ? null : _uploadSmapiIo,
                    icon: _uploading
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 17),
                    label: Text(_uploading ? '生成中...' : '生成分享链接'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            GlassSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _refreshLogs(),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: '搜索模组名或报错关键词...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      _refreshLogs();
                    },
                    icon: const Icon(Icons.clear_rounded, size: 19),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    ('all', '全部'),
                    ('problems', '错误与提醒'),
                    ('error', '仅错误'),
                    ('warn', '仅提醒'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(entry.$2),
                        selected: _level == entry.$1,
                        onSelected: (_) {
                          NativeBridge.instance.haptic();
                          setState(() => _level = entry.$1);
                          _refreshLogs();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Virtualized color-coded monospace log viewer (120Hz silky even at 120KB)
            GlassSurfaceCard(
              padding: const EdgeInsets.all(10),
              borderRadius: 20,
              tintColor: isDark
                  ? cs.surfaceContainerLowest.withValues(alpha: 0.78)
                  : Colors.white.withValues(alpha: 0.78),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
                    child: Row(
                      children: [
                        Text(
                          '最新运行日志',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '长按任意行可复制',
                          style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 360,
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            itemCount: _lines.length,
                            itemBuilder: (context, idx) {
                              final line = _lines[idx];
                              final style = _styleForLevel(line.level, cs, isDark);
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onLongPress: () => _copyLine(line.text),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                  decoration: style.bg != null
                                      ? BoxDecoration(
                                          color: style.bg,
                                          borderRadius: BorderRadius.circular(5),
                                        )
                                      : null,
                                  child: Text(
                                    line.text,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.2,
                                      height: 1.42,
                                      fontWeight: style.weight,
                                      color: style.fg,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_diag != null) ...[
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('最近异常记录', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    SelectableText(
                      _diag!.crashSummary,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('上次闪退原因',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    SelectableText(
                      _diag!.exitReasons.isEmpty ? '暂无记录' : _diag!.exitReasons,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PluginConfigSheet extends StatefulWidget {
  final ModFixPlugin plugin;
  final bool hotReload;
  final List<Map<String, dynamic>> schema;
  final Map<String, dynamic> initialConfig;
  final VoidCallback onSaved;
  final void Function(String msg) onError;

  const _PluginConfigSheet({
    required this.plugin,
    required this.hotReload,
    required this.schema,
    required this.initialConfig,
    required this.onSaved,
    required this.onError,
  });

  @override
  State<_PluginConfigSheet> createState() => _PluginConfigSheetState();
}

class _PluginConfigSheetState extends State<_PluginConfigSheet> {
  late Map<String, dynamic> _cfg;
  final Map<String, TextEditingController> _textCtrls = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cfg = Map<String, dynamic>.from(widget.initialConfig);
    for (final field in widget.schema) {
      final key = (field['key'] ?? '').toString();
      final type = (field['type'] ?? '').toString().toLowerCase();
      if (key.isEmpty) continue;
      if (type == 'string' || ((type == 'int' || type == 'double' || type == 'number') && (field['min'] == null || field['max'] == null))) {
        _textCtrls[key] = TextEditingController(text: (_cfg[key] ?? field['default'] ?? '').toString());
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      for (final field in widget.schema) {
        final key = (field['key'] ?? '').toString();
        final ctrl = _textCtrls[key];
        if (ctrl == null) continue;
        final type = (field['type'] ?? '').toString().toLowerCase();
        if (type == 'int') {
          final parsed = int.tryParse(ctrl.text.trim());
          if (parsed != null) _cfg[key] = parsed;
        } else if (type == 'double' || type == 'number') {
          final parsed = double.tryParse(ctrl.text.trim());
          if (parsed != null) _cfg[key] = parsed;
        } else {
          _cfg[key] = ctrl.text;
        }
      }
      await NativeBridge.instance.call('savePluginConfig', {
        'pluginId': widget.plugin.id,
        'config': _cfg,
      });
      NativeBridge.instance.haptic('confirm');
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onError('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildField(Map<String, dynamic> field, ColorScheme cs) {
    final key = (field['key'] ?? '').toString();
    final type = (field['type'] ?? 'string').toString().toLowerCase();
    final title = (field['title'] ?? key).toString();
    final subtitle = (field['subtitle'] ?? '').toString();

    if (type == 'bool') {
      final fallback = field['default'] == true;
      final val = _cfg[key] is bool ? _cfg[key] as bool : fallback;
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
        value: val,
        onChanged: (v) => setState(() => _cfg[key] = v),
      );
    }

    if (type == 'int' || type == 'double' || type == 'number') {
      final minNum = (field['min'] as num?)?.toDouble();
      final maxNum = (field['max'] as num?)?.toDouble();
      if (minNum != null && maxNum != null && maxNum > minNum) {
        final step = (field['step'] as num?)?.toDouble();
        final divisions = (step != null && step > 0) ? ((maxNum - minNum) / step).round().clamp(1, 100) : null;
        final fallback = (field['default'] as num?)?.toDouble() ?? minNum;
        final cur = ((_cfg[key] as num?)?.toDouble() ?? fallback).clamp(minNum, maxNum);
        final display = (field['display'] ?? '').toString().toLowerCase();
        final unit = (field['unit'] ?? '').toString();

        String formatted;
        if (display == 'percent') {
          formatted = '${(cur * 100).round()}%';
        } else if (type == 'int') {
          formatted = '${cur.round()}${unit.isNotEmpty ? ' $unit' : ''}';
        } else {
          formatted = '${cur.toStringAsFixed(2)}${unit.isNotEmpty ? ' $unit' : ''}';
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w500))),
                Text(formatted, style: TextStyle(fontSize: 13, color: cs.primary, fontWeight: FontWeight.w600)),
              ],
            ),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            Slider(
              value: cur,
              min: minNum,
              max: maxNum,
              divisions: divisions,
              onChanged: (v) => setState(() {
                _cfg[key] = type == 'int' ? v.round() : double.parse(v.toStringAsFixed(2));
              }),
            ),
          ],
        );
      }

      // Unbounded number -> TextField
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: TextField(
          controller: _textCtrls[key],
          keyboardType: TextInputType.numberWithOptions(decimal: type != 'int'),
          decoration: InputDecoration(
            labelText: title,
            helperText: subtitle.isNotEmpty ? subtitle : null,
            border: const OutlineInputBorder(),
          ),
        ),
      );
    }

    if ((type == 'enum' || type == 'select') && field['options'] is List) {
      final opts = (field['options'] as List).map((e) {
        if (e is Map) {
          return (value: (e['value'] ?? '').toString(), label: (e['label'] ?? e['value'] ?? '').toString());
        }
        return (value: e.toString(), label: e.toString());
      }).toList();
      if (opts.isEmpty) return const SizedBox.shrink();
      final cur = (_cfg[key] ?? field['default'] ?? opts.first.value).toString();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in opts)
                  ChoiceChip(
                    label: Text(o.label),
                    selected: cur == o.value,
                    onSelected: (_) => setState(() => _cfg[key] = o.value),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    // Default: string TextField
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: _textCtrls[key],
        decoration: InputDecoration(
          labelText: title,
          helperText: subtitle.isNotEmpty ? subtitle : null,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final displayName = widget.plugin.name.isNotEmpty ? widget.plugin.name : widget.plugin.id;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              widget.hotReload ? '保存后切回游戏即生效' : '保存后下次启动游戏生效',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final field in widget.schema) _buildField(field, cs),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '保存中...' : '保存设置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _Pill({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
