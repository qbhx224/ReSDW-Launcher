part of '../smapi_page.dart';

class _RuntimePatchesSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _RuntimePatchesSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
  });

  @override
  State<_RuntimePatchesSubPage> createState() => _RuntimePatchesSubPageState();
}

class _RuntimePatchesSubPageState extends State<_RuntimePatchesSubPage> {
  late LauncherSettings _s;

  @override
  void initState() {
    super.initState();
    _s = widget.initialSettings;
  }

  Future<void> _update(LauncherSettings next) async {
    LauncherApi.instance.haptic();
    setState(() => _s = next);
    await widget.onSaveSettings(next);
  }

  @override
  Widget build(BuildContext context) {
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('流畅度与兼容设置', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('加载防卡顿优化', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('分散大型模组加载压力，减少切图和游玩时的掉帧'),
                    value: _s.enable8msBudgetPatch,
                    onChanged: (v) => _update(_s.copyWith(enable8msBudgetPatch: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('减少后台日志开销', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('过滤多余调试记录，降低手机发热与卡顿'),
                    value: _s.enableAdbLogThrottle,
                    onChanged: (v) => _update(_s.copyWith(enableAdbLogThrottle: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('启动前检查模组问题', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('进游戏前自动排查缺少前置或重复安装的模组'),
                    value: _s.enableLaunchPreflight,
                    onChanged: (v) => _update(_s.copyWith(enableLaunchPreflight: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('横屏显示防卡死', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('避免部分新系统手机在旋转屏幕时画面卡住'),
                    value: _s.enableGameThreadOrientation,
                    onChanged: (v) => _update(_s.copyWith(enableGameThreadOrientation: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('游戏内显示帧率与内存', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('在游戏画面右上角显示实时帧率（FPS）与内存占用'),
                    value: _s.enableMemoryOverlay,
                    onChanged: (v) => _update(_s.copyWith(enableMemoryOverlay: v)),
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

