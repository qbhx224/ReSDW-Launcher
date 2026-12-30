import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import 'remote_coop_page.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';
import '../widgets/mod_profiles_sheet.dart';

class StartPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModItem> mods;
  final ModProfilesState profiles;
  final ModUpdateCheckResult? modUpdates;
  final bool visible;
  final bool remoteCoopEnabled;
  final bool launching;
  final LaunchProgress? progress;
  final VoidCallback onLaunch;
  final Future<void> Function() onRefresh;
  final void Function(String msg)? onToast;
  final void Function(int tabIndex, {String? modFilter}) onNavigate;
  final Key? heroCardKey;

  const StartPage({
    super.key,
    required this.status,
    required this.mods,
    this.profiles = const ModProfilesState(),
    this.modUpdates,
    this.visible = true,
    this.remoteCoopEnabled = false,
    required this.launching,
    required this.progress,
    required this.onLaunch,
    required this.onRefresh,
    this.onToast,
    required this.onNavigate,
    this.heroCardKey,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ready = status != null && status!.gameInstalled && status!.gameSupported;
    final enabledCount = status?.enabledModCount ?? 0;
    final totalModCount = status?.totalModCount ?? 0;
    final issueMods = mods.where((m) => m.hasIssue).toList();
    final issueCount = status?.issueModCount ?? issueMods.length;
    final updateCount = modUpdates?.updateCount ?? 0;
    final minGameVer = (status?.minSupportedGameVersion ?? '').isNotEmpty
        ? status!.minSupportedGameVersion
        : context.l10n.latest;
    final smapiLabel = (status?.smapiVersion ?? '').isNotEmpty
        ? 'v${status!.smapiVersion}'
        : (status?.smapiInstalled == true ? context.l10n.installed : context.l10n.notInstalled);
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final headerContentHeight = 82.0 + (textScale - 1.0) * 50.0;

    final subtitle = status == null
        ? context.l10n.checkingGame
        : status!.gameInstalled
            ? context.l10n.gameAndSmapiVersion(status!.gameVersion, status!.smapiVersion.isNotEmpty ? ' · SMAPI ${status!.smapiVersion}' : '')
            : context.l10n.stardewValleyNotFound;

    final heroCard = GlassSurfaceCard(
      key: heroCardKey,
      borderRadius: 28,
      padding: const EdgeInsets.all(20),
      tintColor: cs.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: isDark ? 0.24 : 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.play_arrow_rounded, size: 28, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.playStardewValley,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    AutoMarqueeText(
                      status?.smapiInstalled == false
                          ? context.l10n.firstSmapiDownload
                          : status?.cloneReady == true
                              ? context.l10n.readyToPlay
                              : context.l10n.firstLaunchWait,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onPrimaryContainer.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: (launching && progress != null)
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AutoMarqueeText(
                                progress!.message,
                                style: TextStyle(fontSize: 12, color: cs.onPrimaryContainer),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${progress!.percent}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w600,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: (progress!.percent.clamp(5, 100)) / 100.0,
                            minHeight: 7,
                            backgroundColor: cs.onPrimaryContainer.withValues(alpha: 0.15),
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          if (profiles.profiles.isNotEmpty) ...[
            const SizedBox(height: 14),
            Material(
              color: cs.surface.withValues(alpha: isDark ? 0.24 : 0.65),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: cs.outlineVariant.withValues(alpha: 0.35),
                  width: 0.9,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: launching
                    ? null
                    : () => showModProfilesSheet(
                          context: context,
                          profilesState: profiles,
                          mods: mods,
                          onRefresh: onRefresh,
                          onToast: onToast ?? (_) {},
                        ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        profiles.activeProfileId == 'vanilla'
                            ? Icons.spa_outlined
                            : Icons.layers_outlined,
                        size: 18,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.activeModProfile,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: cs.onPrimaryContainer.withValues(alpha: 0.72),
                              ),
                            ),
                            AutoMarqueeText(
                              profiles.isCustomUnsaved
                                  ? context.l10n.customUnsaved
                                  : (profiles.activeProfile?.displayName(context.l10n) ?? context.l10n.defaultAllMods),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        context.l10n.switchProfile,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 18, color: cs.primary),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 56),
            child: FilledButton.icon(
              onPressed: (!ready || launching)
                  ? null
                  : () {
                      LauncherApi.instance.haptic('confirm');
                      onLaunch();
                    },
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: Text(
                launching ? context.l10n.preparingGame : context.l10n.startGame,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (remoteCoopEnabled) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: RemoteCoopEntry(
                visible: visible,
                onLaunch: ready && !launching ? onLaunch : null,
                onOpenSmapi: () => onNavigate(3),
              ),
            ),
          ],
        ],
      ),
    );

    final statGrid = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.check_circle_outline_rounded,
                value: '$enabledCount',
                label: context.l10n.enabled,
                containerColor: cs.primaryContainer,
                contentColor: cs.onPrimaryContainer,
                onTap: () => onNavigate(0, modFilter: 'enabled'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                icon: Icons.inventory_2_outlined,
                value: '$totalModCount',
                label: context.l10n.totalMods,
                containerColor: cs.surfaceContainerHighest,
                contentColor: cs.onSurface,
                onTap: () => onNavigate(0, modFilter: 'all'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.archive_outlined,
                value: '${status?.saveCount ?? 0}',
                label: context.l10n.saveCount,
                containerColor: cs.tertiaryContainer,
                contentColor: cs.onTertiaryContainer,
                onTap: () => onNavigate(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                icon: Icons.warning_amber_rounded,
                value: '$issueCount',
                label: context.l10n.issueAlerts,
                containerColor: issueCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                contentColor: issueCount > 0 ? cs.onErrorContainer : cs.onSurface,
                onTap: () => onNavigate(0, modFilter: issueCount > 0 ? 'issues' : 'all'),
              ),
            ),
          ],
        ),
      ],
    );

    final (gameLabel, gameValueColor) = switch (status) {
      null => (context.l10n.detecting, cs.onSurfaceVariant),
      GameStatus(gameInstalled: false) => (context.l10n.notInstalled, cs.error),
      GameStatus(gameSupported: false) =>
        (status!.unsupportedBadgeLabel(context.l10n), cs.error),
      GameStatus(:final gameVersion, :final cloneReady) =>
        ('v$gameVersion', cloneReady ? cs.primary : cs.onSurfaceVariant),
    };
    final installedOk = ready && status?.smapiInstalled == true;
    final cloneReady = status?.cloneReady == true;
    final (envLabel, envBg, envFg) = !installedOk
        ? (context.l10n.setupNeeded, cs.tertiaryContainer, cs.onTertiaryContainer)
        : cloneReady
            ? (context.l10n.ready, cs.primaryContainer, cs.onPrimaryContainer)
            : launching
                ? (context.l10n.preparing, cs.secondaryContainer, cs.onSecondaryContainer)
                : (context.l10n.needsPrep, cs.secondaryContainer, cs.onSecondaryContainer);
    final environmentCard = GlassSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.l10n.gameSetup, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: envBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  envLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: envFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _EnvironmentStatusRow(
            icon: Icons.videogame_asset_outlined,
            label: context.l10n.vanillaGame,
            value: gameLabel,
            valueColor: gameValueColor,
            onTap: () {
              LauncherApi.instance.haptic();
              onRefresh();
            },
          ),
          const Divider(height: 1),
          _EnvironmentStatusRow(
            icon: Icons.memory_rounded,
            label: context.l10n.smapiCore,
            value: smapiLabel,
            valueColor: status?.smapiInstalled == false ? cs.error : null,
            onTap: () => onNavigate(3),
          ),
          const Divider(height: 1),
          _EnvironmentStatusRow(
            icon: Icons.auto_fix_high_outlined,
            label: context.l10n.compatibilityPatches,
            value: context.l10n.patchesEnabled(status?.modFixEnabledCount ?? 0, status?.modFixTotalCount ?? 0),
            onTap: () => onNavigate(3),
          ),
        ],
      ),
    );

    String buildIssueSubtitle(ModItem mod) {
      if (mod.broken) {
        return context.l10n.brokenModDetail(mod.displayName);
      }
      if (mod.missingDependencies.isNotEmpty) {
        return context.l10n.missingModDependencies(
          mod.displayName,
          mod.missingDependencies.join(', '),
        );
      }
      if (mod.isDuplicate) {
        return context.l10n.duplicateModDetail(mod.displayName);
      }
      final compat = mod.compat;
      if (compat != null && compat.hasIssue) {
        final detail = compat.title.isNotEmpty
            ? compat.title
            : (compat.reason.isNotEmpty ? compat.reason : context.l10n.incompatible);
        return '${mod.displayName} · $detail';
      }
      return mod.displayName;
    }

    final issueBanner = issueCount > 0
        ? ErrorBanner(
            title: context.l10n.modsToReview(issueCount),
            subtitle: issueMods.isNotEmpty
                ? buildIssueSubtitle(issueMods.first)
                : context.l10n.modsToReview(issueCount),
            actionLabel: context.l10n.view,
            onAction: () => onNavigate(0, modFilter: 'issues'),
          )
        : null;

    final updatesBanner = updateCount > 0
        ? GlassSurfaceCard(
            tintColor: cs.primaryContainer,
            borderRadius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(Icons.system_update_alt_rounded, size: 18, color: cs.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.modUpdateCount(updateCount),
                    style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: cs.onPrimaryContainer),
                  onPressed: () => onNavigate(0, modFilter: 'updatable'),
                  child: Text(context.l10n.view, style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          )
        : null;
    final statsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        statGrid,
        if (issueBanner != null) ...[
          const SizedBox(height: 14),
          issueBanner,
        ],
        if (updatesBanner != null) ...[
          const SizedBox(height: 10),
          updatesBanner,
        ],
      ],
    );

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, topPad + headerContentHeight + 6, hPad, bottomPad + (isTablet ? 24 : 44)),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (status != null && (!status!.gameInstalled || !status!.gameSupported)) ...[
                    ErrorBanner(
                      title: status!.gameInstalled ? status!.unsupportedTitle(context.l10n) : context.l10n.stardewValleyNotFound,
                      subtitle: status!.gameInstalled
                          ? status!.unsupportedDetail(context.l10n, minGameVer)
                          : context.l10n.installGameHint(minGameVer),
                      actionLabel: context.l10n.refresh,
                      onAction: onRefresh,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (isTablet)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 11,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              heroCard,
                              const SizedBox(height: 14),
                              environmentCard,
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 9,
                          child: statsSection,
                        ),
                      ],
                    )
                  else ...[
                    heroCard,
                    const SizedBox(height: 14),
                    statsSection,
                    const SizedBox(height: 14),
                    environmentCard,
                  ],
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            child: ResponsiveCenter(
              child: ScreenHeader(
                title: 'ReSDW Launcher',
                subtitle: subtitle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EnvironmentStatusRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback onTap;

  const _EnvironmentStatusRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: cs.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 5,
              child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 6,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12, color: valueColor ?? cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
