part of '../smapi_page.dart';

class _LogsSubPage extends StatefulWidget {
  final DiagnosticsSnapshot? initialDiag;
  final Future<void> Function() onRefreshParent;
  final void Function(String msg) onToast;
  final ValueChanged<String> onViewMod;

  const _LogsSubPage({
    required this.initialDiag,
    required this.onRefreshParent,
    required this.onToast,
    required this.onViewMod,
  });

  @override
  State<_LogsSubPage> createState() => _LogsSubPageState();
}

class _LogsSubPageState extends State<_LogsSubPage> {
  DiagnosticsSnapshot? _diag;
  String _level = 'all';
  List<LogLine> _lines = const [];
  List<TranslatedIssue> _issues = const [];
  int _errorCount = 0;
  int _warnCount = 0;
  int _matchedLines = 0;
  int _totalLines = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _diag = widget.initialDiag;
    _lines = const [LogLine(text: '正在读取 SMAPI 日志...', level: 'info')];
    _errorCount = widget.initialDiag?.errorCount ?? 0;
    _warnCount = widget.initialDiag?.warnCount ?? 0;
    _refreshLogs();
  }

  Future<void> _refreshLogs() async {
    setState(() => _loading = true);
    try {
      final diag = await LauncherApi.instance.system.getDiagnostics();
      final log = await LauncherApi.instance.system.analyzeLog(keyword: '', levelFilter: _level);
      if (!mounted) return;
      setState(() {
        if (diag != null) _diag = diag;
        _lines = log.lines;
        _issues = log.issues;
        _errorCount = log.errorCount > 0 ? log.errorCount : (_diag?.errorCount ?? 0);
        _warnCount = log.warnCount > 0 ? log.warnCount : (_diag?.warnCount ?? 0);
        _matchedLines = log.matchedLines;
        _totalLines = log.totalLines;
      });
    } catch (e) {
      widget.onToast('读取日志失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _disableFaultyMod(TranslatedIssue issue) async {
    if (issue.folderPath.isEmpty) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.toggleMod(issue.folderPath, false);
      widget.onToast('已禁用「${issue.modName}」，重启游戏生效');
      await widget.onRefreshParent();
      await _refreshLogs();
    } catch (e) {
      widget.onToast('禁用失败：${formatRpcError(e)}');
    }
  }

  Future<void> _openAiDiagnosis(String provider, String label) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.openAiDiagnosis(provider);
      widget.onToast('已复制报错内容，打开 $label 后直接粘贴发送就行');
    } catch (e) {
      widget.onToast('打开 $label 失败：${formatRpcError(e)}');
    }
  }

  Future<void> _copyReport() async {
    LauncherApi.instance.haptic('confirm');
    final report = _diag?.redactedReport ?? _lines.map((l) => l.text).join('\n');
    try {
      await LauncherApi.instance.system.copyText(report);
      widget.onToast('已复制运行记录');
    } catch (e) {
      widget.onToast('复制失败：${formatRpcError(e)}');
    }
  }

  Future<void> _copyLine(String line) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.copyText(line);
      widget.onToast('已复制这一行');
    } catch (_) {}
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

  Widget _buildAiCard({
    required ColorScheme cs,
    required bool isDark,
    required String assetPath,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final fill = cs.surfaceContainerHigh;
    final border = cs.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.55);

    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border, width: 0.9),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.94)
                      : cs.surfaceContainerHighest.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(height: 9),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(Icons.north_east_rounded, size: 14, color: cs.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = Responsive.hPad(context);

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('运行日志与排错', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            HeaderActionButton(
              icon: Icons.refresh_rounded,
              tooltip: '刷新记录',
              onPressed: _loading ? null : _refreshLogs,
            ),
            const SizedBox(width: 14),
          ],
        ),
        body: ResponsiveCenter(
          maxWidth: 920,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 36),
            children: [
              // 1. One-tap AI Diagnosis (Doubao & DeepSeek only)
              GlassSurfaceCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, size: 17, color: cs.primary),
                        const SizedBox(width: 6),
                        const Text(
                          '让 AI 帮你看报错',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '点下面任意一个，会自动复制报错并打开网页，粘贴发给它就能看懂怎么修。',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.45),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildAiCard(
                            cs: cs,
                            isDark: isDark,
                            assetPath: 'assets/icons/doubao.png',
                            title: '豆包',
                            subtitle: '答得快 · 好上手',
                            onTap: () => _openAiDiagnosis('doubao', '豆包'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildAiCard(
                            cs: cs,
                            isDark: isDark,
                            assetPath: 'assets/icons/deepseek.png',
                            title: 'DeepSeek',
                            subtitle: '擅长查复杂问题',
                            onTap: () => _openAiDiagnosis('deepseek', 'DeepSeek'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Local Chinese Error Translation Cards
              if (_issues.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    '常见问题提示（发现 ${_issues.length} 项）',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                  ),
                ),
                ResponsiveTwoColumn(
                  gap: 8,
                  columnGap: 12,
                  children: [
                    for (final issue in _issues)
                      GlassSurfaceCard(
                        lightweight: true,
                        padding: const EdgeInsets.all(14),
                        tintColor: issue.severity == 'error'
                            ? cs.errorContainer.withValues(alpha: 0.55)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  issue.severity == 'error'
                                      ? Icons.error_outline_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 18,
                                  color: issue.severity == 'error' ? cs.error : cs.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    issue.title,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              issue.explanation,
                              style: TextStyle(fontSize: 12.5, color: cs.onSurface, height: 1.45),
                            ),
                            if (issue.suggestion.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '怎么解决：${issue.suggestion}',
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
                              ),
                            ],
                            if (issue.folderPath.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () {
                                        LauncherApi.instance.haptic();
                                        widget.onViewMod(issue.folderPath);
                                      },
                                      icon: const Icon(Icons.extension_outlined, size: 16),
                                      label: const Text('查看模组'),
                                    ),
                                    if (issue.canDisableMod)
                                      FilledButton.tonal(
                                        onPressed: () => _disableFaultyMod(issue),
                                        child: const Text('关掉它'),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ] else if (!_loading && _errorCount == 0 && _totalLines > 5) ...[
                GlassSurfaceCard(
                  lightweight: true,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  tintColor: cs.primaryContainer,
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 19, color: cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '上次玩游戏没有发现模组报错',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onPrimaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // 3. Status Summary + Copy Log + Level Filters (Minimalist, no search bar)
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
                  FilledButton.tonalIcon(
                    onPressed: _copyReport,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('复制记录', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final entry in const [
                    ('all', '全部'),
                    ('problems', '错误和提醒'),
                    ('error', '只看错误'),
                    ('warn', '只看提醒'),
                  ])
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                      label: Text(entry.$2, style: const TextStyle(fontSize: 12.5)),
                      selected: _level == entry.$1,
                      onSelected: (_) {
                        LauncherApi.instance.haptic();
                        setState(() => _level = entry.$1);
                        _refreshLogs();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // 4. Virtualized Color-coded Monospace Log Viewer
              GlassSurfaceCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 20,
                tintColor: cs.surfaceContainerLowest,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
                      child: Row(
                        children: [
                          Text(
                            _totalLines > 0 ? '游戏运行记录（$_matchedLines / $_totalLines 行）' : '游戏运行记录',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '长按某一行可复制',
                            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 420,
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
            ],
          ),
        ),
      ),
    );
  }
}

