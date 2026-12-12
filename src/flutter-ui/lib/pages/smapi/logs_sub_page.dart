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

  AiDiagnosisState _aiState = const AiDiagnosisState();
  AiDiagnosisResult? _aiResult;
  bool _aiRunning = false;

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
      AiDiagnosisState? aiState;
      try {
        aiState = await LauncherApi.instance.system.getAiDiagnosisState();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        if (diag != null) _diag = diag;
        _lines = log.lines;
        _issues = log.issues;
        _errorCount = log.errorCount > 0 ? log.errorCount : (_diag?.errorCount ?? 0);
        _warnCount = log.warnCount > 0 ? log.warnCount : (_diag?.warnCount ?? 0);
        _matchedLines = log.matchedLines;
        _totalLines = log.totalLines;
        if (aiState != null) {
          _aiState = aiState;
          _aiResult = aiState.cachedResult;
        }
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
      final res = await LauncherApi.instance.system.openAiDiagnosis(provider);
      widget.onToast(
        res.openedApp
            ? '已复制报错内容并打开 $label，直接粘贴发送即可'
            : '已复制报错内容，打开 $label 后直接粘贴发送即可',
      );
    } catch (e) {
      widget.onToast('打开 $label 失败：${formatRpcError(e)}');
    }
  }

  Future<void> _runAiApiDiagnosis() async {
    if (_aiRunning) return;
    if (!_aiState.config.hasApiKey) {
      widget.onToast('请先前往「设置 → AI 日志排错」配置 API Key');
      return;
    }
    if (!_aiState.canDiagnose) {
      widget.onToast('本次日志已诊断并保存，下次日志更新后可再次诊断');
      return;
    }

    LauncherApi.instance.haptic('confirm');
    setState(() => _aiRunning = true);
    try {
      final result = await LauncherApi.instance.system.runAiDiagnosis();
      if (!mounted) return;
      setState(() {
        _aiResult = result;
        _aiState = AiDiagnosisState(
          config: _aiState.config,
          hasLog: _aiState.hasLog,
          logFingerprint: result.logFingerprint.isNotEmpty
              ? result.logFingerprint
              : _aiState.logFingerprint,
          canDiagnose: false,
          cachedResult: result,
        );
      });
      widget.onToast(
        result.fromCache
            ? '已加载本次日志的 AI 诊断记录'
            : 'AI 诊断完成（${(result.elapsedMs / 1000).toStringAsFixed(1)} 秒）',
      );
    } catch (e) {
      if (mounted) {
        widget.onToast('AI 诊断失败：${formatRpcError(e)}');
      }
    } finally {
      if (mounted) setState(() => _aiRunning = false);
    }
  }

  Future<void> _disableSuspectMod(AiDiagnosisSuspect suspect) async {
    if (suspect.folderPath.isEmpty) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.toggleMod(suspect.folderPath, false);
      final name = suspect.matchedModName.isNotEmpty ? suspect.matchedModName : suspect.modName;
      widget.onToast('已禁用「$name」，重启游戏生效');
      if (mounted && _aiResult != null) {
        setState(() {
          _aiResult = _aiResult!.copyWithDisabled(suspect.folderPath);
        });
      }
      await widget.onRefreshParent();
      await _refreshLogs();
    } catch (e) {
      widget.onToast('禁用失败：${formatRpcError(e)}');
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
        final amber = LauncherSemanticColors.forBrightness(cs.brightness).warning;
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
          fg: cs.onSurface.withValues(alpha: 0.90),
          bg: null,
          weight: FontWeight.w400,
        );
    }
  }

  Widget _buildQuickAiButton({
    required ColorScheme cs,
    required bool isDark,
    required String assetPath,
    required String title,
    required VoidCallback onTap,
  }) {
    final fill = cs.surfaceContainerHigh;
    final border = cs.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.55);

    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? cs.onSurface.withValues(alpha: 0.86)
                      : cs.surfaceContainerHighest.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_outward_rounded,
                size: 14,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard(ColorScheme cs, LauncherSemanticColors semantic) {
    final hasErrors = _errorCount > 0;
    final statusIcon = hasErrors
        ? Icons.error_outline_rounded
        : (_warnCount > 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded);
    final statusColor = hasErrors
        ? cs.error
        : (_warnCount > 0 ? semantic.warning : semantic.success);
    final statusText = _loading
        ? '正在读取最近一次运行记录...'
        : hasErrors
            ? '检测到 $_errorCount 条错误，$_warnCount 条提醒'
            : (_totalLines > 5 ? '上次玩游戏没有发现模组报错' : '暂无最近一次运行日志');

    return GlassSurfaceCard(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tintColor: hasErrors
          ? cs.errorContainer.withValues(alpha: 0.35)
          : (_totalLines > 5 && _warnCount == 0 ? cs.primaryContainer.withValues(alpha: 0.55) : null),
      child: Row(
        children: [
          Icon(statusIcon, size: 20, color: statusColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: cs.onSurface),
                ),
                if (_totalLines > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '共 $_totalLines 行日志 · 支持一键 AI 排错或复制全文',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '复制脱敏日志',
            onPressed: _copyReport,
            icon: const Icon(Icons.copy_rounded, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildAiCardSection(ColorScheme cs, bool isDark, LauncherSemanticColors semantic) {
    final hasKey = _aiState.config.hasApiKey;
    final hasCached = _aiResult != null && !_aiState.canDiagnose;
    final canRunNow = hasKey && _aiState.canDiagnose && !_aiRunning;

    String buttonLabel;
    if (_aiRunning) {
      buttonLabel = '正在分析脱敏日志...';
    } else if (!hasKey) {
      buttonLabel = '未配置 API（前往 设置 → AI 日志排错）';
    } else if (!_aiState.hasLog) {
      buttonLabel = '暂无可分析日志';
    } else if (hasCached) {
      buttonLabel = '本次日志已诊断 · 下次日志更新后可再次分析';
    } else {
      buttonLabel = '一键 AI 诊断';
    }

    return GlassSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 17, color: cs.primary),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'AI 智能排错',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (hasKey)
                _Pill(
                  label: hasCached ? '已缓存' : _aiState.config.model,
                  bg: hasCached ? semantic.successContainer : cs.primaryContainer,
                  fg: hasCached ? semantic.success : cs.onPrimaryContainer,
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canRunNow ? _runAiApiDiagnosis : null,
              icon: _aiRunning
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : Icon(
                      hasCached ? Icons.check_circle_outline_rounded : Icons.bolt_rounded,
                      size: 17,
                    ),
              label: Text(
                buttonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
          if (_aiResult != null) ...[
            const SizedBox(height: 12),
            _buildAiResultPanel(cs, _aiResult!, semantic),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildQuickAiButton(
                  cs: cs,
                  isDark: isDark,
                  assetPath: 'assets/icons/doubao.png',
                  title: '豆包',
                  onTap: () => _openAiDiagnosis('doubao', '豆包'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildQuickAiButton(
                  cs: cs,
                  isDark: isDark,
                  assetPath: 'assets/icons/deepseek.png',
                  title: 'DeepSeek',
                  onTap: () => _openAiDiagnosis('deepseek', 'DeepSeek'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiResultPanel(
    ColorScheme cs,
    AiDiagnosisResult result,
    LauncherSemanticColors semantic,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_alt_rounded, size: 17, color: cs.primary),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'AI 诊断结论',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              if (result.model.isNotEmpty)
                _Pill(
                  label: result.model,
                  bg: cs.surfaceContainerHighest,
                  fg: cs.onSurfaceVariant,
                ),
              if (!result.fromCache && result.elapsedMs > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '${(result.elapsedMs / 1000).toStringAsFixed(1)}s',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
          if (result.summary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              result.summary,
              style: TextStyle(fontSize: 12.8, height: 1.5, color: cs.onSurface),
            ),
          ],
          if (result.suspects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '可疑模组（${result.suspects.length}）',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: semantic.warning),
            ),
            const SizedBox(height: 6),
            for (final suspect in result.suspects) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      suspect.matchedModName.isNotEmpty
                          ? suspect.matchedModName
                          : suspect.modName,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    if (suspect.reason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        suspect.reason,
                        style: TextStyle(fontSize: 12.2, color: cs.onSurfaceVariant, height: 1.45),
                      ),
                    ],
                    if (suspect.action.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '建议：${suspect.action}',
                        style: TextStyle(fontSize: 12.2, color: cs.primary, height: 1.4),
                      ),
                    ],
                    if (suspect.folderPath.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            onPressed: () => widget.onViewMod(suspect.folderPath),
                            icon: const Icon(Icons.open_in_new_rounded, size: 15),
                            label: const Text('定位模组', style: TextStyle(fontSize: 12)),
                          ),
                          if (suspect.enabled)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              onPressed: () => _disableSuspectMod(suspect),
                              icon: const Icon(Icons.block_rounded, size: 15),
                              label: const Text('禁用此模组', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
          if (result.steps.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '建议操作步骤',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < result.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '${i + 1}. ${result.steps[i]}',
                  style: TextStyle(fontSize: 12.3, height: 1.45, color: cs.onSurface),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final semantic = LauncherSemanticColors.of(context);
    final hPad = Responsive.hPad(context);

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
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
            padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 36),
            children: [
              // 1. Compact Log Health Summary
              _buildOverviewCard(cs, semantic),
              const SizedBox(height: 12),

              // 2. AI Smart Diagnosis (BYOK cached + Native Doubao / DeepSeek)
              _buildAiCardSection(cs, isDark, semantic),
              const SizedBox(height: 14),

              // 3. Local Chinese Error Translation Cards
              if (_issues.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    '本地快速诊断（发现 ${_issues.length} 项）',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                  ),
                ),
                ResponsiveTwoColumn(
                  gap: 8,
                  columnGap: 12,
                  children: [
                    for (final issue in _issues)
                      GlassSurfaceCard(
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
              ],

              // 4. Filter Bar & Log Viewer
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  children: [
                    Text(
                      '日志明细',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(width: 8),
                    _Pill(
                      label: '错误 $_errorCount',
                      bg: _errorCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                      fg: _errorCount > 0 ? cs.onErrorContainer : cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    _Pill(
                      label: '提醒 $_warnCount',
                      bg: _warnCount > 0 ? semantic.warningContainer : cs.surfaceContainerHighest,
                      fg: _warnCount > 0 ? semantic.onWarningContainer : cs.onSurfaceVariant,
                    ),
                    const Spacer(),
                    if (_totalLines > 0)
                      Text(
                        '$_matchedLines/$_totalLines',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final opt in const [
                    ('all', '全部'),
                    ('error', '仅看错误'),
                    ('warn', '仅看提醒'),
                  ])
                    ChoiceChip(
                      label: Text(opt.$2, style: const TextStyle(fontSize: 12)),
                      selected: _level == opt.$1,
                      onSelected: (_) {
                        if (_level == opt.$1) return;
                        LauncherApi.instance.haptic();
                        setState(() => _level = opt.$1);
                        _refreshLogs();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              GlassSurfaceCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 20,
                tintColor: cs.surfaceContainerLowest,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                      child: Text(
                        '长按任意一行可复制',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 220, maxHeight: 460),
                      child: _lines.isEmpty
                          ? Center(
                              child: Text(
                                '没有匹配的日志内容',
                                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: _lines.length,
                              itemBuilder: (context, i) {
                                final line = _lines[i];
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
