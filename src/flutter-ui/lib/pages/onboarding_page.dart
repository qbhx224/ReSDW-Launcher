import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

/// 4-step first-launch onboarding wizard inspired by SDWManager,
/// tailored for ReSDW Launcher's single-App zero-privilege architecture.
/// Steps: 欢迎 → 隐私与使用说明 → 环境检测与偏好 → 准备就绪
class OnboardingPage extends StatefulWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final Future<void> Function() onRefreshStatus;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final Future<void> Function() onComplete;
  final bool isReplay;

  const OnboardingPage({
    super.key,
    required this.status,
    required this.settings,
    required this.onRefreshStatus,
    required this.onSaveSettings,
    required this.onComplete,
    this.isReplay = false,
  });

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _page = 0;
  int _direction = 1; // 1 = forward, -1 = backward
  bool _privacyAgreed = false;
  bool _checking = false;
  late LauncherSettings _s;

  static const int _totalPages = 4;

  @override
  void initState() {
    super.initState();
    _s = widget.settings;
    if (widget.isReplay) _privacyAgreed = true;
  }

  @override
  void didUpdateWidget(covariant OnboardingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isReplay && widget.settings != oldWidget.settings) {
      _s = widget.settings;
    }
  }

  Future<void> _goTo(int next) async {
    if (next < 0 || next >= _totalPages || next == _page) return;
    NativeBridge.instance.haptic();
    setState(() {
      _direction = next > _page ? 1 : -1;
      _page = next;
    });
  }

  Future<void> _recheckEnv() async {
    if (_checking) return;
    setState(() => _checking = true);
    NativeBridge.instance.haptic();
    try {
      await widget.onRefreshStatus();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _finish() async {
    NativeBridge.instance.haptic('confirm');
    await widget.onComplete();
  }

  double _adaptiveBottom(double sysBottom) {
    if (sysBottom >= 36) return sysBottom + 8;
    if (sysBottom > 0) return sysBottom + 12;
    return 16;
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final sysBottom = MediaQuery.of(context).padding.bottom;
    final navBottom = _adaptiveBottom(sysBottom);

    return PopScope(
      canPop: widget.isReplay && _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_page > 0) {
          _goTo(_page - 1);
        }
      },
      child: AmbientGlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              SizedBox(height: topPad + 8),
              if (widget.isReplay)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('关闭引导'),
                    ),
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) {
                    final offsetTween = Tween<Offset>(
                      begin: Offset(0.08 * _direction, 0),
                      end: Offset.zero,
                    );
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: offsetTween.animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_page),
                    child: switch (_page) {
                      0 => _buildWelcomePage(context),
                      1 => _buildPrivacyPage(context),
                      2 => _buildEnvCheckPage(context),
                      _ => _buildCompletePage(context),
                    },
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, navBottom),
                child: _buildBottomBar(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassSurfaceCard(
              borderRadius: 32,
              padding: const EdgeInsets.all(24),
              tintColor: cs.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.65),
              child: Icon(Icons.grass_rounded, size: 68, color: cs.primary),
            ),
            const SizedBox(height: 28),
            const Text(
              'ReSDW Launcher',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6),
            ),
            const SizedBox(height: 10),
            Text(
              '星露谷物语单 App 模组启动器\n内置自编译 SMAPI 4.5.2 与独立 :game 进程',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 28),
            GlassSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _FeatureRow(
                    icon: Icons.verified_user_outlined,
                    title: '免 Root · 免 Shizuku · 免额外权限',
                    subtitle: '单 App 私有沙盒架构，开箱即用安全隔离',
                  ),
                  const Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.bolt_rounded,
                    title: 'Rust 16KB 原生引擎加速',
                    subtitle: '数百毫秒并行提取游戏资产，兼容 Android 15/16/17',
                  ),
                  const Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.water_drop_outlined,
                    title: 'Impeller 120Hz 液态玻璃交互',
                    subtitle: '支持 Material You 动态取色与深浅色自适应',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyPage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '隐私与使用说明',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
          const SizedBox(height: 6),
          Text(
            '开始前请先阅读以下本地数据处理原则',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: GlassSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    _PolicyBlock(
                      title: '本地读取的信息',
                      items: [
                        'Mod 清单（manifest.json）、配置文件与启用状态',
                        '本地存档摘要（农场名、季节日期与金币）与备份快照',
                        'SMAPI 运行日志（SMAPI-latest.txt）与进程退出诊断',
                        '主题、深浅色与运行时补丁开关等本地偏好',
                      ],
                    ),
                    _PolicyBlock(
                      title: '我们不收集的信息',
                      items: [
                        '任何个人身份信息、账号密码或联系方式',
                        '设备唯一标识、位置信息、使用行为遥测或广告追踪',
                      ],
                    ),
                    _PolicyBlock(
                      title: '数据处理与沙盒原则',
                      items: [
                        '所有数据仅保存在本机 App 私有沙盒内，无需 Shizuku 或“所有文件访问权限”',
                        '默认完全离线运行；仅在你主动点击「上传 smapi.io」时才会将日志上传至官方日志站',
                      ],
                    ),
                    _PolicyBlock(
                      title: '开源与正版说明',
                      items: [
                        '本启动器基于开源 SMAPI-Android 与 .NET 9 构建，不包含任何游戏本体文件',
                        '运行游戏需依赖本机已安装的正版《星露谷物语》（1.6.15+ ARM64）',
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              NativeBridge.instance.haptic();
              setState(() => _privacyAgreed = !_privacyAgreed);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Checkbox(
                    value: _privacyAgreed,
                    onChanged: (v) {
                      NativeBridge.instance.haptic();
                      setState(() => _privacyAgreed = v == true);
                    },
                  ),
                  const Expanded(
                    child: Text(
                      '我已阅读并同意以上隐私与使用说明',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    if (widget.isReplay) {
                      Navigator.of(context).pop();
                    } else {
                      SystemNavigator.pop();
                    }
                  },
                  child: Text(widget.isReplay ? '关闭' : '不同意并退出'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _privacyAgreed ? () => _goTo(2) : null,
                  child: const Text('同意并继续'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnvCheckPage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = widget.status;
    final gameReady = st != null && st.gameInstalled && st.gameSupported;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '运行环境与外观预设',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                ),
              ),
              TextButton.icon(
                onPressed: _checking ? null : _recheckEnv,
                icon: _checking
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('重新检测'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'ReSDW 采用单 App 私有沙盒，无需繁琐授权；以下是本机环境检测结果：',
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),

          _CheckTile(
            ok: gameReady,
            title: '正版《星露谷物语》本体',
            subtitle: gameReady
                ? '已就绪 · v${st.gameVersion} (${st.gameStore == 'galaxy' ? 'Samsung' : 'Google Play'})'
                : st?.gameInstalled == true
                    ? '当前版本 ${st!.gameVersion} 过旧，需 1.6.15+ ARM64 正版'
                    : '尚未检测到正版星露谷物语，可先跳过稍后安装',
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: true,
            title: '自编译 SMAPI 核心与修复插件',
            subtitle: 'SMAPI-Android v${st?.smapiVersion ?? '4.5.2.0'} · ${st?.modFixTotalCount ?? 8} 个 SDWModFixes 已内置',
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: true,
            title: 'Rust 加速引擎与免权私有沙盒',
            subtitle: '${st?.rustCoreVersion ?? 'resdw_core/0.2.0'} · 16 KB 页对齐 · 零存储权限弹窗',
          ),
          const SizedBox(height: 18),

          Text('快速预设外观偏好（后续可在设置随时修改）',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          GlassSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'system', label: Text('跟随系统', maxLines: 1)),
                    ButtonSegment(value: 'light', label: Text('浅色', maxLines: 1)),
                    ButtonSegment(value: 'dark', label: Text('深色', maxLines: 1)),
                  ],
                  selected: {_s.darkMode},
                  onSelectionChanged: (s) {
                    NativeBridge.instance.haptic();
                    final next = _s.copyWith(darkMode: s.first);
                    setState(() => _s = next);
                    widget.onSaveSettings(next);
                  },
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'liquid',
                      label: Text('高浓度液态玻璃'),
                      icon: Icon(Icons.water_drop_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 'classic',
                      label: Text('经典纯净 MD3'),
                      icon: Icon(Icons.blur_on_rounded, size: 16),
                    ),
                  ],
                  selected: {_s.navStyle == 'classic' ? 'classic' : 'liquid'},
                  onSelectionChanged: (s) {
                    NativeBridge.instance.haptic();
                    final next = _s.copyWith(navStyle: s.first);
                    setState(() => _s = next);
                    widget.onSaveSettings(next);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletePage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassSurfaceCard(
              borderRadius: 32,
              padding: const EdgeInsets.all(22),
              tintColor: cs.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.65),
              child: Icon(Icons.check_circle_rounded, size: 68, color: cs.primary),
            ),
            const SizedBox(height: 24),
            const Text(
              '准备就绪！',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '开始管理你的星露谷 Mod 与存档吧',
              style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            GlassSurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('快速上手提示', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  SizedBox(height: 12),
                  _TipLine(num: '1', text: '首次在「启动」页启动游戏时，Rust 引擎会自动提取正版资产，请耐心等待几秒。'),
                  SizedBox(height: 9),
                  _TipLine(num: '2', text: '在「Mod 管理」点击右下角 + 导入 .zip/.7z，长按任意卡片可多选批量启停或删除。'),
                  SizedBox(height: 9),
                  _TipLine(num: '3', text: '可直接从 QQ、微信或文件管理器将 Mod 压缩包分享到 ReSDW Launcher 一键导入。'),
                  SizedBox(height: 9),
                  _TipLine(num: '4', text: '所有 Mod 与存档的备份快照集中保存在「设置 → 备份快照管理」，随时可恢复或清理。'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final row = Row(
      children: [
        SizedBox(
          width: 96,
          child: _page > 0
              ? TextButton.icon(
                  onPressed: () => _goTo(_page - 1),
                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                  label: const Text('上一步'),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                )
              : const SizedBox.shrink(),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _totalPages; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _page ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? cs.primary
                        : cs.onSurfaceVariant.withValues(alpha: 0.32),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: 110,
          child: Align(
            alignment: Alignment.centerRight,
            child: _page == 1
                ? const SizedBox.shrink()
                : _page == _totalPages - 1
                    ? FilledButton.icon(
                        onPressed: _finish,
                        icon: const Icon(Icons.check_rounded, size: 17),
                        label: const Text('开始使用'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: () => _goTo(_page + 1),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                        label: const Text('下一步'),
                        iconAlignment: IconAlignment.end,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
          ),
        ),
      ],
    );

    if (!isLiquid) {
      return Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: row,
        ),
      );
    }

    return GlassContainer.card(
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: isDark
          ? cs.surfaceContainerHigh.withValues(alpha: 0.48)
          : Colors.white.withValues(alpha: 0.62),
      child: row,
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: cs.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  final String title;
  final List<String> items;

  const _PolicyBlock({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: cs.primary),
          ),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '· $item',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  final bool ok;
  final String title;
  final String subtitle;

  const _CheckTile({
    required this.ok,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ok ? cs.primaryContainer : cs.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
              size: 21,
              color: ok ? cs.primary : cs.onErrorContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TipLine extends StatelessWidget {
  final String num;
  final String text;

  const _TipLine({required this.num, required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Text(
            num,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: cs.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.45),
          ),
        ),
      ],
    );
  }
}
