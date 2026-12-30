import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../utils/formatters.dart';
import '../widgets/md3_components.dart';
import 'screen_key_page.dart';

part 'smapi/smapi_core_card.dart';
part 'smapi/modfixes_sub_page.dart';
part 'smapi/runtime_patches_sub_page.dart';
part 'smapi/logs_sub_page.dart';
part 'smapi/plugin_config_sheet.dart';

class SmapiPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModFixPlugin> modFixes;
  final LauncherSettings settings;
  final DiagnosticsSnapshot? diag;
  final bool smapiUpdateAvailable;
  final String latestSmapiVersion;
  final int pluginUpdateCount;
  final Future<void> Function() onRefresh;
  final SaveSettings onSaveSettings;
  final void Function(String msg) onToast;
  final ValueChanged<String> onViewMod;
  final Key? coreCardKey;
  final Key? hubTilesKey;

  const SmapiPage({
    super.key,
    required this.status,
    required this.modFixes,
    required this.settings,
    required this.diag,
    this.smapiUpdateAvailable = false,
    this.latestSmapiVersion = '',
    this.pluginUpdateCount = 0,
    required this.onRefresh,
    required this.onSaveSettings,
    required this.onToast,
    required this.onViewMod,
    this.coreCardKey,
    this.hubTilesKey,
  });

  Future<void> _resetClone(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.rebuildGameFiles),
        content: Text(
          l10n.rebuildGameDetail,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.repairNow)),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.resetCloneState();
      onToast(l10n.rebuildGameScheduled);
      await onRefresh();
    } catch (e) {
      onToast(l10n.actionFailed(formatRpcError(e, l10n)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabledFixes = modFixes.where((f) => f.enabled).length;
    ModFixPlugin? screenKeyPlugin;
    for (final f in modFixes) {
      if (f.configEditor == 'screen_key_overlay' && f.enabled) {
        screenKeyPlugin = f;
        break;
      }
    }
    final errCount = diag?.errorCount ?? 0;
    final warnCount = diag?.warnCount ?? 0;
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    const headerContentHeight = 82.0;

    final heroCard = KeyedSubtree(
      key: coreCardKey,
      child: _SmapiCoreHeroCard(
        status: status,
        enabledFixes: enabledFixes,
        totalFixes: modFixes.length,
        smapiUpdateAvailable: smapiUpdateAvailable,
        latestSmapiVersion: latestSmapiVersion,
        onResetClone: () => _resetClone(context),
        onRefresh: onRefresh,
        onToast: onToast,
      ),
    );

    final hubTiles = Column(
      key: hubTilesKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (screenKeyPlugin != null) ...[
          HubNavigationTile(
            icon: Icons.keyboard_alt_outlined,
            iconBg: cs.primaryContainer,
            iconColor: cs.onPrimaryContainer,
            title: context.l10n.onScreenKeys,
            subtitle: context.l10n.screenKeysSubtitle,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ScreenKeyPage(onToast: onToast),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        HubNavigationTile(
          icon: Icons.build_circle_outlined,
          iconBg: cs.secondaryContainer,
          iconColor: cs.onSecondaryContainer,
          title: context.l10n.compatibilityPatches,
          subtitle: modFixes.isEmpty
              ? context.l10n.downloadOrImportCompatibilityPatches
              : context.l10n.patchesSubtitle(enabledFixes, modFixes.length),
          showBadge: pluginUpdateCount > 0,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _ModFixesSubPage(
                  initialFixes: modFixes,
                  initialPluginUpdateCount: pluginUpdateCount,
                  onRefresh: onRefresh,
                  onToast: onToast,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        HubNavigationTile(
          icon: Icons.tune_rounded,
          iconBg: cs.secondaryContainer,
          iconColor: cs.onSecondaryContainer,
          title: context.l10n.performanceAndCompatibility,
          subtitle: context.l10n.performanceSubtitle,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _RuntimePatchesSubPage(
                  initialSettings: settings,
                  onSaveSettings: onSaveSettings,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        HubNavigationTile(
          icon: Icons.article_outlined,
          iconBg: errCount > 0 ? cs.errorContainer : cs.tertiaryContainer,
          iconColor: errCount > 0 ? cs.onErrorContainer : cs.onTertiaryContainer,
          title: context.l10n.logsAndTroubleshooting,
          subtitle: errCount > 0 || warnCount > 0
              ? context.l10n.diagnosticCounts(errCount, warnCount)
              : context.l10n.logSubtitle,
          onTap: () async {
            final route = MaterialPageRoute<String>(
              builder: (logsContext) => _LogsSubPage(
                initialDiag: diag,
                onRefreshParent: onRefresh,
                onToast: onToast,
                onViewMod: (path) => Navigator.of(logsContext).pop(path),
              ),
            );
            final path = await Navigator.of(context).push(route);
            if (path == null) return;
            await route.completed;
            if (context.mounted) onViewMod(path);
          },
        ),
      ],
    );

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, topPad + headerContentHeight + 6, hPad, bottomPad + (isTablet ? 24 : 44)),
          children: [
            ResponsiveCenter(
              child: isTablet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 10, child: heroCard),
                        const SizedBox(width: 16),
                        Expanded(flex: 11, child: hubTiles),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroCard,
                        const SizedBox(height: 14),
                        hubTiles,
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
                title: 'SMAPI',
                subtitle: context.l10n.smapiSubtitle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}


class _Pill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _Pill({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: AutoMarqueeText(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
