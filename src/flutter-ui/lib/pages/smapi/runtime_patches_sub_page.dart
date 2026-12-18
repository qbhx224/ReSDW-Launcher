part of '../smapi_page.dart';

class _RuntimePatchesSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final SaveSettings onSaveSettings;

  const _RuntimePatchesSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
  });

  @override
  State<_RuntimePatchesSubPage> createState() => _RuntimePatchesSubPageState();
}

class _RuntimePatchesSubPageState extends State<_RuntimePatchesSubPage> with LocalizedState<_RuntimePatchesSubPage> {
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
    return SubPageScaffold(
      title: l10n.performanceAndCompatibility,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.performanceAndStartup),
          GlassSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(l10n.smoothLoading, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.smoothLoadingHint),
                  value: _s.enable8msBudgetPatch,
                  onChanged: (v) => _update((s) => s.copyWith(enable8msBudgetPatch: v)),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(l10n.reduceLogging, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.reduceLoggingHint),
                  value: _s.enableAdbLogThrottle,
                  onChanged: (v) => _update((s) => s.copyWith(enableAdbLogThrottle: v)),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(l10n.launchPreflight, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.preflightHint),
                  value: _s.enableLaunchPreflight,
                  onChanged: (v) => _update((s) => s.copyWith(enableLaunchPreflight: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: l10n.display),
          GlassSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(l10n.preventRotationFreezes, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.rotationHint),
                  value: _s.enableGameThreadOrientation,
                  onChanged: (v) => _update((s) => s.copyWith(enableGameThreadOrientation: v)),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(l10n.showFpsAndMemory, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.performanceOverlayHint),
                  value: _s.enableMemoryOverlay,
                  onChanged: (v) => _update((s) => s.copyWith(enableMemoryOverlay: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

