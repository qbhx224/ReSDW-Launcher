import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../utils/formatters.dart';
import '../widgets/ai_config_sheet.dart';
import '../widgets/launcher_update_dialog.dart';
import '../widgets/md3_components.dart';

part 'settings/appearance_sub_page.dart';
part 'settings/mirror_sub_page.dart';
part 'settings/storage_about_sub_pages.dart';
part 'settings/backups_sub_page.dart';

class SettingsPage extends StatelessWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final StorageInfo? storage;
  final List<BackupListItem>? backups;
  final void Function(List<BackupListItem> updated) onBackupsChanged;
  final Future<void> Function() onDataRestored;
  final SystemThemeData? systemTheme;
  final OnlineLauncherInfo? launcherUpdateInfo;
  final ValueChanged<OnlineLauncherInfo?>? onLauncherUpdateChecked;
  final SaveSettings onSaveSettings;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;
  final Key? guideTileKey;
  final VoidCallback? onStartGuide;

  const SettingsPage({
    super.key,
    required this.status,
    required this.settings,
    required this.storage,
    required this.backups,
    required this.onBackupsChanged,
    required this.onDataRestored,
    required this.systemTheme,
    this.launcherUpdateInfo,
    this.onLauncherUpdateChecked,
    required this.onSaveSettings,
    required this.onRefresh,
    required this.onToast,
    this.guideTileKey,
    this.onStartGuide,
  });

  String _themeName(AppLocalizations l10n) {
    switch (settings.theme) {
      case 'bay':
        return l10n.azureBay;
      case 'lava':
        return l10n.lavaSunset;
      default:
        return systemTheme?.supported == true ? l10n.wallpaperColors : l10n.forestMist;
    }
  }

  String _darkModeName(AppLocalizations l10n) {
    switch (settings.darkMode) {
      case 'light':
        return l10n.light;
      case 'dark':
        return l10n.dark;
      default:
        return l10n.systemDefault;
    }
  }

  String _mirrorName(AppLocalizations l10n) {
    switch (settings.downloadMirror) {
      case 'cnb':
        return l10n.chinaCnb;
      case 'r2':
        return l10n.fastMirrorR2;
      case 'github':
        return l10n.github;
      default:
        return l10n.automaticRecommended;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final backupCount = backups?.length;
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, topPad + headerContentHeight + 6, hPad, bottomPad + (isTablet ? 24 : 44)),
          children: [
            ResponsiveCenter(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            HubNavigationTile(
              icon: Icons.palette_outlined,
              iconBg: cs.primaryContainer,
              iconColor: cs.onPrimaryContainer,
              title: context.l10n.appearance,
              subtitle: settings.language == 'system'
                  ? '${_darkModeName(context.l10n)} · ${_themeName(context.l10n)}'
                  : '${_darkModeName(context.l10n)} · ${_themeName(context.l10n)} · ${context.l10n.languageOptions[settings.language] ?? context.l10n.systemDefault}',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AppearanceSubPage(
                      initialSettings: settings,
                      systemTheme: systemTheme,
                      onSaveSettings: onSaveSettings,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            HubNavigationTile(
              icon: Icons.backup_outlined,
              iconBg: cs.tertiaryContainer,
              iconColor: cs.onTertiaryContainer,
              title: context.l10n.backups,
              subtitle: backupCount == null
                  ? context.l10n.manageSaveAndModBackups
                  : backupCount == 0
                      ? context.l10n.backupsEmptySubtitle
                      : context.l10n.backupCount(backupCount),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _BackupsSubPage(
                      initialBackups: backups,
                      onBackupsChanged: onBackupsChanged,
                      onDataRestored: onDataRestored,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            HubNavigationTile(
              icon: Icons.cloud_download_outlined,
              iconBg: cs.primaryContainer,
              iconColor: cs.onPrimaryContainer,
              title: context.l10n.downloadSources,
              subtitle: context.l10n.mirrorSubtitle(_mirrorName(context.l10n)),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _MirrorSubPage(
                      initialSettings: settings,
                      onSaveSettings: onSaveSettings,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            HubNavigationTile(
              icon: Icons.auto_awesome_rounded,
              iconBg: cs.tertiaryContainer,
              iconColor: cs.onTertiaryContainer,
              title: context.l10n.aiLogAnalysis,
              subtitle: context.l10n.setUpYourApiAndModel,
              onTap: () {
                showAiConfigSheet(context: context, onToast: onToast);
              },
            ),
            const SizedBox(height: 10),

            GlassSurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: settings.enableRemoteCoop
                          ? cs.primaryContainer
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.public_rounded,
                      size: 20,
                      color: settings.enableRemoteCoop
                          ? cs.onPrimaryContainer
                          : cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AutoMarqueeText(
                          context.l10n.coopFeatureTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AutoMarqueeText(
                          context.l10n.coopFeatureSubtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    label: context.l10n.coopFeatureTitle,
                    child: Switch(
                      value: settings.enableRemoteCoop,
                      onChanged: (v) {
                        onSaveSettings((s) => s.copyWith(enableRemoteCoop: v));
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            HubNavigationTile(
              icon: Icons.folder_outlined,
              iconBg: cs.secondaryContainer,
              iconColor: cs.onSecondaryContainer,
              title: context.l10n.storageAndCleanup,
              subtitle: context.l10n.storageSubtitle,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _StorageSubPage(
                      initialStorage: storage,
                      onRefresh: onRefresh,
                      onToast: onToast,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            HubNavigationTile(
              key: guideTileKey,
              icon: Icons.info_outline_rounded,
              iconBg: launcherUpdateInfo?.hasUpdate == true
                  ? cs.primaryContainer
                  : cs.surfaceContainerHighest,
              iconColor: launcherUpdateInfo?.hasUpdate == true
                  ? cs.onPrimaryContainer
                  : cs.onSurface,
              title: context.l10n.about,
              subtitle: launcherUpdateInfo?.hasUpdate == true
                  ? context.l10n.launcherUpdateHint(launcherUpdateInfo!.version)
                  : context.l10n.aboutSubtitle((status?.launcherVersion ?? '').isNotEmpty ? 'v${status!.launcherVersion} · ' : ''),
              showBadge: launcherUpdateInfo?.hasUpdate == true,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AboutSubPage(
                      status: status,
                      initialUpdateInfo: launcherUpdateInfo,
                      onUpdateChecked: onLauncherUpdateChecked,
                      onRefresh: onRefresh,
                      onToast: onToast,
                      onStartGuide: onStartGuide,
                    ),
                  ),
                );
              },
            ),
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
              maxWidth: 760,
              child: ScreenHeader(
                title: context.l10n.settings,
                subtitle: context.l10n.settingsSubtitle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
