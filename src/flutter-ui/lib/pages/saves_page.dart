import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class SavesPage extends StatefulWidget {
  final List<SaveItem> saves;
  final ModProfilesState profiles;
  final Future<void> Function() onRefresh;
  final void Function(String profileId, String saveFolderName)? onLaunchWithProfile;
  final void Function(String msg) onToast;

  const SavesPage({
    super.key,
    required this.saves,
    this.profiles = const ModProfilesState(),
    required this.onRefresh,
    this.onLaunchWithProfile,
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
    switch (rawSeason.trim().toLowerCase()) {
      case '1':
      case 'summer':
        return (
          label: '夏季',
          icon: Icons.wb_sunny_rounded,
          bg: isDark ? const Color(0xFF4D3800) : const Color(0xFFFFEDC2),
          fg: isDark ? const Color(0xFFFFD873) : const Color(0xFF7A5200),
        );
      case '2':
      case 'fall':
      case 'autumn':
        return (
          label: '秋季',
          icon: Icons.park_rounded,
          bg: isDark ? const Color(0xFF4F2414) : const Color(0xFFFFDDD0),
          fg: isDark ? const Color(0xFFFFB59A) : const Color(0xFF8C3515),
        );
      case '3':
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.backupSave(folderName);
      widget.onToast('存档已备份，可在「设置 → 备份管理」查看');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：${formatRpcError(e)}');
    }
  }

  Future<void> _shareSave(SaveItem save) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.exportAndShareSave(save.folderName);
    } catch (e) {
      widget.onToast('导出分享失败：${formatRpcError(e)}');
    }
  }

  Future<void> _pickSaveProfile(SaveItem save) async {
    LauncherApi.instance.haptic();
    final curId = widget.profiles.effectiveProfileForSave(save.folderName)?.id ?? 'default';
    final chosen = await showModalBottomSheet<ModProfile>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '给「${save.farmName.isNotEmpty ? '${save.farmName}农场' : save.folderName}」选模组方案',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '进游戏时会自动藏起其他方案的存档，不用担心手滑进错档。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 236,
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  itemCount: widget.profiles.profiles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (_, idx) {
                    final p = widget.profiles.profiles[idx];
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: Icon(p.id == 'vanilla' ? Icons.spa_outlined : Icons.layers_outlined),
                      title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        p.id == 'vanilla'
                            ? '关掉全部模组，玩纯原版'
                            : p.id == 'default'
                                ? '开启全部 ${p.enabledModIds.length} 个模组'
                                : '开启 ${p.enabledModIds.length} 个模组',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                      trailing: curId == p.id ? Icon(Icons.check_rounded, color: cs.primary) : null,
                      onTap: () => Navigator.pop(ctx, p),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (chosen == null) return;
    try {
      await LauncherApi.instance.profiles.bindSaveProfile(save.folderName, chosen.id);
      widget.onToast('已设为「${chosen.name}」');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('设置失败：${formatRpcError(e)}');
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteQuickSave(save.folderName);
      widget.onToast('已清除该存档的即时存档');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('清除失败：${formatRpcError(e)}');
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.restoreMorningBackup(save.folderName);
      widget.onToast('已恢复清晨防损备份');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('恢复失败：${formatRpcError(e)}');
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteSave(save.folderName);
      widget.onToast('已删除存档');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：${formatRpcError(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: topPad + headerContentHeight,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(hPad, topPad + headerContentHeight + 6, hPad, bottomPad + (isTablet ? 24 : 44)),
            children: [
              ResponsiveCenter(
                child: widget.saves.isEmpty
                    ? const EmptyStateCard(
                        icon: Icons.folder_outlined,
                        title: '还没有游戏存档',
                        subtitle: '启动游戏创建新农场，或点击右上角 + 号导入存档压缩包（不会覆盖现有进度）。',
                      )
                    : ResponsiveTwoColumn(
                        gap: 12,
                        columnGap: 14,
                        children: [for (final s in widget.saves) _buildSaveCard(context, s)],
                      ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            child: ResponsiveCenter(
              child: ScreenHeader(
                title: '存档管理',
                subtitle: '共 ${widget.saves.length} 个本地存档',
                trailing: HeaderActionButton(
                  icon: Icons.add_rounded,
                  tooltip: '导入存档压缩包',
                  onPressed: () async {
                    LauncherApi.instance.haptic('confirm');
                    try {
                      await LauncherApi.instance.saves.pickAndImportSave();
                    } catch (e) {
                      widget.onToast('导入失败：${formatRpcError(e)}');
                    }
                  },
                ),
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
    final boundProfile = widget.profiles.effectiveProfileForSave(save.folderName);

    return GlassSurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              LauncherApi.instance.haptic();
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
                            if (boundProfile != null) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: boundProfile.id == 'default'
                                        ? cs.surfaceContainerHighest
                                        : cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    boundProfile.id == 'default' ? '默认方案' : boundProfile.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: boundProfile.id == 'default'
                                          ? cs.onSurfaceVariant
                                          : cs.onSecondaryContainer,
                                    ),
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
                        if (widget.profiles.profiles.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: isDark ? 0.36 : 0.48),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.layers_outlined, size: 18, color: cs.primary),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '使用的模组方案',
                                        style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                                      ),
                                      Text(
                                        boundProfile?.name ?? '默认方案（全部模组）',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _pickSaveProfile(save),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('换方案', style: TextStyle(fontSize: 12)),
                                ),
                                if (boundProfile != null && widget.onLaunchWithProfile != null) ...[
                                  const SizedBox(width: 4),
                                  FilledButton.icon(
                                    onPressed: () {
                                      LauncherApi.instance.haptic('confirm');
                                      widget.onLaunchWithProfile!(boundProfile.id, save.folderName);
                                    },
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 15),
                                    label: const Text('启动', style: TextStyle(fontSize: 12)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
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
