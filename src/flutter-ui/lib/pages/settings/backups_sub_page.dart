part of '../settings_page.dart';

class _BackupsSubPage extends StatefulWidget {
  final List<BackupListItem>? initialBackups;
  final void Function(List<BackupListItem> updated) onBackupsChanged;
  final Future<void> Function() onDataRestored;
  final void Function(String msg) onToast;

  const _BackupsSubPage({
    required this.initialBackups,
    required this.onBackupsChanged,
    required this.onDataRestored,
    required this.onToast,
  });

  @override
  State<_BackupsSubPage> createState() => _BackupsSubPageState();
}

class _BackupsSubPageState extends State<_BackupsSubPage> with LocalizedState<_BackupsSubPage> {
  List<BackupListItem>? _backups;
  String _typeFilter = 'save'; // save | mod
  bool _loading = false;
  bool _busy = false;
  int _listRequest = 0;

  @override
  void initState() {
    super.initState();
    _backups = widget.initialBackups;
    if (_backups == null) _reload();
  }

  Future<void> _reload() async {
    final request = ++_listRequest;
    final onBackupsChanged = widget.onBackupsChanged;
    if (mounted && _backups == null) setState(() => _loading = true);
    try {
      final loaded = await LauncherApi.instance.saves.listBackups();
      if (request != _listRequest) return;
      if (mounted) setState(() => _backups = loaded);
      onBackupsChanged(loaded);
    } catch (_) {
      // Keep the last loaded list available for retry.
    } finally {
      if (mounted && request == _listRequest && _loading) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _restore(BackupListItem bk) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.restoreBackup),
        content: Text(l10n.restoreBackupDetail(bk.name, bk.type == 'mod' ? l10n.modType : l10n.saveType)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.restoreNow)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final n = await LauncherApi.instance.saves.restoreBackup(bk.fileName, bk.type);
      widget.onToast(l10n.restoredItem(n));
      await widget.onDataRestored();
    } catch (e) {
      widget.onToast(l10n.restoreFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(BackupListItem bk) async {
    if (_busy) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.shareBackup(bk.fileName);
    } catch (e) {
      widget.onToast(l10n.couldNotShareBackup(formatRpcError(e, l10n)));
    }
  }

  Future<void> _delete(BackupListItem bk) async {
    if (_busy) return;
    final size = formatBytes(bk.sizeBytes, showBytes: false, kbDecimals: 0, mbDecimals: 2);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteBackup),
        content: Text(l10n.deleteBackupDetail(bk.name, size)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteForever),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteBackup(bk.fileName);
      widget.onToast(l10n.deletedBackup(bk.name));
      await _reload();
    } catch (e) {
      widget.onToast(l10n.couldNotDelete(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final backups = _backups ?? const <BackupListItem>[];
    final saveCount = backups.where((b) => b.type != 'mod').length;
    final modCount = backups.where((b) => b.type == 'mod').length;
    final filtered = backups
        .where((b) => _typeFilter == 'mod' ? b.type == 'mod' : b.type != 'mod')
        .toList();

    if (_backups == null) {
      return SubPageScaffold(
        title: l10n.backups,
        scrollable: false,
        child: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: _reload,
                  child: Text(l10n.reloadBackups),
                ),
        ),
      );
    }

    return SubPageScaffold(
      title: l10n.backups,
      onRefresh: _reload,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'save', label: Text(l10n.saveBackups(saveCount), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ButtonSegment(value: 'mod', label: Text(l10n.modBackups(modCount), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            selected: {_typeFilter},
            onSelectionChanged: (sel) {
              LauncherApi.instance.haptic();
              setState(() => _typeFilter = sel.first);
            },
          ),
          const SizedBox(height: 12),
              if (filtered.isEmpty)
                EmptyStateCard(
                  icon: Icons.backup_outlined,
                  title: l10n.noBackupsYet,
                  subtitle: l10n.noBackupsHint,
                )
              else
                for (final bk in filtered) ...[
                  GlassSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: bk.type == 'mod'
                                    ? cs.tertiaryContainer
                                    : cs.primaryContainer,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                bk.type == 'mod' ? l10n.mods : l10n.saves,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: bk.type == 'mod'
                                      ? cs.onTertiaryContainer
                                      : cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bk.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${formatBytes(bk.sizeBytes, showBytes: false, kbDecimals: 0, mbDecimals: 2)}'
                          '${bk.gameVersion.isNotEmpty ? ' · v${bk.gameVersion}' : ''} · ${bk.fileName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _busy ? null : () => _restore(bk),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.restore_rounded, size: 16),
                                label: Text(l10n.restore, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _busy ? null : () => _share(bk),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.ios_share_rounded, size: 16),
                                label: Text(l10n.share, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _busy ? null : () => _delete(bk),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cs.error,
                                side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                minimumSize: const Size(44, 40),
                              ),
                              child: const Icon(Icons.delete_outline_rounded, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
  }
}
