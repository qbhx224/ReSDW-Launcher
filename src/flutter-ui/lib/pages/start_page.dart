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
  final VoidCallback onRefresh;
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
    final ready = status != null && status!.gameInstalled && status!.gameSupported;
    final enabledCount = mods.where((m) => m.enabled && !m.broken).length;
    final issueMods = mods.where((m) => m.hasIssue).toList();
    final issueCount = issueMods.length;

    final subtitle = status == null
        ? '正在检测本地运行环境...'
        : status!.gameInstalled
            ? '星露谷 ${status!.gameVersion} · SMAPI ${status!.smapiVersion}'
            : '未检测到正版星露谷物语';

    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        MediaQuery.of(context).padding.bottom + 36,
      ),
      children: [
        ScreenHeader(
          title: 'ReSDW Launcher',
          subtitle: subtitle,
          onRefresh: onRefresh,
        ),
        const SizedBox(height: 16),

        if (status != null && (!status!.gameInstalled || !status!.gameSupported)) ...[
          ErrorBanner(
            title: status!.gameInstalled ? '游戏版本过旧或分包不完整' : '未检测到正版星露谷物语',
            subtitle: status!.gameInstalled
                ? '当前版本 ${status!.gameVersion}，需要 1.6.15.0+ ARM64 完整正版应用'
                : '请先安装正版 com.chucklefish.stardewvalley 后点击右上角刷新',
            actionLabel: '刷新',
            onAction: onRefresh,
          ),
          const SizedBox(height: 14),
        ],

        // Hero Launch Card (extraLarge 28dp primaryContainer)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.16),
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
                          status?.cloneReady == true
                              ? '独立 :game 进程已就绪 · ${status!.rustCoreVersion}'
                              : '首次启动自动并行提取资产并校验 SMAPI 核心',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onPrimaryContainer.withValues(alpha: 0.76),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (launching && progress != null) ...[
                const SizedBox(height: 14),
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
                    launching ? '正在准备游戏环境...' : '启动游戏 (SMAPI)',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2x2 MD3 Tonal Stat Grid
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
                value: '${mods.length}',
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
                label: '依赖与异常',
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
            title: '$issueCount 个模组存在依赖缺失、重复或损坏',
            subtitle: issueMods.first.broken
                ? '${issueMods.first.name}: manifest.json 解析失败'
                : issueMods.first.missingDependencies.isNotEmpty
                    ? '${issueMods.first.name} 缺少前置: ${issueMods.first.missingDependencies.join(', ')}'
                    : '${issueMods.first.name} 检测到重复 UniqueID',
            actionLabel: '查看',
            onAction: () => onNavigate(0, modFilter: 'issues'),
          ),
        ],

        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('运行时概览', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                InfoLine(
                  label: '正版游戏本体',
                  value: status?.gameInstalled == true
                      ? '${status!.gameVersion} (${status!.gameStore == 'galaxy' ? 'Samsung' : 'Play'})'
                      : '未安装',
                ),
                InfoLine(
                  label: '自编译 SMAPI 核心',
                  value: status != null ? 'v${status!.smapiVersion}' : '待解压',
                ),
                InfoLine(
                  label: 'SDWModFixes 兼容插件',
                  value: '${status?.modFixEnabledCount ?? 0} / ${status?.modFixTotalCount ?? 0} 已启用',
                ),
                InfoLine(
                  label: 'Rust 原生加速引擎',
                  value: status?.rustCoreVersion ?? '检测中...',
                  mono: true,
                ),
                InfoLine(
                  label: '数据存储模式',
                  value: status?.storageMode == 'shared' ? '共享目录 (/sdcard/ReSDW)' : 'App 私有目录 (免权限)',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.bolt_rounded, size: 15, color: cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Flutter Impeller 120Hz 原生渲染 · 独立 :game 进程隔离运行',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
