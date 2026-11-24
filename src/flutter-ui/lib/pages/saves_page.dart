import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class SavesPage extends StatefulWidget {
  final List<SaveItem> saves;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const SavesPage({
    super.key,
    required this.saves,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<SavesPage> createState() => _SavesPageState();
}

class _SavesPageState extends State<SavesPage> {
  final Set<String> _expanded = {};

  static String _formatMoney(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final rev = s.length - i;
      if (i > 0 && rev % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}g';
  }

  static String _formatSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static ({String label, IconData icon, Color bg, Color fg}) _seasonStyle(
    String rawSeason,
    bool isDark,
  ) {
    switch (rawSeason.toLowerCase()) {
      case 'summer':
        return (
          label: '夏季',
          icon: Icons.wb_sunny_rounded,
          bg: isDark ? const Color(0xFF4D3800) : const Color(0xFFFFEDC2),
          fg: isDark ? const Color(0xFFFFD873) : const Color(0xFF7A5200),
        );
      case 'fall':
        return (
          label: '秋季',
          icon: Icons.park_rounded,
          bg: isDark ? const Color(0xFF4F2414) : const Color(0xFFFFDDD0),
          fg: isDark ? const Color(0xFFFFB59A) : const Color(0xFF8C3515),
        );
      case 'winter':
        return (
          label: '冬季',
          icon: Icons.ac_unit_rounded,
          bg: isDark ? const Color(0xFF10384F) : const Color(0xFFD4EEFF),
          fg: isDark ? const Color(0xFF9CD8FF) : const Color(0xFF0A4D75),
        );
      default:
        return (
          label: '春季',
          icon: Icons.local_florist_rounded,
          bg: isDark ? const Color(0xFF1A4329) : const Color(0xFFCFF3D8),
          fg: isDark ? const Color(0xFF9EE3B2) : const Color(0xFF17572C),
        );
    }
  }

  Future<void> _backupSave(String folderName) async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('backupSave', {'folderName': folderName});
      widget.onToast('存档已备份，可在「设置 → 备份管理」查看');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：$e');
    }
  }

  Future<void> _shareSave(SaveItem save) async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('exportAndShareSave', {'folderName': save.folderName});
    } catch (e) {
      widget.onToast('导出分享失败：$e');
    }
  }

  Future<void> _deleteQuickSave(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除当日即时存档'),
        content: Text('仅清除「${save.farmName.isNotEmpty ? save.farmName : save.folderName}」的日间即时存档，不会影响当天早晨的主存档进度。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteQuickSave', {'folderName': save.folderName});
      widget.onToast('已清除该存档的即时存档');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('清除失败：$e');
    }
  }

  Future<void> _restoreMorningBackup(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复清晨防损备份'),
        content: Text('将把「${save.farmName.isNotEmpty ? save.farmName : save.folderName}」恢复到当天早晨 6:00 的自动安全备份，可用于挽救异常损坏的进度。是否继续？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('立即恢复'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('restoreMorningBackup', {'folderName': save.folderName});
      widget.onToast('已恢复清晨防损备份');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('恢复失败：$e');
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
            child: const Text('永久删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteSave', {'folderName': save.folderName});
      widget.onToast('已删除存档');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: topPad + headerContentHeight,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(20, topPad + headerContentHeight + 6, 20, bottomPad + 44),
            children: [
              if (widget.saves.isEmpty)
                const EmptyStateCard(
                  icon: Icons.folder_outlined,
                  title: '还没有游戏存档',
                  subtitle: '启动游戏创建新农场，或点击右上角 + 号导入存档压缩包（不会覆盖现有进度）。',
                )
              else
                for (final s in widget.saves) ...[
                  _buildSaveCard(context, s),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            child: ScreenHeader(
              title: '存档管理',
              subtitle: '共 ${widget.saves.length} 个本地存档',
              trailing: HeaderActionButton(
                icon: Icons.add_rounded,
                tooltip: '导入存档压缩包',
                onPressed: () async {
                  NativeBridge.instance.haptic('confirm');
                  try {
                    await NativeBridge.instance.call('pickAndImportSave');
                  } catch (e) {
                    widget.onToast('导入失败：$e');
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveCard(BuildContext context, SaveItem save) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExpanded = _expanded.contains(save.folderName);
    final season = _seasonStyle(save.season, isDark);
    final farmTitle = save.farmName.isNotEmpty ? '${save.farmName}农场' : save.folderName;

    return GlassSurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              NativeBridge.instance.haptic();
              setState(() {
                if (isExpanded) {
                  _expanded.remove(save.folderName);
                } else {
                  _expanded.add(save.folderName);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: season.bg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(season.icon, color: season.fg, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                farmTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: season.bg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '第${save.year}年 ${season.label}${save.day}日',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: season.fg,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            if (save.playerName.isNotEmpty) ...[
                              Icon(Icons.person_outline_rounded, size: 13, color: cs.onSurfaceVariant),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  save.playerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Icon(
                              Icons.monetization_on_outlined,
                              size: 13.5,
                              color: isDark ? const Color(0xFFFFD873) : const Color(0xFFB47800),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              _formatMoney(save.money),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                                color: isDark ? const Color(0xFFFFD873) : const Color(0xFF8A5A00),
                              ),
                            ),
                            if (save.quickSave != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '即时存档',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        const SizedBox(height: 8),
                        InfoLine(label: '文件夹名', value: save.folderName, mono: true),
                        InfoLine(label: '占用空间', value: _formatSize(save.sizeBytes)),
                        if (save.lastModified.isNotEmpty)
                          InfoLine(label: '最近更新', value: save.lastModified),
                        if (save.quickSave != null || save.hasMorningBackup) ...[
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: isDark ? 0.42 : 0.55),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: isDark ? 0.25 : 0.45),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              children: [
                                if (save.quickSave != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: cs.primaryContainer,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(Icons.bookmark_rounded, size: 18, color: cs.primary),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '日间即时存档 · ${save.quickSave!.formattedTime}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${save.quickSave!.displayLocation} · 体力 ${save.quickSave!.stamina.round()} · 生命 ${save.quickSave!.health}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        TextButton(
                                          onPressed: () => _deleteQuickSave(save),
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: const Text('清除', style: TextStyle(fontSize: 12.5)),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (save.quickSave != null && save.hasMorningBackup)
                                  Divider(
                                    height: 1,
                                    indent: 12,
                                    endIndent: 12,
                                    color: cs.outlineVariant.withValues(alpha: 0.35),
                                  ),
                                if (save.hasMorningBackup)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: cs.tertiaryContainer,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            Icons.wb_twilight_rounded,
                                            size: 18,
                                            color: cs.onTertiaryContainer,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '清晨自动备份',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                save.morningBackupTime.isNotEmpty
                                                    ? '${save.morningBackupTime} · 早晨 6:00 进度'
                                                    : '当天早晨 6:00 自动保留的安全进度',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        FilledButton.tonal(
                                          onPressed: () => _restoreMorningBackup(save),
                                          style: FilledButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: const Text('恢复', style: TextStyle(fontSize: 12.5)),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () => _shareSave(save),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.ios_share_rounded, size: 16),
                                label: const Text('导出分享', maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _backupSave(save.folderName),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.backup_outlined, size: 16),
                                label: const Text('本地备份', maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => _deleteSave(save),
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
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
