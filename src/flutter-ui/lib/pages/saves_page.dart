import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class SavesPage extends StatefulWidget {
  final List<SaveItem> saves;
  final List<BackupListItem> backups;
  final VoidCallback onRefresh;
  final void Function(String msg) onToast;

  const SavesPage({
    super.key,
    required this.saves,
    required this.backups,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<SavesPage> createState() => _SavesPageState();
}

class _SavesPageState extends State<SavesPage> {
  String _section = 'saves';
  final Set<String> _expanded = {};

  static const _seasonCn = {
    'spring': '春季',
    'summer': '夏季',
    'fall': '秋季',
    'winter': '冬季',
  };

  Future<void> _backupSave(String folderName) async {
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('backupSave', {'folderName': folderName});
      final path = res is Map ? res['backupPath']?.toString() : null;
      widget.onToast(path != null ? '已归档备份：$path' : '备份完成');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：$e');
    }
  }

  Future<void> _deleteSave(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除存档'),
        content: Text('将永久删除 ${save.farmName.isNotEmpty ? save.farmName : save.folderName}，建议先备份。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await NativeBridge.instance.call('deleteSave', {'folderName': save.folderName});
      widget.onToast('已删除存档');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  Future<void> _restoreBackup(BackupListItem bk) async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('restoreBackup', {
        'fileName': bk.fileName,
        'type': bk.type,
      });
      widget.onToast('已通过元数据校验并恢复：${bk.name}');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('恢复失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 16,
            20,
            bottomPad + 136,
          ),
          children: [
            ScreenHeader(
              title: '存档管理',
              subtitle: '共 ${widget.saves.length} 个本地存档 · ${widget.backups.length} 个备份快照',
              onRefresh: widget.onRefresh,
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'saves', label: Text('当前存档 (${widget.saves.length})')),
                ButtonSegment(value: 'backups', label: Text('备份快照 (${widget.backups.length})')),
              ],
              selected: {_section},
              onSelectionChanged: (s) {
                NativeBridge.instance.haptic();
                setState(() => _section = s.first);
              },
            ),
            const SizedBox(height: 14),
            if (_section == 'saves') ...[
              if (widget.saves.isEmpty)
                const EmptyStateCard(
                  icon: Icons.folder_outlined,
                  title: '尚未发现本地存档',
                  subtitle: '启动游戏创建新农场，或点击右下角 + 安全导入存档 ZIP（默认不覆盖已有进度）。',
                )
              else
                for (final s in widget.saves) ...[
                  _buildSaveCard(context, s),
                  const SizedBox(height: 12),
                ],
            ] else ...[
              if (widget.backups.isEmpty)
                const EmptyStateCard(
                  icon: Icons.archive_outlined,
                  title: '暂无备份快照',
                  subtitle: '在「当前存档」或「Mod 管理」点击一键备份后，带校验元数据的快照会归档于此。',
                )
              else
                for (final bk in widget.backups) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: bk.type == 'mod'
                                            ? cs.tertiaryContainer
                                            : cs.primaryContainer,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        bk.type == 'mod' ? '模组' : '存档',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: bk.type == 'mod'
                                              ? cs.onTertiaryContainer
                                              : cs.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                    Text(bk.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                    if (bk.verified)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: cs.secondaryContainer,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '已校验',
                                          style: TextStyle(fontSize: 10, color: cs.onSecondaryContainer),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${(bk.sizeBytes / 1024 / 1024).toStringAsFixed(2)} MB${bk.gameVersion.isNotEmpty ? ' · v${bk.gameVersion}' : ''} · ${bk.fileName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: () => _restoreBackup(bk),
                            child: const Text('恢复', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
        Positioned(
          right: 20,
          bottom: bottomPad + 16,
          child: FloatingActionButton(
            heroTag: 'fab_import_save',
            onPressed: () async {
              NativeBridge.instance.haptic('confirm');
              try {
                await NativeBridge.instance.call('pickAndImportSave');
              } catch (e) {
                widget.onToast('导入失败：$e');
              }
            },
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveCard(BuildContext context, SaveItem s) {
    final cs = Theme.of(context).colorScheme;
    final isOpen = _expanded.contains(s.folderName);
    final seasonText = _seasonCn[s.season.toLowerCase()] ?? s.season;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () {
              NativeBridge.instance.haptic();
              setState(() {
                if (isOpen) {
                  _expanded.remove(s.folderName);
                } else {
                  _expanded.add(s.folderName);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  LetterAvatar(letter: s.farmName.isNotEmpty ? s.farmName : s.folderName),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.farmName.isNotEmpty ? s.farmName : s.folderName} · ${s.playerName}',
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '第 ${s.year} 年 $seasonText ${s.day} 日 · ${s.money} G',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more_rounded, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Column(
                      children: [
                        const Divider(),
                        const SizedBox(height: 6),
                        InfoLine(label: '目录名称', value: s.folderName, mono: true),
                        InfoLine(label: '存档大小', value: '${(s.sizeBytes / 1024 / 1024).toStringAsFixed(2)} MB'),
                        InfoLine(label: '最后修改', value: s.lastModified),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () => _backupSave(s.folderName),
                              icon: const Icon(Icons.archive_outlined, size: 17),
                              label: const Text('一键备份'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: cs.error),
                              onPressed: () => _deleteSave(s),
                              icon: const Icon(Icons.delete_outline_rounded, size: 17),
                              label: const Text('删除'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
