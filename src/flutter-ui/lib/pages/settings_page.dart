import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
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
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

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
  });

  String get _themeName {
    switch (settings.theme) {
      case 'bay':
        return '蔚蓝海湾';
      case 'lava':
        return '熔岩晚霞';
      default:
        return systemTheme?.supported == true ? '跟随壁纸配色' : '林间晨雾';
    }
  }

  String get _darkModeName {
    switch (settings.darkMode) {
      case 'light':
        return '浅色';
      case 'dark':
        return '深色';
      default:
        return '跟随系统';
    }
  }

  String get _mirrorName {
    switch (settings.downloadMirror) {
      case 'cnb':
        return '国内直连 (CNB)';
      case 'r2':
        return '官方加速 (R2)';
      case 'github':
        return 'GitHub 官方';
      default:
        return '自动选择（推荐）';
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
            _SettingsHubTile(
              icon: Icons.palette_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: '外观与主题',
              subtitle: '$_darkModeName · $_themeName',
              onTap: () {
                LauncherApi.instance.haptic();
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

            _SettingsHubTile(
              icon: Icons.backup_outlined,
              iconBg: cs.tertiaryContainer,
              iconFg: cs.onTertiaryContainer,
              title: '备份管理',
              subtitle: backupCount == null
                  ? '管理存档与模组备份'
                  : backupCount == 0
                      ? '暂无备份 · 管理存档与模组备份'
                      : '共 $backupCount 份备份 · 恢复或删除',
              onTap: () {
                LauncherApi.instance.haptic();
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

            _SettingsHubTile(
              icon: Icons.cloud_download_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: '下载线路与测速',
              subtitle: '$_mirrorName · 线路测速与切换',
              onTap: () {
                LauncherApi.instance.haptic();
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

            _SettingsHubTile(
              icon: Icons.auto_awesome_rounded,
              iconBg: cs.tertiaryContainer,
              iconFg: cs.onTertiaryContainer,
              title: 'AI 日志排错',
              subtitle: '配置 API 接口与模型参数',
              onTap: () {
                LauncherApi.instance.haptic();
                showAiConfigSheet(context: context, onToast: onToast);
              },
            ),
            const SizedBox(height: 10),

            _SettingsHubTile(
              icon: Icons.folder_outlined,
              iconBg: cs.secondaryContainer,
              iconFg: cs.onSecondaryContainer,
              title: '存储与清理',
              subtitle: '空间占用、缓存清理与文件修复',
              onTap: () {
                LauncherApi.instance.haptic();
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

            _SettingsHubTile(
              icon: Icons.info_outline_rounded,
              iconBg: launcherUpdateInfo?.hasUpdate == true
                  ? cs.primaryContainer
                  : cs.surfaceContainerHighest,
              iconFg: launcherUpdateInfo?.hasUpdate == true
                  ? cs.onPrimaryContainer
                  : cs.onSurface,
              title: '关于软件',
              subtitle: launcherUpdateInfo?.hasUpdate == true
                  ? '新版本 v${launcherUpdateInfo!.version} · 点击更新'
                  : '${(status?.launcherVersion ?? '').isNotEmpty ? 'v${status!.launcherVersion} · ' : ''}检查更新与更新日志',
              showBadgeDot: launcherUpdateInfo?.hasUpdate == true,
              onTap: () {
                LauncherApi.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AboutSubPage(
                      status: status,
                      initialUpdateInfo: launcherUpdateInfo,
                      onUpdateChecked: onLauncherUpdateChecked,
                      onToast: onToast,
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
          child: const PinnedBlurHeader(
            child: ResponsiveCenter(
              maxWidth: 760,
              child: ScreenHeader(
                title: '设置',
                subtitle: '界面外观、备份管理、下载线路与空间清理',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final bool showBadgeDot;
  final VoidCallback onTap;

  const _SettingsHubTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.showBadgeDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final iconBox = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: iconBg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: iconFg, size: 22),
    );
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onTap: onTap,
      child: Row(
        children: [
          showBadgeDot ? Badge(smallSize: 8, child: iconBox) : iconBox,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

