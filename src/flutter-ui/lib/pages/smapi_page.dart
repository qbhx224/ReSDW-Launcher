import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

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
        title: const Text('重装游戏克隆与 SMAPI 核心'),
        content: const Text(
          '将清除当前已解压的程序集与核心标记，下次启动时通过 Rust 引擎重新并行提取并同步自编译 SMAPI 核心。你的 Mod 与存档完全不受影响。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认重置')),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('resetCloneState');
      onToast('已重置游戏克隆状态，下次启动将自动重新提取');
      await onRefresh();
    } catch (e) {
      onToast('操作失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabledFixes = modFixes.where((f) => f.enabled).length;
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
                            'SMAPI-Android v${status?.smapiVersion ?? '4.5.2.0'}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '自编译开源核心 · 独立 :game 进程隔离',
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
                        status?.cloneReady == true ? '已就绪' : '待同步',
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
                  label: '正版游戏版本',
                  value: status?.gameInstalled == true ? status!.gameVersion : '未检测到',
                ),
                InfoLine(
                  label: 'Rust 原生核心',
                  value: status?.rustCoreVersion ?? '检测中...',
                  mono: true,
                ),
                InfoLine(
                  label: '兼容修复插件',
                  value: '$enabledFixes / ${modFixes.length} 已启用',
                ),
                InfoLine(
                  label: 'Android API',
                  value: status != null ? 'API ${status!.androidApi}' : '-',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => _resetClone(context),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('重装游戏克隆与 SMAPI 核心'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          _HubTile(
            icon: Icons.build_circle_outlined,
            iconBg: cs.primaryContainer,
            iconFg: cs.onPrimaryContainer,
            title: 'SDWModFixes 兼容插件',
            subtitle: '$enabledFixes / ${modFixes.length} 个热插拔修复已启用',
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
            title: '运行时补丁与预检',
            subtitle: '管理 8ms 预算、ADB 限流、内存悬浮与兼容补丁',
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
            title: 'SMAPI 日志与崩溃诊断',
            subtitle: errCount > 0 || warnCount > 0
                ? '$errCount 条错误 · $warnCount 条警告'
                : '彩色高亮查看 120KB 实时日志、退出原因或上传 smapi.io',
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
            subtitle: '核心运行时、兼容插件与诊断',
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

  @override
  void initState() {
    super.initState();
    _fixes = List.of(widget.initialFixes);
  }

  Future<void> _reload() async {
    final raw = await NativeBridge.instance.call('getModFixes');
    if (raw is List && mounted) {
      setState(() {
        _fixes = raw
            .whereType<Map>()
            .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });
    }
    await widget.onRefresh();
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
          title: const Text('SDWModFixes 插件', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        floatingActionButton: GlassFab(
          icon: Icons.add_rounded,
          tooltip: '导入兼容插件',
          onPressed: _importPlugin,
        ),
        body: _fixes.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: EmptyStateCard(
                  icon: Icons.build_circle_outlined,
                  title: '暂无兼容修复插件',
                  subtitle: '点击右下角导入额外的 SDWModFixes (.zip / .dll) 插件包。',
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
                    return GlassSurfaceCard(
                      lightweight: true,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LetterAvatar(letter: f.name.isNotEmpty ? f.name : f.id, active: f.enabled),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.name,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'v${f.version}${f.targetModId.isNotEmpty ? ' · 目标 ${f.targetModId}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant,
                                    fontFamily: 'monospace',
                                  ),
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
                          const SizedBox(width: 6),
                          Transform.scale(
                            scale: 0.86,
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
          title: const Text('运行时补丁与预检', style: TextStyle(fontWeight: FontWeight.w700)),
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
                    title: const Text('8ms 纹理队列帧预算', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('控制大型 Mod 纹理加载卡顿，保持 60/120fps 流畅帧率'),
                    value: _s.enable8msBudgetPatch,
                    onChanged: (v) => _update(_s.copyWith(enable8msBudgetPatch: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('ADB 日志节流保护', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('抑制高频 TRACE/DEBUG 输出，减少 JNI 与 I/O 抖动'),
                    value: _s.enableAdbLogThrottle,
                    onChanged: (v) => _update(_s.copyWith(enableAdbLogThrottle: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('启动前 Mod 冲突预检', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('启动游戏前自动检查重复 UniqueID 与缺失前置依赖'),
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
                    title: const Text('游戏线程方向兼容修复', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('修复高版本 Android 下横屏切换与渲染线程死锁'),
                    value: _s.enableGameThreadOrientation,
                    onChanged: (v) => _update(_s.copyWith(enableGameThreadOrientation: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('卓易通 / 鸿蒙兼容层修复', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('检测非标准容器环境并自动启用输入与路径兼容补丁'),
                    value: _s.enableDroitongFix,
                    onChanged: (v) => _update(_s.copyWith(enableDroitongFix: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('游戏内实时内存悬浮监控', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('在 :game 进程角落显示 Native/Managed 堆内存占用'),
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
  List<String> _lines = const [];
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
    final initialText = widget.initialDiag?.latestLog ?? '正在读取 SMAPI 日志...';
    _lines = initialText.split('\n');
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
          final text = (logRaw['filteredText'] ?? '').toString();
          _lines = text.isEmpty ? const ['(无匹配日志行)'] : text.split('\n');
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
    final report = _diag?.redactedReport ?? _lines.join('\n');
    try {
      await NativeBridge.instance.call('copyText', {'text': report});
      widget.onToast('已复制脱敏诊断报告到剪贴板');
    } catch (e) {
      widget.onToast('复制失败：$e');
    }
  }

  Future<void> _copyLine(String line) async {
    NativeBridge.instance.haptic();
    try {
      await NativeBridge.instance.call('copyText', {'text': line});
      widget.onToast('已复制该行日志');
    } catch (_) {}
  }

  Future<void> _uploadSmapiIo() async {
    setState(() => _uploading = true);
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('uploadLog');
      final url = res is Map ? res['url']?.toString() : null;
      widget.onToast(url != null ? '已上传并复制链接：$url' : '上传完成');
    } catch (e) {
      widget.onToast('上传 smapi.io 失败：$e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  static ({Color fg, Color? bg, FontWeight weight}) _classifyLine(
    String line,
    ColorScheme cs,
    bool isDark,
  ) {
    final upper = line.toUpperCase();
    if (upper.contains(' ERROR ') ||
        upper.contains(' ALERT ') ||
        upper.contains(' CRITICAL ') ||
        line.contains('Exception:')) {
      return (
        fg: cs.error,
        bg: cs.errorContainer.withValues(alpha: isDark ? 0.34 : 0.48),
        weight: FontWeight.w600,
      );
    }
    if (upper.contains(' WARN ')) {
      final amber = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
      return (
        fg: amber,
        bg: amber.withValues(alpha: isDark ? 0.14 : 0.12),
        weight: FontWeight.w600,
      );
    }
    if (upper.contains(' TRACE ') || upper.contains(' DEBUG ')) {
      return (
        fg: cs.onSurfaceVariant.withValues(alpha: 0.72),
        bg: null,
        weight: FontWeight.w400,
      );
    }
    return (
      fg: cs.onSurface,
      bg: null,
      weight: FontWeight.w500,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('SMAPI 日志与诊断', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              onPressed: _loading ? null : _refreshLogs,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新日志',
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
                  label: 'ERR $_errorCount',
                  bg: _errorCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                  fg: _errorCount > 0 ? cs.onErrorContainer : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                _Pill(
                  label: 'WARN $_warnCount',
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
                    label: const Text('复制脱敏报告'),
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
                    label: Text(_uploading ? '上传中...' : '上传 smapi.io'),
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
                  hintText: '搜索 Mod 名称、关键字或异常...',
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
                    ('problems', '仅错误与警告'),
                    ('error', '仅 ERROR'),
                    ('warn', '仅 WARN'),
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
                          'SMAPI-latest.txt',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFamily: 'monospace',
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
                              final style = _classifyLine(line, cs, isDark);
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onLongPress: () => _copyLine(line),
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
                                    line,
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
                    const Text('最近托管异常记录', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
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
                    const Text('Android 进程退出原因 (ExitReasons)',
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
