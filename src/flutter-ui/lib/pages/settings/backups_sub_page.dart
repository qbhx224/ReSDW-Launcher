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

class _BackupsSubPageState extends State<_BackupsSubPage> {
  List<BackupListItem>? _backups;
  String _typeFilter = 'all'; // all | save | mod
  bool _loading = false;
  bool _busy = false;
  int _listRequest = 0;

  @override
  void initState() {
    super.initState();
    _backups = widget.initialBackups;
    if (_backups == null) _reload();
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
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
        title: const Text('恢复备份'),
        content: Text('将把「${bk.name}」（${bk.type == 'mod' ? '模组' : '存档'}）恢复到当前列表中，是否继续？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('立即恢复')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final n = await LauncherApi.instance.saves.restoreBackup(bk.fileName, bk.type);
      widget.onToast('已恢复 $n 项内容');
      await widget.onDataRestored();
    } catch (e) {
      widget.onToast('恢复失败：${formatRpcError(e)}');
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
      widget.onToast('分享失败：${formatRpcError(e)}');
    }
  }

  Future<void> _delete(BackupListItem bk) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除备份'),
        content: Text('将永久删除备份「${bk.name}」(${_fmtSize(bk.sizeBytes)})，删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('永久删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteBackup(bk.fileName);
      widget.onToast('已删除备份 ${bk.name}');
      await _reload();
    } catch (e) {
      widget.onToast('删除失败：${formatRpcError(e)}');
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
    final filtered = backups.where((b) {
      if (_typeFilter == 'save') return b.type != 'mod';
      if (_typeFilter == 'mod') return b.type == 'mod';
      return true;
    }).toList();

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('备份管理', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: _backups == null ? Center(
          child: _loading
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: _reload,
                  child: const Text('重新读取备份'),
                ),
        ) : ResponsiveCenter(
          maxWidth: 820,
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final chip in [
                      ('all', '全部 (${backups.length})'),
                      ('save', '存档 ($saveCount)'),
                      ('mod', '模组 ($modCount)'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(chip.$2),
                          selected: _typeFilter == chip.$1,
                          onSelected: (_) {
                            LauncherApi.instance.haptic();
                            setState(() => _typeFilter = chip.$1);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const EmptyStateCard(
                  icon: Icons.backup_outlined,
                  title: '还没有备份记录',
                  subtitle: '在「Mod 管理」或「存档管理」里点击备份后，文件都会保存在这里，随时可以恢复。',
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
                                bk.type == 'mod' ? '模组' : '存档',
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
                          '${_fmtSize(bk.sizeBytes)}${bk.gameVersion.isNotEmpty ? ' · v${bk.gameVersion}' : ''} · ${bk.fileName}',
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
                                label: const Text('恢复', maxLines: 1, overflow: TextOverflow.ellipsis),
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
                                label: const Text('分享', maxLines: 1, overflow: TextOverflow.ellipsis),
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
          ),
        ),
      ),
    );
  }
}
