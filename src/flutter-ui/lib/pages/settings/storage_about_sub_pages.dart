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

class _StorageSubPageState extends State<_StorageSubPage> with LocalizedState<_StorageSubPage> {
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

  Future<void> _clearCache() async {
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.clearCache();
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast(l10n.cacheCleared);
    } catch (e) {
      widget.onToast(l10n.cleanupFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetClone() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.repairGameFiles),
        content: Text(l10n.repairGameDetail),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.rebuild)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.resetCloneState();
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast(l10n.gameFilesReset);
    } catch (e) {
      widget.onToast(l10n.actionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _storage;
    return SubPageScaffold(
      title: l10n.storageAndCleanup,
      onRefresh: _reloadStorage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.appStorage, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                InfoLine(label: l10n.gameFiles, value: formatBytes(s?.assembliesBytes ?? 0)),
                InfoLine(label: l10n.graphicsAndAudio, value: formatBytes(s?.assetsBytes ?? 0)),
                InfoLine(label: l10n.installedMods, value: formatBytes(s?.modsBytes ?? 0)),
                InfoLine(label: l10n.compatibilityPatches, value: formatBytes(s?.modFixesBytes ?? 0)),
                InfoLine(label: l10n.gameSaves, value: formatBytes(s?.savesBytes ?? 0)),
                InfoLine(label: l10n.backupFiles, value: formatBytes(s?.backupsBytes ?? 0)),
                InfoLine(label: l10n.temporaryCache, value: formatBytes(s?.cacheBytes ?? 0)),
                const Divider(height: 18),
                InfoLine(label: l10n.location, value: s?.activeDataRoot ?? '-', mono: true),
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
                  label: Text(l10n.clearCache),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _resetClone,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.repairGameFiles),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AboutSubPage extends StatefulWidget {
  final GameStatus? status;
  final OnlineLauncherInfo? initialUpdateInfo;
  final ValueChanged<OnlineLauncherInfo?>? onUpdateChecked;
  final Future<void> Function()? onRefresh;
  final void Function(String msg) onToast;
  final VoidCallback? onStartGuide;

  const _AboutSubPage({
    required this.status,
    this.initialUpdateInfo,
    this.onUpdateChecked,
    this.onRefresh,
    required this.onToast,
    this.onStartGuide,
  });

  @override
  State<_AboutSubPage> createState() => _AboutSubPageState();
}

class _AboutSubPageState extends State<_AboutSubPage> with LocalizedState<_AboutSubPage> {
  OnlineLauncherInfo? _updateInfo;
  bool _checkingUpdate = false;
  bool _exportingDiag = false;
  bool _isBetaChannel = false;
  bool _updatingBetaChannel = false;
  int _iconTapCount = 0;
  DateTime? _lastIconTap;

  @override
  void initState() {
    super.initState();
    _updateInfo = widget.initialUpdateInfo;
    _loadBetaChannelStatus();
  }

  Future<void> _loadBetaChannelStatus() async {
    final isBeta = await LauncherApi.instance.smapi.getIsBetaChannel();
    if (mounted) {
      setState(() => _isBetaChannel = isBeta);
    }
  }

  void _onAppIconTap() {
    LauncherApi.instance.haptic();
    if (_isBetaChannel) {
      _showBetaManageDialog();
      return;
    }
    final now = DateTime.now();
    if (_lastIconTap == null || now.difference(_lastIconTap!) > const Duration(seconds: 2)) {
      _iconTapCount = 1;
    } else {
      _iconTapCount += 1;
    }
    _lastIconTap = now;

    const requiredTaps = 5;
    if (_iconTapCount >= requiredTaps) {
      _iconTapCount = 0;
      _showBetaPasscodeDialog();
    } else if (_iconTapCount >= 3) {
      widget.onToast(l10n.betaTapRemaining(requiredTaps - _iconTapCount));
    }
  }

  Future<void> _showBetaPasscodeDialog() async {
    final controller = TextEditingController();
    String? errorText;
    bool submitting = false;

    final unlocked = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final cs = Theme.of(dialogCtx).colorScheme;
          Future<void> submitPasscode() async {
            if (submitting) return;
            final code = controller.text.trim();
            if (code.isEmpty) {
              setDialogState(() => errorText = l10n.betaPasscodeEmpty);
              return;
            }
            setDialogState(() {
              submitting = true;
              errorText = null;
            });
            try {
              await LauncherApi.instance.smapi.unlockBetaChannel(code);
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
            } catch (e) {
              if (dialogCtx.mounted) {
                setDialogState(() {
                  submitting = false;
                  errorText = formatRpcError(e, l10n);
                });
              }
            }
          }

          return AlertDialog(
            title: Text(l10n.betaChannelTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.betaChannelDesc,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.45),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  autofocus: true,
                  enabled: !submitting,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => submitPasscode(),
                  decoration: InputDecoration(
                    labelText: l10n.betaPasscodeLabel,
                    hintText: l10n.betaPasscodeHint,
                    errorText: errorText,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(dialogCtx).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: submitting ? null : submitPasscode,
                child: submitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary),
                      )
                    : Text(l10n.betaUnlockAction),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();

    if (unlocked == true && mounted) {
      setState(() => _isBetaChannel = true);
      widget.onToast(l10n.betaChannelUnlocked);
      await _checkForUpdates();
      if (mounted) widget.onRefresh?.call();
    }
  }

  Future<void> _showBetaManageDialog() async {
    final exit = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.betaChannelActiveTitle),
        content: Text(l10n.betaChannelExitConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.betaExitAction),
          ),
        ],
      ),
    );
    if (exit == true && mounted) {
      await _exitBetaChannel();
    }
  }

  Future<void> _exitBetaChannel() async {
    if (_updatingBetaChannel) return;
    setState(() => _updatingBetaChannel = true);
    try {
      await LauncherApi.instance.smapi.exitBetaChannel();
      if (!mounted) return;
      setState(() {
        _isBetaChannel = false;
        _updateInfo = null;
      });
      widget.onUpdateChecked?.call(null);
      widget.onToast(l10n.betaChannelExited);
      if (mounted) widget.onRefresh?.call();
    } catch (e) {
      if (mounted) widget.onToast(formatRpcError(e, l10n));
    } finally {
      if (mounted) setState(() => _updatingBetaChannel = false);
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    LauncherApi.instance.haptic();
    setState(() => _checkingUpdate = true);
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      if (!mounted) return;
      final info = reg?.launcher;
      setState(() => _updateInfo = info);
      widget.onUpdateChecked?.call(info);

      if (info == null) {
        widget.onToast(l10n.upToDate);
        return;
      }
      if (info.hasUpdate) {
        await showLauncherUpdateDialog(
          context,
          info: info,
          allowIgnore: false,
          onToast: widget.onToast,
        );
      } else {
        final ver = widget.status?.launcherVersion.isNotEmpty == true
            ? widget.status!.launcherVersion
            : (info.version.isNotEmpty ? info.version : kCurrentReleaseVersion);
        widget.onToast(l10n.upToDateVersion(ver));
      }
    } catch (e) {
      if (!mounted) return;
      widget.onToast(l10n.updateCheckFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _exportDiagnosticBundle() async {
    if (_exportingDiag) return;
    LauncherApi.instance.haptic();
    setState(() => _exportingDiag = true);
    try {
      final fileName = await LauncherApi.instance.system.exportDiagnosticBundle();
      if (!mounted) return;
      widget.onToast(
        fileName.isNotEmpty ? l10n.namedReportReady(fileName) : l10n.reportReady,
      );
    } catch (e) {
      if (!mounted) return;
      widget.onToast(l10n.couldNotExportReport(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _exportingDiag = false);
    }
  }

  Future<void> _openExternalUrl(String url, String label) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openUrl(url);
    } catch (e) {
      widget.onToast(l10n.couldNotOpen(label, formatRpcError(e, l10n)));
    }
  }

  void _showDonateSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _DonateSheet(onToast: widget.onToast),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = widget.status;
    final launcherVer = (status?.launcherVersion ?? '').isNotEmpty
        ? status!.launcherVersion
        : kCurrentReleaseVersion;
    final hasUpdate = _updateInfo?.hasUpdate == true;

    return SubPageScaffold(
      title: l10n.about,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
              GlassSurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _onAppIconTap,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: cs.primary.withValues(alpha: 0.16),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset(
                            'assets/icons/app_icon.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'ReSDW Launcher',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                        ),
                        if (_isBetaChannel)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.tertiaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'BETA',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: cs.onTertiaryContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.launcherVersion(launcherVer),
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 8),
                    InfoLine(
                      label: l10n.appVersion,
                      value: 'v$launcherVer',
                    ),
                    InfoLine(
                      label: l10n.smapiVersion,
                      value: (status?.smapiVersion ?? '').isNotEmpty
                          ? 'v${status!.smapiVersion}'
                          : (status?.smapiInstalled == true ? l10n.installed : l10n.notInstalled),
                    ),
                    InfoLine(
                      label: l10n.supportedGame,
                      value: (status?.minSupportedGameVersion ?? '').isNotEmpty
                          ? l10n.supportedVersion(status!.minSupportedGameVersion)
                          : l10n.gameTitle,
                    ),
                    if (_isBetaChannel) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: cs.tertiaryContainer.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.science_rounded, size: 18, color: cs.onTertiaryContainer),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.betaChannelBanner,
                                style: TextStyle(fontSize: 12.5, color: cs.onTertiaryContainer),
                              ),
                            ),
                            TextButton(
                              onPressed: _updatingBetaChannel ? null : _showBetaManageDialog,
                              style: TextButton.styleFrom(
                                foregroundColor: cs.onTertiaryContainer,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(l10n.betaExitAction),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: hasUpdate
                              ? FilledButton.icon(
                                  onPressed: _checkingUpdate
                                      ? null
                                      : () => showLauncherUpdateDialog(
                                            context,
                                            info: _updateInfo!,
                                            allowIgnore: false,
                                            onToast: widget.onToast,
                                          ),
                                  icon: const Icon(Icons.system_update_rounded, size: 18),
                                  label: Text(l10n.updateToV(_updateInfo!.version)),
                                )
                              : FilledButton.tonalIcon(
                                  onPressed: _checkingUpdate ? null : _checkForUpdates,
                                  icon: _checkingUpdate
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.update_rounded, size: 18),
                                  label: Text(_checkingUpdate ? l10n.checking : l10n.checkForUpdates),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              LauncherApi.instance.haptic();
                              showCurrentChangelogDialog(
                                context,
                                activeVersion: launcherVer,
                                activeVersionCode: status?.launcherVersionCode,
                                onlineInfo: _updateInfo,
                              );
                            },
                            icon: const Icon(Icons.article_outlined, size: 18),
                            label: Text(l10n.releaseNotes),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.onStartGuide != null) ...[
                const SizedBox(height: 14),
                HubNavigationTile(
                  icon: Icons.explore_outlined,
                  iconBg: cs.primaryContainer,
                  iconColor: cs.onPrimaryContainer,
                  title: l10n.starterGuideTitle,
                  subtitle: l10n.starterGuideSubtitle,
                  onTap: () {
                    LauncherApi.instance.haptic();
                    Navigator.of(context).pop();
                    widget.onStartGuide?.call();
                  },
                ),
              ],
              const SizedBox(height: 14),
              GlassSurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.developerAndCommunity, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    _AboutLinkRow(
                      icon: Icons.person_outline_rounded,
                      iconBg: cs.primaryContainer,
                      iconFg: cs.onPrimaryContainer,
                      title: l10n.author(l10n.authorName),
                      subtitle: l10n.authorRole,
                    ),
                    const Divider(height: 16),
                    _AboutLinkRow(
                      icon: Icons.forum_outlined,
                      iconBg: cs.secondaryContainer,
                      iconFg: cs.onSecondaryContainer,
                      title: l10n.qqBetaGroup,
                      subtitle: l10n.betaGroupHint,
                      onTap: () => _openExternalUrl(kQqGroupInviteUrl, l10n.qqGroupLink),
                    ),
                    const Divider(height: 16),
                    _AboutLinkRow(
                      icon: Icons.code_rounded,
                      iconBg: cs.tertiaryContainer,
                      iconFg: cs.onTertiaryContainer,
                      title: 'GitHub',
                      subtitle: l10n.githubHint,
                      onTap: () => _openExternalUrl(kAuthorGithubUrl, l10n.githubProfile),
                    ),
                    const Divider(height: 16),
                    _AboutLinkRow(
                      icon: Icons.volunteer_activism_outlined,
                      iconBg: cs.errorContainer,
                      iconFg: cs.onErrorContainer,
                      title: l10n.supportDevelopment,
                      subtitle: l10n.supportDevelopmentHint,
                      onTap: () {
                        LauncherApi.instance.haptic();
                        _showDonateSheet(context);
                      },
                      trailing: Icon(Icons.chevron_right_rounded, size: 20, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.feedbackAndDiagnostics, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      l10n.diagnosticsHint,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: _exportingDiag ? null : _exportDiagnosticBundle,
                        icon: _exportingDiag
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.bug_report_outlined, size: 18),
                        label: Text(_exportingDiag ? l10n.preparingReport : l10n.exportDiagnosticReport),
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
                    Text(l10n.credits, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(
                      l10n.creditsDetail,
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
  }
}

class _AboutLinkRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _AboutLinkRow({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconFg, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            Icon(Icons.open_in_new_rounded, size: 17, color: cs.onSurfaceVariant),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: row,
    );
  }
}

class _DonateSheet extends StatefulWidget {
  final void Function(String msg) onToast;

  const _DonateSheet({required this.onToast});

  @override
  State<_DonateSheet> createState() => _DonateSheetState();
}

class _DonateSheetState extends State<_DonateSheet> with LocalizedState<_DonateSheet> {
  String _channel = 'alipay';
  bool _busy = false;

  Future<void> _openAlipay() async {
    if (_busy) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final openedApp = await LauncherApi.instance.system.openAlipayDonate(kAlipayDonateQrUrl);
      if (!mounted) return;
      widget.onToast(openedApp ? l10n.donateAlipayOpened : l10n.donateAlipayFallback);
    } catch (e) {
      if (!mounted) return;
      widget.onToast(l10n.donateActionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveImage({required bool openWeChatScan}) async {
    if (_busy) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final isAlipay = _channel == 'alipay';
      final assetPath = isAlipay ? 'assets/donate/alipay.jpg' : 'assets/donate/wechat.png';
      final fileName = isAlipay ? 'ReSDW_Alipay_Donate.jpg' : 'ReSDW_WeChat_Donate.png';
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final res = await LauncherApi.instance.system.saveDonateImage(
        base64Data: base64Encode(bytes),
        fileName: fileName,
        openWeChatScan: openWeChatScan,
      );
      if (!mounted) return;
      if (openWeChatScan) {
        widget.onToast(res.openedApp ? l10n.donateWeChatOpened : l10n.donateWeChatSavedOnly);
      } else {
        widget.onToast(l10n.donateQrSaved);
      }
    } catch (e) {
      if (!mounted) return;
      widget.onToast(l10n.donateActionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isAlipay = _channel == 'alipay';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, sheetBottomPadding(context, extra: 20)),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.volunteer_activism_rounded, size: 21, color: cs.onErrorContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.supportDevelopment,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.donateSubtitle,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 'alipay',
                      icon: const Icon(Icons.account_balance_wallet_outlined, size: 17),
                      label: AutoMarqueeText(l10n.donateAlipay),
                    ),
                    ButtonSegment(
                      value: 'wechat',
                      icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                      label: AutoMarqueeText(l10n.donateWeChat),
                    ),
                  ],
                  selected: {_channel},
                  onSelectionChanged: (sel) {
                    LauncherApi.instance.haptic();
                    setState(() => _channel = sel.first);
                  },
                ),
              ),
              const SizedBox(height: 14),
              GlassSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            isAlipay ? 'assets/donate/alipay.jpg' : 'assets/donate/wechat.png',
                            height: 220,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAlipay ? l10n.donateAlipayHint : l10n.donateWeChatHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.45),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : (isAlipay ? _openAlipay : () => _saveImage(openWeChatScan: true)),
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              isAlipay ? Icons.open_in_new_rounded : Icons.qr_code_scanner_rounded,
                              size: 18,
                            ),
                      label: Text(isAlipay ? l10n.donateOpenAlipay : l10n.donateSaveAndOpenWeChat),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _saveImage(openWeChatScan: false),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(l10n.donateSaveQr),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.donateDisclaimer,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

