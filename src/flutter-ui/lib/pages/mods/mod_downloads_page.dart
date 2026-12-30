import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/launcher_api.dart';
import '../../l10n/l10n.dart';
import '../../utils/formatters.dart';
import '../../widgets/md3_components.dart';

class ModDownloadsPage extends StatefulWidget {
  final Future<void> Function() onModsChanged;
  final VoidCallback onOpenBrowser;
  final void Function(String msg) onToast;

  const ModDownloadsPage({
    super.key,
    required this.onModsChanged,
    required this.onOpenBrowser,
    required this.onToast,
  });

  @override
  State<ModDownloadsPage> createState() => _ModDownloadsPageState();
}

class _ModDownloadsPageState extends State<ModDownloadsPage> with LocalizedState<ModDownloadsPage> {
  ModDownloadsState _state = const ModDownloadsState(
    directoryDisplay: 'Download/ReSDW Downloads',
    isCustomDirectory: false,
    activeCount: 0,
    tasks: [],
  );
  bool _loading = true;
  final Set<String> _installingIds = {};
  StreamSubscription<NativeEvent>? _eventSub;

  @override
  void initState() {
    super.initState();
    _load();
    _eventSub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'modDownloadsChanged') {
        setState(() {
          _state = ModDownloadsState.fromJson(ev.payload);
          _loading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await LauncherApi.instance.mods.getModDownloads();
      if (mounted) {
        setState(() {
          _state = s;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        widget.onToast(formatRpcError(e, l10n));
      }
    }
  }

  Future<void> _pickDirectory() async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.mods.pickModDownloadDirectory();
    } catch (e) {
      widget.onToast(formatRpcError(e, l10n));
    }
  }

  Future<void> _resetDirectory() async {
    LauncherApi.instance.haptic();
    try {
      final s = await LauncherApi.instance.mods.resetModDownloadDirectory();
      if (mounted) {
        setState(() => _state = s);
        widget.onToast(l10n.downloadDirReset);
      }
    } catch (e) {
      widget.onToast(formatRpcError(e, l10n));
    }
  }

  Future<void> _installTask(ModDownloadTask task, {String mode = 'auto'}) async {
    if (_installingIds.contains(task.id)) return;
    LauncherApi.instance.haptic('confirm');
    setState(() => _installingIds.add(task.id));
    try {
      final res = await LauncherApi.instance.mods.installModDownload(task.id, mode: mode);
      if (!mounted) return;
      final pending = (res['pendingTranslations'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (pending.isNotEmpty) {
        await _resolvePendingTranslations(pending);
      } else {
        final detail = (res['detail'] ?? '').toString().trim();
        final count = (res['itemCount'] as num?)?.toInt() ?? 1;
        widget.onToast(detail.isNotEmpty ? l10n.downloadInstalledDetail(detail) : l10n.downloadInstalledCount(task.fileName, count));
      }
      await widget.onModsChanged();
      await _load();
    } catch (e) {
      if (mounted) {
        widget.onToast(l10n.downloadInstallFailed(formatRpcError(e, l10n)));
      }
    } finally {
      if (mounted) setState(() => _installingIds.remove(task.id));
    }
  }

  Future<void> _resolvePendingTranslations(List<Map<String, dynamic>> pendingList) async {
    for (final item in pendingList) {
      if (!mounted) return;
      final pendingId = (item['pendingId'] ?? '').toString();
      final sourceName = (item['sourceName'] ?? '').toString();
      final candidates = (item['candidates'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (pendingId.isEmpty || candidates.isEmpty) continue;

      final selectedUid = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.selectTargetModForTranslation),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: candidates.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, idx) {
                final c = candidates[idx];
                final name = (c['displayName'] ?? c['uniqueId'] ?? '').toString();
                final uid = (c['uniqueId'] ?? '').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(uid, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(ctx, uid),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );

      if (selectedUid != null && selectedUid.isNotEmpty) {
        try {
          await LauncherApi.instance.mods.applyPendingTranslation(pendingId, selectedUid);
          if (mounted) widget.onToast(l10n.downloadInstalledDetail(sourceName));
        } catch (e) {
          if (mounted) widget.onToast(formatRpcError(e, l10n));
        }
      } else {
        await LauncherApi.instance.mods.cancelPendingTranslation(pendingId);
      }
    }
  }

  Future<void> _confirmRemoveTask(ModDownloadTask task) async {
    bool deleteFile = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.removeDownloadRecord),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(task.fileName),
              if (task.status == 'completed') ...[
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: deleteFile,
                  onChanged: (v) => setLocal(() => deleteFile = v == true),
                  title: Text(l10n.alsoDeleteDownloadedFile, style: const TextStyle(fontSize: 13.5)),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.delete),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    LauncherApi.instance.haptic();
    await LauncherApi.instance.mods.removeModDownload(task.id, deleteFile: deleteFile);
    await _load();
  }

  Future<void> _confirmClearCompleted() async {
    bool deleteFiles = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.clearCompletedDownloads),
          content: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: deleteFiles,
            onChanged: (v) => setLocal(() => deleteFiles = v == true),
            title: Text(l10n.alsoDeleteDownloadedFiles, style: const TextStyle(fontSize: 13.5)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.clear)),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    LauncherApi.instance.haptic();
    await LauncherApi.instance.mods.clearCompletedModDownloads(deleteFiles: deleteFiles);
    await _load();
  }

  String _formatSpeed(int bytesPerSec) {
    if (bytesPerSec <= 0) return '';
    return '${formatBytes(bytesPerSec)}/s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hPad = Responsive.hPad(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasClearable = _state.tasks.any((t) => t.status == 'completed' || t.status == 'failed' || t.status == 'cancelled');

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: BackButton(
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                SystemNavigator.pop();
              }
            },
          ),
          title: AutoMarqueeText(
            l10n.modDownloadsTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (hasClearable) ...[
              HeaderActionButton(
                icon: Icons.cleaning_services_outlined,
                tooltip: l10n.clearCompletedDownloads,
                onPressed: _confirmClearCompleted,
              ),
              const SizedBox(width: 14),
            ],
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 32 + bottomInset),
                  children: [
                    ResponsiveCenter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildStorageCard(cs),
                          const SizedBox(height: 12),
                          if (_state.tasks.isEmpty) ...[
                            EmptyStateCard(
                              icon: Icons.download_for_offline_outlined,
                              title: l10n.noModDownloadsYet,
                              subtitle: l10n.noModDownloadsHint,
                            ),
                            const SizedBox(height: 14),
                            Center(
                              child: FilledButton.icon(
                                onPressed: () {
                                  if (Navigator.of(context).canPop()) {
                                    Navigator.pop(context);
                                  }
                                  widget.onOpenBrowser();
                                },
                                icon: const Icon(Icons.travel_explore_rounded, size: 18),
                                label: Text(l10n.browseModsOnline),
                              ),
                            ),
                          ] else
                            for (final task in _state.tasks) ...[
                              _buildTaskCard(cs, task),
                              const SizedBox(height: 10),
                            ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStorageCard(ColorScheme cs) {
    return GlassSurfaceCard(
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.folder_outlined, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.downloadSaveLocation,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _state.directoryDisplay,
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                if (_state.isCustomDirectory)
                  TextButton(
                    onPressed: _resetDirectory,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      minimumSize: const Size(0, 38),
                    ),
                    child: Text(l10n.resetDefaultDir, style: const TextStyle(fontSize: 13)),
                  ),
                FilledButton.tonalIcon(
                  onPressed: _pickDirectory,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    minimumSize: const Size(0, 38),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 17),
                  label: Text(l10n.changeDirectory, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(ColorScheme cs, ModDownloadTask task) {
    final isDownloading = task.status == 'downloading';
    final isQueued = task.status == 'queued';
    final isCompleted = task.status == 'completed';
    final isFailed = task.status == 'failed';
    final isCancelled = task.status == 'cancelled';
    final isInstalling = _installingIds.contains(task.id);

    String statusLine;
    Color statusColor = cs.onSurfaceVariant;
    if (isDownloading) {
      final dl = formatBytes(task.downloadedBytes);
      final total = task.totalBytes > 0 ? ' / ${formatBytes(task.totalBytes)}' : '';
      final speed = _formatSpeed(task.speedBytesPerSec);
      statusLine = '${task.progressPercent}% · $dl$total${speed.isNotEmpty ? ' · $speed' : ''}';
      statusColor = cs.primary;
    } else if (isQueued) {
      statusLine = l10n.downloadStatusQueued;
      statusColor = cs.primary;
    } else if (isCompleted) {
      final size = formatBytes(task.totalBytes > 0 ? task.totalBytes : task.downloadedBytes);
      final path = task.savedDisplayPath.isNotEmpty ? task.savedDisplayPath : _state.directoryDisplay;
      statusLine = '${size.isNotEmpty ? '$size · ' : ''}$path';
    } else if (isFailed) {
      statusLine = task.error.isNotEmpty ? task.error : l10n.downloadStatusFailed;
      statusColor = cs.error;
    } else {
      statusLine = l10n.downloadStatusCancelled;
    }

    final isLargeText = MediaQuery.textScalerOf(context).scale(14) > 19;

    Widget buildTrailingActions() {
      if (isDownloading || isQueued) {
        return IconButton(
          tooltip: l10n.cancel,
          onPressed: () async {
            LauncherApi.instance.haptic();
            await LauncherApi.instance.mods.cancelModDownload(task.id);
          },
          icon: const Icon(Icons.close_rounded, size: 20),
        );
      }
      if (isCompleted) {
        return Wrap(
          spacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonal(
              onPressed: isInstalling ? null : () => _installTask(task, mode: 'auto'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: isInstalling
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.install, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              iconSize: 20,
              onSelected: (action) {
                if (action == 'portrait') {
                  _installTask(task, mode: 'mod_portrait');
                } else if (action == 'translation') {
                  _installTask(task, mode: 'mod_translation');
                } else if (action == 'mod') {
                  _installTask(task, mode: 'mod');
                } else if (action == 'delete') {
                  _confirmRemoveTask(task);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'portrait', child: Text(l10n.installAsPortraitPack)),
                PopupMenuItem(value: 'translation', child: Text(l10n.installAsTranslation)),
                PopupMenuItem(value: 'mod', child: Text(l10n.installAsStandardMod)),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(l10n.removeDownloadRecord, style: TextStyle(color: cs.error)),
                ),
              ],
            ),
          ],
        );
      }
      if (isFailed || isCancelled) {
        return Wrap(
          spacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonal(
              onPressed: () async {
                LauncherApi.instance.haptic();
                await LauncherApi.instance.mods.retryModDownload(task.id);
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 36),
              ),
              child: Text(l10n.retry, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: () => _confirmRemoveTask(task),
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: cs.onSurfaceVariant),
            ),
          ],
        );
      }
      return const SizedBox.shrink();
    }

    return GlassSurfaceCard(
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                isCompleted
                    ? Icons.archive_outlined
                    : (isFailed ? Icons.error_outline_rounded : Icons.downloading_rounded),
                size: 22,
                color: isFailed ? cs.error : (isCompleted ? cs.primary : cs.secondary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AutoMarqueeText(
                            task.fileName,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (task.installed) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.installed,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      statusLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: statusColor, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (!isLargeText) ...[
                const SizedBox(width: 6),
                buildTrailingActions(),
              ],
            ],
          ),
          if (isLargeText) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: buildTrailingActions(),
            ),
          ],
          if (isDownloading || isQueued) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: isDownloading && task.totalBytes > 0 ? (task.progressPercent.clamp(1, 100) / 100.0) : null,
                minHeight: 5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
