import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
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
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final void Function(String msg) onToast;
  final ValueChanged<String> onViewMod;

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
  });

  Future<void> _resetClone(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重新准备游戏文件'),
        content: const Text(
          '将重新提取游戏本体文件并重建运行缓存，适合解决更新游戏后进不去或文件异常的情况。你的模组和存档完全不会丢失。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认修复')),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.resetCloneState();
      onToast('已重置完成，下次启动游戏时会自动重新准备');
      await onRefresh();
    } catch (e) {
      onToast('操作失败：${formatRpcError(e)}');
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

    final heroCard = _SmapiCoreHeroCard(
      status: status,
      enabledFixes: enabledFixes,
      totalFixes: modFixes.length,
      smapiUpdateAvailable: smapiUpdateAvailable,
      latestSmapiVersion: latestSmapiVersion,
      onResetClone: () => _resetClone(context),
      onRefresh: onRefresh,
      onToast: onToast,
    );

    final hubTiles = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (screenKeyPlugin != null) ...[
          _HubTile(
            icon: Icons.keyboard_alt_outlined,
            iconBg: cs.primaryContainer,
            iconFg: cs.onPrimaryContainer,
            title: screenKeyPlugin.name.isNotEmpty ? screenKeyPlugin.name : '屏幕快捷键',
            subtitle: '自定义游戏内悬浮按键与预设方案',
            onTap: () {
              LauncherApi.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ScreenKeyPage(onToast: onToast),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        _HubTile(
          icon: Icons.build_circle_outlined,
          iconBg: cs.secondaryContainer,
          iconFg: cs.onSecondaryContainer,
          title: '兼容性补丁',
          subtitle: modFixes.isEmpty
              ? '前往下载中心挑选或导入兼容性补丁'
              : '已开启 $enabledFixes / ${modFixes.length} 个 · 支持在线下载',
          showBadge: pluginUpdateCount > 0,
          onTap: () {
            LauncherApi.instance.haptic();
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
        _HubTile(
          icon: Icons.tune_rounded,
          iconBg: cs.secondaryContainer,
          iconFg: cs.onSecondaryContainer,
          title: '流畅度与兼容设置',
          subtitle: '防卡顿优化、启动检查与机型适配',
          onTap: () {
            LauncherApi.instance.haptic();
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
        _HubTile(
          icon: Icons.article_outlined,
          iconBg: errCount > 0 ? cs.errorContainer : cs.tertiaryContainer,
          iconFg: errCount > 0 ? cs.onErrorContainer : cs.onTertiaryContainer,
          title: '运行日志与排错',
          subtitle: errCount > 0 || warnCount > 0
              ? '发现 $errCount 条错误 · $warnCount 条提醒'
              : '查看运行记录，闪退时可一键求助',
          onTap: () async {
            LauncherApi.instance.haptic();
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
              child: const ScreenHeader(
                title: 'SMAPI',
                subtitle: '兼容性补丁、运行选项与问题排查',
              ),
            ),
          ),
        ),
      ],
    );
  }
}


class _HubTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final bool showBadge;
  final VoidCallback onTap;

  const _HubTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.showBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconFg, size: 22),
          ),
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
          if (showBadge) ...[
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: cs.error,
                shape: BoxShape.circle,
              ),
            ),
          ],
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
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
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
