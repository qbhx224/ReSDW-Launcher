import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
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

class _SavesPageState extends State<SavesPage> with LocalizedState<SavesPage> {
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

  ({String label, IconData icon, Color bg, Color fg}) _seasonStyle(
    String rawSeason,
    bool isDark,
  ) {
    switch (rawSeason.trim().toLowerCase()) {
      case '1':
      case 'summer':
        return (
          label: l10n.summer,
          icon: Icons.wb_sunny_rounded,
          bg: isDark ? const Color(0xFF4D3800) : const Color(0xFFFFEDC2),
          fg: isDark ? const Color(0xFFFFD873) : const Color(0xFF7A5200),
        );
      case '2':
      case 'fall':
      case 'autumn':
        return (
          label: l10n.fall,
          icon: Icons.park_rounded,
          bg: isDark ? const Color(0xFF4F2414) : const Color(0xFFFFDDD0),
          fg: isDark ? const Color(0xFFFFB59A) : const Color(0xFF8C3515),
        );
      case '3':
      case 'winter':
        return (
          label: l10n.winter,
          icon: Icons.ac_unit_rounded,
          bg: isDark ? const Color(0xFF10384F) : const Color(0xFFD4EEFF),
          fg: isDark ? const Color(0xFF9CD8FF) : const Color(0xFF0A4D75),
        );
      default:
        return (
          label: l10n.spring,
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
      widget.onToast(l10n.saveBackedUp);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.backupFailed(formatRpcError(e, l10n)));
    }
  }

  Future<void> _shareSave(SaveItem save) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.exportAndShareSave(save.folderName);
    } catch (e) {
      widget.onToast(l10n.couldNotShare(formatRpcError(e, l10n)));
    }
  }

  Future<void> _pickSaveProfile(SaveItem save) async {
    LauncherApi.instance.haptic();
    final curId = widget.profiles.effectiveProfileForSave(save.folderName)?.id ?? 'default';
    final chosen = await showModalBottomSheet<ModProfile>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, sheetBottomPadding(ctx)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.chooseSaveProfile(save.farmName.isNotEmpty ? l10n.farmName(save.farmName) : save.folderName),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.saveProfileHint,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: widget.profiles.profiles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final p = widget.profiles.profiles[idx];
                    final selected = curId == p.id;
                    return GlassSurfaceCard(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      borderColor: selected ? cs.primary : null,
                      borderWidth: selected ? 1.8 : 1.0,
                      onTap: () => Navigator.pop(ctx, p),
                      child: Row(
                        children: [
                          Icon(
                            p.id == 'vanilla' ? Icons.spa_outlined : Icons.layers_outlined,
                            size: 20,
                            color: selected ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.displayName(l10n),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  p.id == 'vanilla'
                                      ? l10n.playVanilla
                                      : p.id == 'default'
                                          ? l10n.enableAllMods(p.enabledModIds.length)
                                          : l10n.enableMods(p.enabledModIds.length),
                                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            Icon(Icons.check_circle_rounded, size: 20, color: cs.primary),
                        ],
                      ),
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
      widget.onToast(l10n.profileSelected(chosen.displayName(l10n)));
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.couldNotApplySetting(formatRpcError(e, l10n)));
    }
  }

  Future<void> _deleteQuickSave(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.clearQuickSave),
        content: Text(l10n.clearQuickSaveDetail(save.farmName.isNotEmpty ? save.farmName : save.folderName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.clearNow),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteQuickSave(save.folderName);
      widget.onToast(l10n.quickSaveCleared);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.couldNotClear(formatRpcError(e, l10n)));
    }
  }

  Future<void> _restoreMorningBackup(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.restoreMorningBackup),
        content: Text(l10n.restoreMorningDetail(save.farmName.isNotEmpty ? save.farmName : save.folderName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.restoreNow),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.restoreMorningBackup(save.folderName);
      widget.onToast(l10n.morningBackupRestored);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.restoreFailed(formatRpcError(e, l10n)));
    }
  }

  Future<void> _deleteSave(SaveItem save) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteSave),
        content: Text(l10n.deleteSaveDetail(save.farmName.isNotEmpty ? save.farmName : save.folderName)),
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
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.saves.deleteSave(save.folderName);
      widget.onToast(l10n.saveDeleted);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.couldNotDelete(formatRpcError(e, l10n)));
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
                    ? EmptyStateCard(
                        icon: Icons.folder_outlined,
                        title: l10n.noSavesYet,
                        subtitle: l10n.saveImportHint,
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
                title: l10n.manageSaves,
                subtitle: l10n.localSaveCount(widget.saves.length),
                trailing: HeaderActionButton(
                  icon: Icons.add_rounded,
                  tooltip: l10n.importSaveArchive,
                  onPressed: () async {
                    LauncherApi.instance.haptic('confirm');
                    try {
                      await LauncherApi.instance.saves.pickAndImportSave();
                    } catch (e) {
                      widget.onToast(l10n.importFailed(formatRpcError(e, l10n)));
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
    final farmTitle = save.farmName.isNotEmpty ? l10n.farmName(save.farmName) : save.folderName;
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
                                l10n.farmDate(save.year, season.label, save.day),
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
                                  l10n.quickSave,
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
                                    boundProfile.id == 'default' ? l10n.defaultProfile : boundProfile.displayName(l10n),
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
                        InfoLine(label: l10n.folder, value: save.folderName, mono: true),
                        InfoLine(
                          label: l10n.size,
                          value: formatBytes(save.sizeBytes, showBytes: false, kbDecimals: 0, mbDecimals: 2),
                        ),
                        if (save.lastModified.isNotEmpty)
                          InfoLine(label: l10n.lastUpdated, value: save.lastModified),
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
                                        l10n.modProfile,
                                        style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                                      ),
                                      Text(
                                        boundProfile?.displayName(l10n) ?? l10n.defaultAllMods,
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
                                  child: Text(l10n.changeProfile, style: TextStyle(fontSize: 12)),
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
                                    label: Text(l10n.play, style: TextStyle(fontSize: 12)),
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
                                                l10n.quickSaveTime(save.quickSave!.formattedTime(l10n)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                l10n.quickSaveStats(save.quickSave!.displayLocation, save.quickSave!.stamina.round(), save.quickSave!.health),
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
                                          child: Text(l10n.clear, style: TextStyle(fontSize: 12.5)),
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
                                              Text(
                                                l10n.morningBackup,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                save.morningBackupTime.isNotEmpty
                                                    ? l10n.morningProgress(save.morningBackupTime)
                                                    : l10n.automaticBackupFrom6Am,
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
                                          child: Text(l10n.restore, style: TextStyle(fontSize: 12.5)),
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
                                label: Text(l10n.exportAndShare, maxLines: 1, overflow: TextOverflow.ellipsis),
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
                                label: Text(l10n.backUpLocally, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: l10n.delete,
                              excludeFromSemantics: true,
                              child: OutlinedButton(
                                onPressed: () => _deleteSave(save),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: cs.error,
                                  side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  minimumSize: const Size(44, 40),
                                ),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  semanticLabel: l10n.delete,
                                ),
                              ),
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
