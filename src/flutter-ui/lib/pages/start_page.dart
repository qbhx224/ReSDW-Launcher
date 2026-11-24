import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class StartPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModItem> mods;
  final bool launching;
  final LaunchProgress? progress;
  final VoidCallback onLaunch;
  final Future<void> Function() onRefresh;
  final void Function(int tabIndex, {String? modFilter}) onNavigate;

  const StartPage({
    super.key,
    required this.status,
    required this.mods,
    required this.launching,
    required this.progress,
    required this.onLaunch,
    required this.onRefresh,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ready = status != null && status!.gameInstalled && status!.gameSupported;
    final enabledCount = status?.enabledModCount ?? 0;
    final totalModCount = status?.totalModCount ?? 0;
    final issueMods = mods.where((m) => m.hasIssue).toList();
    final issueCount = status?.issueModCount ?? issueMods.length;
    final minGameVer = (status?.minSupportedGameVersion ?? '').isNotEmpty
        ? status!.minSupportedGameVersion
        : '最新';
    final smapiLabel = (status?.smapiVersion ?? '').isNotEmpty
        ? 'v${status!.smapiVersion}'
        : '待准备';
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const headerContentHeight = 82.0;

    final subtitle = status == null
        ? '正在检查游戏状态...'
        : status!.gameInstalled
            ? '星露谷 ${status!.gameVersion}${status!.smapiVersion.isNotEmpty ? ' · SMAPI ${status!.smapiVersion}' : ''}'
            : '未检测到正版《星露谷物语》';

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(20, topPad + headerContentHeight + 6, 20, bottomPad + 44),
          children: [
              if (status != null && (!status!.gameInstalled || !status!.gameSupported)) ...[
                ErrorBanner(
                  title: status!.gameInstalled ? '当前游戏版本不支持启动' : '未检测到正版《星露谷物语》',
                  subtitle: status!.gameInstalled
                      ? '检测到版本 ${status!.gameVersion}，暂不支持旧版，请更新至 $minGameVer 及以上正版游戏'
                      : '请先安装 $minGameVer 及以上正版《星露谷物语》，再点击右侧刷新',
                  actionLabel: '刷新',
                  onAction: onRefresh,
                ),
                const SizedBox(height: 14),
              ],

              // Hero Launch Card — Real Impeller Liquid Glass surface in liquid mode
              GlassSurfaceCard(
                borderRadius: 28,
                padding: const EdgeInsets.all(20),
                tintColor: isLiquid
                    ? cs.primaryContainer.withValues(alpha: isDark ? 0.44 : 0.62)
                    : cs.primaryContainer,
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
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: (!ready || launching)
                            ? null
                            : () {
                                NativeBridge.instance.haptic('confirm');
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
              ),
              const SizedBox(height: 14),

              // 2x2 Glass Tonal Stat Grid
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

              if (issueCount > 0) ...[
                const SizedBox(height: 14),
                ErrorBanner(
                  title: '$issueCount 个模组需要处理',
                  subtitle: issueMods.first.broken
                      ? '${issueMods.first.name}：文件损坏，无法读取'
                      : issueMods.first.missingDependencies.isNotEmpty
                          ? '${issueMods.first.name} 缺少前置：${issueMods.first.missingDependencies.join(', ')}'
                          : '${issueMods.first.name} 存在重复安装的同名模组',
                  actionLabel: '查看',
                  onAction: () => onNavigate(0, modFilter: 'issues'),
                ),
              ],

              const SizedBox(height: 14),
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('当前状态', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    InfoLine(
                      label: '游戏本体',
                      value: status?.gameInstalled == true
                          ? '${status!.gameVersion} (正版)'
                          : '未安装',
                    ),
                    InfoLine(
                      label: 'SMAPI 版本',
                      value: smapiLabel,
                    ),
                    InfoLine(
                      label: '手机适配补丁',
                      value: '${status?.modFixEnabledCount ?? 0} / ${status?.modFixTotalCount ?? 0} 已开启',
                    ),
                    const InfoLine(
                      label: '文件存放',
                      value: '独立应用空间（免额外权限）',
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
            enableGpuBlur: false,
            child: ScreenHeader(
              title: 'ReSDW Launcher',
              subtitle: subtitle,
            ),
          ),
        ),
      ],
    );
  }
}
