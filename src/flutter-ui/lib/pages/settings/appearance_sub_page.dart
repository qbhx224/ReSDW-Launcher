part of '../settings_page.dart';

class _AppearanceSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final SystemThemeData? systemTheme;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _AppearanceSubPage({
    required this.initialSettings,
    required this.systemTheme,
    required this.onSaveSettings,
  });

  @override
  State<_AppearanceSubPage> createState() => _AppearanceSubPageState();
}

class _AppearanceSubPageState extends State<_AppearanceSubPage> {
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
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dynamicSupported = widget.systemTheme?.supported == true;
    final bayPreview = isDark ? bayDark : bayLight;
    final lavaPreview = isDark ? lavaDark : lavaLight;
    final md3Preview = resolveColorScheme(
      theme: 'md3',
      brightness: isDark ? Brightness.dark : Brightness.light,
      sys: widget.systemTheme,
    );

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('外观与主题', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              Text('深浅色模式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'system', label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_rounded, size: 17)),
                  ButtonSegment(value: 'light', label: Text('浅色'), icon: Icon(Icons.light_mode_outlined, size: 17)),
                  ButtonSegment(value: 'dark', label: Text('深色'), icon: Icon(Icons.dark_mode_outlined, size: 17)),
                ],
                selected: {_s.darkMode},
                onSelectionChanged: (set) => _update(_s.copyWith(darkMode: set.first)),
              ),
              const SizedBox(height: 22),

              Text('主题配色', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
              _PaletteCard(
                title: '蔚蓝海湾',
                subtitle: '默认推荐 · 清透舒爽的海蓝色主题',
                selected: _s.theme == 'bay',
                swatches: [bayPreview.primary, bayPreview.primaryContainer, bayPreview.tertiary],
                onTap: () => _update(_s.copyWith(theme: 'bay')),
              ),
              const SizedBox(height: 10),
              _PaletteCard(
                title: '熔岩晚霞',
                subtitle: '温暖明快的落日橙红主题',
                selected: _s.theme == 'lava',
                swatches: [lavaPreview.primary, lavaPreview.primaryContainer, lavaPreview.tertiary],
                onTap: () => _update(_s.copyWith(theme: 'lava')),
              ),
              const SizedBox(height: 10),
              _PaletteCard(
                title: dynamicSupported ? '跟随壁纸配色' : '晨光鼠尾草',
                subtitle: dynamicSupported ? '自动提取手机壁纸颜色，与系统融为一体' : '柔和清新的田园暖灰绿',
                selected: _s.theme == 'md3',
                swatches: [md3Preview.primary, md3Preview.primaryContainer, md3Preview.tertiary],
                onTap: () => _update(_s.copyWith(theme: 'md3')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaletteCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final List<Color> swatches;
  final VoidCallback onTap;

  const _PaletteCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.swatches,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: selected ? cs.primary : null,
      borderWidth: selected ? 2.0 : 1.0,
      onTap: onTap,
      child: Row(
        children: [
          Row(
            children: [
              for (var i = 0; i < swatches.length; i++)
                Transform.translate(
                  offset: Offset(-i * 7.0, 0),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: swatches[i],
                      shape: BoxShape.circle,
                      border: Border.all(color: cs.surface, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
        ],
      ),
    );
  }
}
