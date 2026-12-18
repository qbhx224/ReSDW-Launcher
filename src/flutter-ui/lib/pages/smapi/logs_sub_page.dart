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

class _LogsSubPageState extends State<_LogsSubPage> with LocalizedState<_LogsSubPage> {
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
      widget.onToast(l10n.couldNotReadLog(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _disableFaultyMod(TranslatedIssue issue) async {
    if (issue.folderPath.isEmpty) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.toggleMod(issue.folderPath, false);
      widget.onToast(l10n.modDisabledRestart(issue.modName));
      await widget.onRefreshParent();
      await _refreshLogs();
    } catch (e) {
      widget.onToast(l10n.couldNotDisable(formatRpcError(e, l10n)));
    }
  }

  Future<void> _openAiDiagnosis(String provider, String label) async {
    LauncherApi.instance.haptic('confirm');
    try {
      final res = await LauncherApi.instance.system.openAiDiagnosis(provider);
      widget.onToast(
        res.openedApp
            ? l10n.errorCopiedAndOpened(label)
            : l10n.errorCopied(label),
      );
    } catch (e) {
      widget.onToast(l10n.failedToOpen(label, formatRpcError(e, l10n)));
    }
  }

  Future<void> _runAiApiDiagnosis() async {
    if (_aiRunning) return;
    if (!_aiState.config.hasApiKey) {
      widget.onToast(l10n.aiKeyRequired);
      return;
    }
    if (!_aiState.canDiagnose) {
      widget.onToast(l10n.analysisSaved);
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
            ? l10n.loadedSavedAiAnalysis
            : l10n.aiAnalysisTime((result.elapsedMs / 1000).toStringAsFixed(1)),
      );
    } catch (e) {
      if (mounted) {
        widget.onToast(l10n.aiAnalysisFailed(formatRpcError(e, l10n)));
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
      widget.onToast(l10n.modDisabledRestart(name));
      if (mounted && _aiResult != null) {
        setState(() {
          _aiResult = _aiResult!.copyWithDisabled(suspect.folderPath);
        });
      }
      await widget.onRefreshParent();
      await _refreshLogs();
    } catch (e) {
      widget.onToast(l10n.couldNotDisable(formatRpcError(e, l10n)));
    }
  }

  Future<void> _copyReport() async {
    LauncherApi.instance.haptic('confirm');
    final report = _diag?.redactedReport ?? _lines.map((l) => l.text).join('\n');
    try {
      await LauncherApi.instance.system.copyText(report);
      widget.onToast(l10n.logCopied);
    } catch (e) {
      widget.onToast(l10n.copyFailed(formatRpcError(e, l10n)));
    }
  }

  Future<void> _copyLine(String line) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.copyText(line);
      widget.onToast(l10n.lineCopied);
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
        ? l10n.readingLastSession
        : hasErrors
            ? l10n.logCounts(_errorCount, _warnCount)
            : (_totalLines > 5 ? l10n.noModErrorsLastSession : l10n.noRecentLog);

    return GlassSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tintColor: hasErrors
          ? cs.errorContainer.withValues(alpha: 0.35)
          : (_totalLines > 5 && _warnCount == 0 ? semantic.successContainer.withValues(alpha: 0.55) : null),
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
                      l10n.logLineCount(_totalLines),
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.copyRedactedLog,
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
      buttonLabel = l10n.analyzingRedactedLog;
    } else if (!hasKey) {
      buttonLabel = l10n.aiSetupRequired;
    } else if (!_aiState.hasLog) {
      buttonLabel = l10n.noLogToAnalyze;
    } else if (hasCached) {
      buttonLabel = l10n.logAlreadyAnalyzed;
    } else {
      buttonLabel = l10n.analyzeWithAi;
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
              Expanded(
                child: Text(
                  l10n.aiTroubleshooting,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (hasKey)
                Flexible(
                  child: _Pill(
                    label: hasCached ? l10n.cached : _aiState.config.model,
                    bg: hasCached ? semantic.successContainer : cs.primaryContainer,
                    fg: hasCached ? semantic.onSuccessContainer : cs.onPrimaryContainer,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canRunNow ? _runAiApiDiagnosis : null,
              icon: _aiRunning
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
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
                  title: l10n.doubao,
                  onTap: () => _openAiDiagnosis('doubao', l10n.doubao),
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
              Expanded(
                child: Text(
                  l10n.aiFindings,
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
              l10n.suspectedMods(result.suspects.length),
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
                        l10n.suggestion(suspect.action),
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
                            label: Text(l10n.findMod, style: TextStyle(fontSize: 12)),
                          ),
                          if (suspect.enabled)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              onPressed: () => _disableSuspectMod(suspect),
                              icon: const Icon(Icons.block_rounded, size: 15),
                              label: Text(l10n.disableMod, style: TextStyle(fontSize: 12)),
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
              l10n.recommendedSteps,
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

    return SubPageScaffold(
      title: l10n.logsAndTroubleshooting,
      maxWidth: 920,
      onRefresh: _refreshLogs,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Compact Log Health Summary
          _buildOverviewCard(cs, semantic),
          const SizedBox(height: 12),

          // 2. AI Smart Diagnosis (BYOK cached + Native Doubao / DeepSeek)
          _buildAiCardSection(cs, isDark, semantic),
          const SizedBox(height: 14),

          // 3. Local Chinese Error Translation Cards
          if (_issues.isNotEmpty) ...[
            SectionHeader(title: l10n.localChecks(_issues.length)),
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
                              color: issue.severity == 'error' ? cs.error : semantic.warning,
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
                                l10n.howToFix(issue.suggestion),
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
                                      label: Text(l10n.viewMod),
                                    ),
                                    if (issue.canDisableMod)
                                      FilledButton.tonal(
                                        onPressed: () => _disableFaultyMod(issue),
                                        child: Text(l10n.disableFaultyMod),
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
              SectionHeader(
                title: l10n.logDetails,
                trailing: Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Pill(
                          label: l10n.errorCount(_errorCount),
                          bg: _errorCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                          fg: _errorCount > 0 ? cs.onErrorContainer : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        _Pill(
                          label: l10n.warningCount(_warnCount),
                          bg: _warnCount > 0 ? semantic.warningContainer : cs.surfaceContainerHighest,
                          fg: _warnCount > 0 ? semantic.onWarningContainer : cs.onSurfaceVariant,
                        ),
                        if (_totalLines > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '$_matchedLines/$_totalLines',
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'all', label: Text(l10n.all, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ButtonSegment(value: 'error', label: Text(l10n.errors, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ButtonSegment(value: 'warn', label: Text(l10n.warnings, maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
                selected: {_level},
                onSelectionChanged: (sel) {
                  final next = sel.first;
                  if (_level == next) return;
                  LauncherApi.instance.haptic();
                  setState(() => _level = next);
                  _refreshLogs();
                },
              ),
              const SizedBox(height: 10),
              GlassSurfaceCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 22,
                tintColor: cs.surfaceContainerLowest,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                      child: Text(
                        l10n.holdALineToCopy,
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 220, maxHeight: 460),
                      child: _lines.isEmpty
                          ? Center(
                              child: Text(
                                _loading ? l10n.readingSmapiLog : l10n.noMatchingLogEntries,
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
        );
  }
}
