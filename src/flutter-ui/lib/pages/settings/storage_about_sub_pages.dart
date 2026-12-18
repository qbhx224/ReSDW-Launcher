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
  final void Function(String msg) onToast;

  const _AboutSubPage({
    required this.status,
    this.initialUpdateInfo,
    this.onUpdateChecked,
    required this.onToast,
  });

  @override
  State<_AboutSubPage> createState() => _AboutSubPageState();
}

class _AboutSubPageState extends State<_AboutSubPage> with LocalizedState<_AboutSubPage> {
  OnlineLauncherInfo? _updateInfo;
  bool _checkingUpdate = false;
  bool _exportingDiag = false;

  @override
  void initState() {
    super.initState();
    _updateInfo = widget.initialUpdateInfo;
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

  Future<void> _copyExternalUrl(String url, String label) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.copyText(url);
      widget.onToast(l10n.copied(label));
    } catch (e) {
      widget.onToast(l10n.copyFailed(formatRpcError(e, l10n)));
    }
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
                    Container(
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
                    const SizedBox(height: 12),
                    const Text(
                      'ReSDW Launcher',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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
                      trailing: IconButton(
                        tooltip: l10n.copyInviteLink,
                        icon: Icon(Icons.copy_rounded, size: 18, color: cs.onSurfaceVariant),
                        onPressed: () => _copyExternalUrl(kQqGroupInviteUrl, l10n.qqGroupLink),
                      ),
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

