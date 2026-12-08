import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';
import '../widgets/mod_profiles_sheet.dart';

class StartPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModItem> mods;
  final ModProfilesState profiles;
  final ModUpdateCheckResult? modUpdates;
  final bool checkingModUpdates;
  final bool launching;
  final LaunchProgress? progress;
  final VoidCallback onLaunch;
  final Future<void> Function() onRefresh;
  final void Function(String msg)? onToast;
  final void Function(int tabIndex, {String? modFilter}) onNavigate;

  const StartPage({
    super.key,
    required this.status,
    required this.mods,
    this.profiles = const ModProfilesState(),
    this.modUpdates,
    this.checkingModUpdates = false,
    required this.launching,
    required this.progress,
    required this.onLaunch,
    required this.onRefresh,
    this.onToast,
    required this.onNavigate,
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
    final updateLabel = updateCount > 0
        ? '有 $updateCount 个可更新'
        : !checkingModUpdates || (modUpdates?.checkedAtMs ?? 0) > 0
            ? 'Mod 无更新'
            : '检查中...';
    final minGameVer = (status?.minSupportedGameVersion ?? '').isNotEmpty
        ? status!.minSupportedGameVersion
        : '最新';
    final smapiLabel = (status?.smapiVersion ?? '').isNotEmpty
        ? 'v${status!.smapiVersion}'
        : (status?.smapiInstalled == true ? '已安装' : '未安装');
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    const headerContentHeight = 82.0;

    final subtitle = status == null
        ? '正在检查游戏状态...'
        : status!.gameInstalled
            ? '星露谷 ${status!.gameVersion}${status!.smapiVersion.isNotEmpty ? ' · SMAPI ${status!.smapiVersion}' : ''}'
            : '未检测到《星露谷物语》';

    final heroCard = GlassSurfaceCard(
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
                      '启动星露谷物语',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status?.smapiInstalled == false
                          ? '首次启动将自动在线下载最新 SMAPI 核心'
                          : status?.cloneReady == true
                              ? '游戏环境已就绪，点击下方按钮即可游玩'
                              : '首次启动会自动准备游戏文件，请稍候片刻',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                              child: Text(
                                progress!.message,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                              '当前模组方案',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: cs.onPrimaryContainer.withValues(alpha: 0.72),
                              ),
                            ),
                            Text(
                              profiles.isCustomUnsaved
                                  ? '临时调整（未存方案）'
                                  : (profiles.activeProfile?.name ?? '默认方案（全部模组）'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                        '切换',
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
          SizedBox(
            width: double.infinity,
            height: 56,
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
                launching ? '正在准备游戏...' : '开始游戏',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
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
                label: '已启用 Mod',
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
                label: '模组总数',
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
                label: '存档数量',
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
                label: '异常提醒',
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
      null => ('检测中', cs.onSurfaceVariant),
      GameStatus(gameInstalled: false) => ('未安装', cs.error),
      GameStatus(gameSupported: false) =>
        (status!.unsupportedBadgeLabel, cs.error),
      GameStatus(:final gameVersion, :final cloneReady) =>
        ('v$gameVersion', cloneReady ? cs.primary : cs.onSurfaceVariant),
    };
    final environmentReady = ready && status?.smapiInstalled == true;
    final environmentCard = GlassSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('运行环境', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: environmentReady ? cs.primaryContainer : cs.tertiaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  environmentReady ? '已就绪' : '待配置',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: environmentReady ? cs.onPrimaryContainer : cs.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _EnvironmentStatusRow(
            icon: Icons.videogame_asset_outlined,
            label: '游戏本体',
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
            label: 'SMAPI 核心',
            value: smapiLabel,
            valueColor: status?.smapiInstalled == false ? cs.error : null,
            onTap: () => onNavigate(3),
          ),
          const Divider(height: 1),
          _EnvironmentStatusRow(
            icon: Icons.auto_fix_high_outlined,
            label: '兼容性补丁',
            value: '${status?.modFixEnabledCount ?? 0} / ${status?.modFixTotalCount ?? 0} 已开启',
            onTap: () => onNavigate(3),
          ),
          const Divider(height: 1),
          _EnvironmentStatusRow(
            icon: Icons.system_update_alt_rounded,
            label: 'Mod 更新',
            value: updateLabel,
            valueColor: updateCount > 0 ? cs.primary : null,
            onTap: () => onNavigate(0, modFilter: updateCount > 0 ? 'updatable' : 'all'),
          ),
        ],
      ),
    );

    final issueBanner = issueCount > 0
        ? ErrorBanner(
            title: '$issueCount 个模组需要处理',
            subtitle: issueMods.first.broken
                ? '${issueMods.first.name}：文件损坏，无法读取'
                : issueMods.first.missingDependencies.isNotEmpty
                    ? '${issueMods.first.name} 缺少前置：${issueMods.first.missingDependencies.join(', ')}'
                    : '${issueMods.first.name} 存在重复安装的同名模组',
            actionLabel: '查看',
            onAction: () => onNavigate(0, modFilter: 'issues'),
          )
        : null;

    final updatesBanner = updateCount > 0
        ? GlassSurfaceCard(
            tintColor: cs.primaryContainer,
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(Icons.system_update_alt_rounded, size: 18, color: cs.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '发现 $updateCount 个模组有新版本',
                    style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => onNavigate(0, modFilter: 'updatable'),
                  child: const Text('查看'),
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
                      title: status!.gameInstalled ? status!.unsupportedTitle : '未检测到《星露谷物语》',
                      subtitle: status!.gameInstalled
                          ? status!.unsupportedDetail(minGameVer)
                          : '请先安装 $minGameVer 及以上版本《星露谷物语》，再点击右侧刷新',
                      actionLabel: '刷新',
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
