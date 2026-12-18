part of '../settings_page.dart';

class _AppearanceSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final SystemThemeData? systemTheme;
  final SaveSettings onSaveSettings;

  const _AppearanceSubPage({
    required this.initialSettings,
    required this.systemTheme,
    required this.onSaveSettings,
  });

  @override
  State<_AppearanceSubPage> createState() => _AppearanceSubPageState();
}

class _AppearanceSubPageState extends State<_AppearanceSubPage> with LocalizedState<_AppearanceSubPage> {
  late LauncherSettings _s;

  @override
  void initState() {
    super.initState();
    _s = widget.initialSettings;
  }

  Future<void> _update(SettingsEdit edit) async {
    LauncherApi.instance.haptic();
    final saved = await widget.onSaveSettings(edit);
    if (mounted && saved != null) setState(() => _s = saved);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dynamicSupported = widget.systemTheme?.supported == true;
    final bayPreview = isDark ? bayDark : bayLight;
    final lavaPreview = isDark ? lavaDark : lavaLight;
    final md3Preview = resolveColorScheme(
      theme: 'md3',
      brightness: isDark ? Brightness.dark : Brightness.light,
      sys: widget.systemTheme,
    );

    return SubPageScaffold(
      title: l10n.appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.displayMode),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'system', label: Text(l10n.systemMode), icon: Icon(Icons.brightness_auto_rounded, size: 17)),
              ButtonSegment(value: 'light', label: Text(l10n.light), icon: Icon(Icons.light_mode_outlined, size: 17)),
              ButtonSegment(value: 'dark', label: Text(l10n.dark), icon: Icon(Icons.dark_mode_outlined, size: 17)),
            ],
            selected: {_s.darkMode},
            onSelectionChanged: (set) => _update((s) => s.copyWith(darkMode: set.first)),
          ),
          const SizedBox(height: 22),

          SectionHeader(title: l10n.colorTheme),
          _PaletteCard(
            title: l10n.azureBay,
            subtitle: l10n.bayThemeHint,
            selected: _s.theme == 'bay',
            swatches: [bayPreview.primary, bayPreview.primaryContainer, bayPreview.tertiary],
            onTap: () => _update((s) => s.copyWith(theme: 'bay')),
          ),
          const SizedBox(height: 10),
          _PaletteCard(
            title: l10n.lavaSunset,
            subtitle: l10n.lavaThemeHint,
            selected: _s.theme == 'lava',
            swatches: [lavaPreview.primary, lavaPreview.primaryContainer, lavaPreview.tertiary],
            onTap: () => _update((s) => s.copyWith(theme: 'lava')),
          ),
          const SizedBox(height: 10),
          _PaletteCard(
            title: dynamicSupported ? l10n.wallpaperColors : l10n.forestMist,
            subtitle: dynamicSupported ? l10n.wallpaperThemeHint : l10n.forestThemeHint,
            selected: _s.theme == 'md3',
            swatches: [md3Preview.primary, md3Preview.primaryContainer, md3Preview.tertiary],
            onTap: () => _update((s) => s.copyWith(theme: 'md3')),
          ),
          const SizedBox(height: 22),

          SectionHeader(title: l10n.language),
          LauncherLanguageDropdown(
            value: _s.language,
            onChanged: (lang) => _update((s) => s.copyWith(language: lang)),
          ),
        ],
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
