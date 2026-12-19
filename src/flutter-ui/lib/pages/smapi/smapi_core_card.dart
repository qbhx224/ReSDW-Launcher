part of '../smapi_page.dart';

class _SmapiCoreHeroCard extends StatefulWidget {
  final GameStatus? status;
  final int enabledFixes;
  final int totalFixes;
  final bool smapiUpdateAvailable;
  final String latestSmapiVersion;
  final VoidCallback onResetClone;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _SmapiCoreHeroCard({
    required this.status,
    required this.enabledFixes,
    required this.totalFixes,
    this.smapiUpdateAvailable = false,
    this.latestSmapiVersion = '',
    required this.onResetClone,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_SmapiCoreHeroCard> createState() => _SmapiCoreHeroCardState();
}

class _SmapiCoreHeroCardState extends State<_SmapiCoreHeroCard> with LocalizedState<_SmapiCoreHeroCard> {
  bool _checking = false;
  bool _downloading = false;
  int _progress = 0;
  String _progressMsg = '';
  StreamSubscription<NativeEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = LauncherApi.instance.events.listen((ev) {
      if (ev.name == 'downloadProgress' && ev.payload['targetId'] == 'smapi' && mounted) {
        setState(() {
          _progress = (ev.payload['percent'] as num?)?.toInt() ?? _progress;
          _progressMsg = (ev.payload['message'] ?? '').toString();
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _checkAndUpdateSmapi() async {
    if (_checking || _downloading) return;
    LauncherApi.instance.haptic();
    final smapiInstalled = widget.status?.smapiInstalled == true;

    setState(() {
      _checking = true;
      _progressMsg = l10n.checkingOnlineVersion;
    });

    OnlineSmapiInfo? remoteSmapi;
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      remoteSmapi = reg?.smapi;
    } catch (e) {
      widget.onToast(l10n.updateCheckFailed(formatRpcError(e, l10n)));
      if (mounted) {
        setState(() {
          _checking = false;
          _progressMsg = '';
        });
      }
      return;
    } finally {
      if (mounted) setState(() => _checking = false);
    }

    if (!mounted) return;
    if (remoteSmapi == null || remoteSmapi.version.isEmpty) {
      widget.onToast(l10n.couldNotFetchSmapiVersion);
      return;
    }

    final sizeStr = formatBytes(remoteSmapi.sizeBytes, hideZero: true, mbDecimals: 2);
    final sizeLabel = sizeStr.isNotEmpty ? l10n.downloadSize(sizeStr) : '';
    final notes = remoteSmapi.changelog.isNotEmpty ? l10n.releaseChanges(remoteSmapi.changelog) : '';

    // Not installed yet -> confirm cloud version and download
    if (!smapiInstalled || remoteSmapi.status == 'not_installed') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.downloadSmapi),
          content: SingleChildScrollView(
            child: Text(
              l10n.downloadSmapiDetail(remoteSmapi!.version, sizeLabel, notes),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.downloadNow)),
          ],
        ),
      );
      if (ok == true) await _downloadLatestSmapi();
      return;
    }

    // Already up to date -> inform user, do NOT download automatically
    if (remoteSmapi.status == 'up_to_date') {
      final reinstall = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.latestVersionInstalled),
          content: Text(
            l10n.smapiUpToDateDetail(remoteSmapi!.installedVersion.isNotEmpty ? remoteSmapi.installedVersion : remoteSmapi.version, remoteSmapi.version),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.ok)),
            FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.downloadAgain)),
          ],
        ),
      );
      if (reinstall == true) await _downloadLatestSmapi();
      return;
    }

    // Newer cloud version available -> show version diff and let user confirm
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.smapiUpdateAvailable),
        content: SingleChildScrollView(
          child: Text(
            l10n.smapiUpdateDetail(remoteSmapi!.installedVersion, remoteSmapi.version, sizeLabel, notes),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.skipUpdate)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.updateNow)),
        ],
      ),
    );
    if (confirm == true) await _downloadLatestSmapi();
  }

  Future<void> _downloadLatestSmapi() async {
    if (_downloading) return;
    LauncherApi.instance.haptic('confirm');
    setState(() {
      _downloading = true;
      _progress = 5;
      _progressMsg = l10n.connecting;
    });
    try {
      final ver = await LauncherApi.instance.smapi.installOnlineSmapi();
      widget.onToast(ver.isNotEmpty ? l10n.installedSmapiV(ver) : l10n.smapiInstalled);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.downloadFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _progress = 0;
          _progressMsg = '';
        });
      }
    }
  }

  Future<void> _importLocalSmapi() async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.smapi.pickAndImportSmapi();
    } catch (e) {
      widget.onToast(l10n.cannotOpenFilePicker(formatRpcError(e, l10n)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = widget.status;
    final smapiInstalled = status?.smapiInstalled == true;
    final badgeText = !smapiInstalled
        ? l10n.notInstalled
        : (status?.cloneReady == true ? l10n.ready : l10n.installed);
    final badgeBg = !smapiInstalled
        ? cs.errorContainer
        : (status?.cloneReady == true ? cs.primaryContainer : cs.secondaryContainer);
    final badgeFg = !smapiInstalled
        ? cs.onErrorContainer
        : (status?.cloneReady == true ? cs.onPrimaryContainer : cs.onSecondaryContainer);

    return GlassSurfaceCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 22,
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
                child: Icon(Icons.memory_rounded, color: cs.onPrimaryContainer, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (status?.smapiVersion ?? '').isNotEmpty
                          ? 'SMAPI v${status!.smapiVersion}'
                          : l10n.smapiModLoader,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      smapiInstalled ? l10n.smapiInstalledHint : l10n.smapiMissingHint,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: badgeFg),
                ),
              ),
            ],
          ),
          if (_downloading) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _progressMsg.isNotEmpty ? _progressMsg : l10n.downloadingSmapi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: cs.primary),
                  ),
                ),
                Text(
                  '$_progress%',
                  style: TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: cs.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (_progress.clamp(3, 100)) / 100.0, minHeight: 6),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          InfoLine(
            label: l10n.gameVersion,
            value: status?.gameInstalled == true ? status!.gameVersion : l10n.notFound,
          ),
          InfoLine(
            label: l10n.compatibilityPatches,
            value: l10n.patchesEnabled(widget.enabledFixes, widget.totalFixes),
          ),
          InfoLine(
            label: l10n.androidApi,
            value: status != null ? 'Android (API ${status.androidApi})' : '-',
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SmapiActionTile(
                    icon: smapiInstalled
                        ? Icons.system_update_alt_rounded
                        : Icons.cloud_download_outlined,
                    label: _checking
                        ? l10n.checking
                        : !smapiInstalled
                            ? l10n.getSmapi
                            : (widget.smapiUpdateAvailable ? l10n.updateAvailable : l10n.checkForUpdates),
                    emphasized: true,
                    prominent: !smapiInstalled,
                    showBadge: smapiInstalled && widget.smapiUpdateAvailable,
                    disabled: _checking || _downloading,
                    onTap: _checkAndUpdateSmapi,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmapiActionTile(
                    icon: Icons.folder_zip_outlined,
                    label: l10n.importZip,
                    disabled: _checking || _downloading,
                    onTap: _importLocalSmapi,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmapiActionTile(
                    icon: Icons.build_outlined,
                    label: l10n.repair,
                    disabled: _checking || _downloading,
                    onTap: widget.onResetClone,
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

class _SmapiActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool emphasized;
  final bool prominent;
  final bool showBadge;
  final bool disabled;
  final VoidCallback onTap;

  const _SmapiActionTile({
    required this.icon,
    required this.label,
    this.emphasized = false,
    this.prominent = false,
    this.showBadge = false,
    this.disabled = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final Color bg;
    final Color fg;
    if (prominent) {
      bg = cs.primary;
      fg = cs.onPrimary;
    } else if (emphasized) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else {
      bg = cs.surfaceContainerHigh;
      fg = cs.onSurface;
    }

    final inner = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              showBadge
                  ? Badge(
                      smallSize: 7,
                      child: Icon(icon, size: 20, color: fg),
                    )
                  : Icon(icon, size: 20, color: fg),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: inner,
      ),
    );
  }
}

