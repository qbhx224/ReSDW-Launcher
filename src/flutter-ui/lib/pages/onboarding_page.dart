import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/launcher_api.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

/// 4-step first-launch onboarding wizard for ReSDW Launcher.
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
    LauncherApi.instance.haptic();
    setState(() {
      _direction = next > _page ? 1 : -1;
      _page = next;
    });
  }

  Future<void> _recheckEnv() async {
    if (_checking) return;
    setState(() => _checking = true);
    LauncherApi.instance.haptic();
    try {
      await widget.onRefreshStatus();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _finish() async {
    LauncherApi.instance.haptic('confirm');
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
                child: ResponsiveCenter(
                  maxWidth: 580,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        alignment: Alignment.topCenter,
                        fit: StackFit.expand,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      );
                    },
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
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, navBottom),
                child: ResponsiveCenter(
                  maxWidth: 580,
                  child: _buildBottomBar(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset(
                  'assets/icons/app_icon.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'ReSDW Launcher',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6),
            ),
            const SizedBox(height: 10),
            Text(
              '星露谷物语安卓模组启动器',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 28),
            const GlassSurfaceCard(
              child: Column(
                children: [
                  _FeatureRow(
                    icon: Icons.extension_outlined,
                    title: '模组与方案管理',
                    subtitle: '支持压缩包一键导入、可视化编辑配置，并按方案快速切换模组组合',
                  ),
                  Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.auto_fix_high_rounded,
                    title: 'SMAPI 与兼容性补丁',
                    subtitle: '内置多线路下载与版本管理，提供安卓兼容性补丁与错误日志诊断',
                  ),
                  Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.archive_outlined,
                    title: '存档与备份管理',
                    subtitle: '随时备份或恢复模组与存档，支持导出分享与快速迁移',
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
            '开始使用前，先了解一下你的数据如何保存',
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
                      title: '应用会读取哪些本地文件',
                      items: [
                        '你安装的模组信息、配置文件与开关状态',
                        '本地存档信息（农场名、季节日期与金币）及备份文件',
                        '游戏运行日志与上次闪退原因，方便排查模组报错',
                        '主题、深浅色与流畅度开关等个人偏好设置',
                      ],
                    ),
                    _PolicyBlock(
                      title: '我们绝不收集的内容',
                      items: [
                        '任何个人身份信息、账号密码或联系方式',
                        '手机唯一标识、定位信息、使用行为统计或广告数据',
                      ],
                    ),
                    _PolicyBlock(
                      title: '安全与联网说明',
                      items: [
                        '所有模组、存档与设置仅保存在本机应用空间内，不会上传至服务器',
                        '游玩与本地管理均可离线使用；仅在下载或更新 SMAPI 与补丁、线路测速，或你主动使用 AI 排错时才会访问网络',
                      ],
                    ),
                    _PolicyBlock(
                      title: '游戏本体说明',
                      items: [
                        '本启动器仅用于加载和管理模组，不包含任何游戏本体文件',
                        '开始游玩前，请确保手机已安装受支持版本的《星露谷物语》',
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
              LauncherApi.instance.haptic();
              setState(() => _privacyAgreed = !_privacyAgreed);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Checkbox(
                    value: _privacyAgreed,
                    onChanged: (v) {
                      LauncherApi.instance.haptic();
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
                  '环境检查与外观',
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
                label: const Text('重新检查'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '以下是当前设备的运行环境检查结果：',
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),

          _CheckTile(
            ok: gameReady,
            title: '《星露谷物语》本体',
            subtitle: st == null
                ? '正在检测游戏本体...'
                : gameReady
                    ? '已就绪 · v${st.gameVersion}'
                    : st.gameInstalled
                        ? '当前版本 ${st.gameVersion} 不受支持，请更新至 ${st.minSupportedGameVersion.isNotEmpty ? st.minSupportedGameVersion : '最新'} 及以上'
                        : '暂未检测到游戏本体，可先跳过稍后再装',
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: st?.smapiInstalled == true,
            title: 'SMAPI 与兼容性补丁',
            subtitle: st == null
                ? '正在检测运行环境...'
                : !st.smapiInstalled
                    ? '未安装 SMAPI（进入后可一键在线下载或本地导入 ZIP）'
                    : '${st.smapiVersion.isNotEmpty ? 'SMAPI v${st.smapiVersion}' : 'SMAPI 核心已就绪'} · ${st.modFixTotalCount > 0 ? '已安装 ${st.modFixTotalCount} 个兼容性补丁' : '可在「SMAPI → 兼容性补丁」按需下载'}',
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: true,
            title: '本地数据目录',
            subtitle: '已就绪 · 模组与存档独立存放，互不干扰',
          ),
          const SizedBox(height: 18),

          Text('深浅色模式（后续可在设置随时修改）',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildThemeOption(context, 'system', Icons.brightness_auto_rounded, '跟随系统'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildThemeOption(context, 'light', Icons.light_mode_outlined, '浅色'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildThemeOption(context, 'dark', Icons.dark_mode_outlined, '深色'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption(BuildContext context, String value, IconData icon, String label) {
    final cs = Theme.of(context).colorScheme;
    final selected = _s.darkMode == value;
    return Semantics(
      button: true,
      selected: selected,
      child: GlassSurfaceCard(
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        tintColor: selected ? cs.primaryContainer : null,
        borderColor: selected ? cs.primary : null,
        borderWidth: 1.8,
        onTap: () {
          LauncherApi.instance.haptic();
          final next = _s.copyWith(darkMode: value);
          setState(() => _s = next);
          widget.onSaveSettings(next);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: selected ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletePage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassSurfaceCard(
              borderRadius: 32,
              padding: const EdgeInsets.all(22),
              tintColor: cs.primaryContainer,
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
                  _TipLine(num: '1', text: '首次在「启动」页点「开始游戏」时，会自动下载 SMAPI 并准备游戏文件，稍候片刻即可进入。'),
                  SizedBox(height: 9),
                  _TipLine(num: '2', text: '在「Mod」页点右上角 + 号即可导入模组压缩包，长按任意模组可批量开关、备份或删除。'),
                  SizedBox(height: 9),
                  _TipLine(num: '3', text: '也可以直接从 QQ、微信或文件管理器把模组压缩包分享给本软件一键导入。'),
                  SizedBox(height: 9),
                  _TipLine(num: '4', text: '备份过的模组和存档都会保存在「设置 → 备份管理」，随时可以一键恢复。'),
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

    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: row,
      ),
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
