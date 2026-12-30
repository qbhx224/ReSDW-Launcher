import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

/// 4-step first-launch onboarding wizard for ReSDW Launcher.
/// Steps: 欢迎 → 隐私与使用说明 → 环境检测与外观 → 推荐兼容性补丁（完成后自动衔接主界面聚光灯引导）
class OnboardingPage extends StatefulWidget {
  final GameStatus? status;
  final LauncherSettings settings;
  final List<ModFixPlugin> installedModFixes;
  final Future<void> Function() onRefreshStatus;
  final SaveSettings onSaveSettings;
  final Future<void> Function(List<String> selectedPluginIds) onComplete;

  const OnboardingPage({
    super.key,
    required this.status,
    required this.settings,
    this.installedModFixes = const [],
    required this.onRefreshStatus,
    required this.onSaveSettings,
    required this.onComplete,
  });

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPluginSpec {
  final String id;
  final IconData icon;
  final bool recommended;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) description;

  const _OnboardingPluginSpec({
    required this.id,
    required this.icon,
    required this.recommended,
    required this.title,
    required this.description,
  });
}

class _OnboardingPageState extends State<OnboardingPage> with LocalizedState<OnboardingPage> {
  static final List<_OnboardingPluginSpec> _pluginSpecs = [
    _OnboardingPluginSpec(
      id: 'ScreenKeyOverlay',
      icon: Icons.keyboard_alt_outlined,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginScreenKeyTitle,
      description: (l10n) => l10n.onboardingPluginScreenKeyDesc,
    ),
    _OnboardingPluginSpec(
      id: 'MenuAutoFit',
      icon: Icons.fit_screen_rounded,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginMenuAutoFitTitle,
      description: (l10n) => l10n.onboardingPluginMenuAutoFitDesc,
    ),
    _OnboardingPluginSpec(
      id: 'MobileModUiFix',
      icon: Icons.touch_app_outlined,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginMobileUiTitle,
      description: (l10n) => l10n.onboardingPluginMobileUiDesc,
    ),
    _OnboardingPluginSpec(
      id: 'TitleExitButton',
      icon: Icons.exit_to_app_rounded,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginTitleExitTitle,
      description: (l10n) => l10n.onboardingPluginTitleExitDesc,
    ),
    _OnboardingPluginSpec(
      id: 'SmartSaveBackup',
      icon: Icons.save_outlined,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginSmartSaveTitle,
      description: (l10n) => l10n.onboardingPluginSmartSaveDesc,
    ),
    _OnboardingPluginSpec(
      id: 'HeavyModPerfFix',
      icon: Icons.speed_rounded,
      recommended: true,
      title: (l10n) => l10n.onboardingPluginHeavyPerfTitle,
      description: (l10n) => l10n.onboardingPluginHeavyPerfDesc,
    ),
    _OnboardingPluginSpec(
      id: 'MobileCoopEnhancer',
      icon: Icons.groups_outlined,
      recommended: false,
      title: (l10n) => l10n.onboardingPluginCoopTitle,
      description: (l10n) => l10n.onboardingPluginCoopDesc,
    ),
    _OnboardingPluginSpec(
      id: 'VirtualJoypadEnhancer',
      icon: Icons.sports_esports_outlined,
      recommended: false,
      title: (l10n) => l10n.onboardingPluginJoypadTitle,
      description: (l10n) => l10n.onboardingPluginJoypadDesc,
    ),
  ];

  int _page = 0;
  int _direction = 1; // 1 = forward, -1 = backward
  bool _privacyAgreed = false;
  bool _checking = false;
  late LauncherSettings _s;
  late Set<String> _selectedPlugins;

  static const int _totalPages = 4;

  Set<String> get _installedPluginIds =>
      widget.installedModFixes.map((f) => f.id.toLowerCase()).toSet();

  bool _isInstalled(String id) => _installedPluginIds.contains(id.toLowerCase());

  @override
  void initState() {
    super.initState();
    _s = widget.settings;
    _selectedPlugins = {
      for (final p in _pluginSpecs)
        if (p.recommended && !_isInstalled(p.id)) p.id,
    };
  }

  @override
  void didUpdateWidget(covariant OnboardingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settings != oldWidget.settings) {
      _s = widget.settings;
    }
    if (widget.installedModFixes != oldWidget.installedModFixes) {
      _selectedPlugins.removeWhere(_isInstalled);
    }
  }

  Future<void> _update(SettingsEdit edit) async {
    final saved = await widget.onSaveSettings(edit);
    if (mounted && saved != null) setState(() => _s = saved);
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
    final ordered = [
      for (final p in _pluginSpecs)
        if (_selectedPlugins.contains(p.id) && !_isInstalled(p.id)) p.id,
    ];
    await widget.onComplete(ordered);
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
      canPop: false,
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
              if (_page == 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _buildLanguageButton(context),
                    ],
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
                        _ => _buildPluginsPage(context),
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

  Widget _buildLanguageButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final options = l10n.languageOptions;
    final selected = options.containsKey(_s.language) ? _s.language : 'system';
    final label = options[selected] ?? l10n.systemDefault;

    return PopupMenuButton<String>(
      initialValue: selected,
      tooltip: l10n.language,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: cs.surfaceContainerHigh,
      onSelected: (next) {
        if (next == selected) return;
        LauncherApi.instance.haptic();
        _update((s) => s.copyWith(language: next));
      },
      itemBuilder: (ctx) => [
        for (final entry in options.entries)
          PopupMenuItem<String>(
            value: entry.key,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.value,
                    style: TextStyle(
                      fontWeight: entry.key == selected ? FontWeight.w700 : FontWeight.w500,
                      color: entry.key == selected ? cs.primary : cs.onSurface,
                    ),
                  ),
                ),
                if (entry.key == selected) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.check_rounded, size: 18, color: cs.primary),
                ],
              ],
            ),
          ),
      ],
      child: Material(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.85),
        shape: StadiumBorder(
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.55)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.language_rounded, size: 17, color: cs.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: cs.onSurfaceVariant),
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
              l10n.launcherTagline,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 28),
            GlassSurfaceCard(
              child: Column(
                children: [
                  _FeatureRow(
                    icon: Icons.extension_outlined,
                    title: l10n.modsAndProfiles,
                    subtitle: l10n.onboardingModsDetail,
                  ),
                  Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.auto_fix_high_rounded,
                    title: l10n.smapiAndCompatibilityPatches,
                    subtitle: l10n.onboardingSmapiDetail,
                  ),
                  Divider(height: 20),
                  _FeatureRow(
                    icon: Icons.archive_outlined,
                    title: l10n.savesAndBackups,
                    subtitle: l10n.onboardingSavesDetail,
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
          Text(
            l10n.privacyAndUsage,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.privacyIntro,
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
                  children: [
                    _PolicyBlock(
                      title: l10n.filesTheLauncherReads,
                      items: [
                        l10n.privacyMods,
                        l10n.privacySaves,
                        l10n.privacyLogs,
                        l10n.privacyPreferences,
                      ],
                    ),
                    _PolicyBlock(
                      title: l10n.whatWeNeverCollect,
                      items: [
                        l10n.privacyIdentity,
                        l10n.privacyDevice,
                      ],
                    ),
                    _PolicyBlock(
                      title: l10n.storageAndNetworkAccess,
                      items: [
                        l10n.privacyStorage,
                        l10n.networkUsage,
                      ],
                    ),
                    _PolicyBlock(
                      title: l10n.gameRequirements,
                      items: [
                        l10n.gameFilesNotice,
                        l10n.installGameNotice,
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
                  Expanded(
                    child: Text(
                      l10n.acceptTerms,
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
                  onPressed: () => SystemNavigator.pop(),
                  child: Text(l10n.declineAndExit),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _privacyAgreed ? () => _goTo(2) : null,
                  child: Text(l10n.agreeAndContinue),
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
              Expanded(
                child: Text(
                  l10n.setupAndAppearance,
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
                label: Text(l10n.checkAgain),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.deviceCheckResults,
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),

          _CheckTile(
            ok: gameReady,
            title: l10n.stardewValley,
            subtitle: st == null
                ? l10n.checkingForTheGame
                : gameReady
                    ? l10n.readyV(st.gameVersion)
                    : st.gameInstalled
                        ? st.unsupportedDetail(context.l10n, l10n.latest)
                        : l10n.onboardingGameMissing,
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: st?.smapiInstalled == true,
            title: l10n.smapiAndCompatibilityPatches,
            subtitle: st == null
                ? l10n.checkingSetup
                : !st.smapiInstalled
                    ? l10n.onboardingSmapiMissing
                    : l10n.smapiCheck(
                        st.smapiVersion.isNotEmpty ? 'SMAPI v${st.smapiVersion}' : l10n.smapiReady,
                        st.modFixTotalCount > 0 ? l10n.patchCount(st.modFixTotalCount) : l10n.getPatches,
                      ),
          ),
          const SizedBox(height: 10),
          _CheckTile(
            ok: true,
            title: l10n.localDataFolder,
            subtitle: l10n.dataFolderReady,
          ),
          const SizedBox(height: 18),

          SectionHeader(title: l10n.displayModeHint),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 'system',
                  icon: const Icon(Icons.brightness_auto_rounded, size: 16),
                  label: AutoMarqueeText(l10n.systemMode),
                ),
                ButtonSegment(
                  value: 'light',
                  icon: const Icon(Icons.light_mode_outlined, size: 16),
                  label: AutoMarqueeText(l10n.light),
                ),
                ButtonSegment(
                  value: 'dark',
                  icon: const Icon(Icons.dark_mode_outlined, size: 16),
                  label: AutoMarqueeText(l10n.dark),
                ),
              ],
              selected: {_s.darkMode},
              onSelectionChanged: (sel) {
                LauncherApi.instance.haptic();
                _update((s) => s.copyWith(darkMode: sel.first));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPluginsPage(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final recommended = _pluginSpecs.where((p) => p.recommended).toList();
    final optional = _pluginSpecs.where((p) => !p.recommended).toList();

    Widget buildPluginTile(_OnboardingPluginSpec spec) {
      final installed = _isInstalled(spec.id);
      final selected = installed || _selectedPlugins.contains(spec.id);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          tintColor: selected && !installed
              ? cs.primaryContainer.withValues(alpha: 0.36)
              : null,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: installed
                ? null
                : () {
                    LauncherApi.instance.haptic();
                    setState(() {
                      if (_selectedPlugins.contains(spec.id)) {
                        _selectedPlugins.remove(spec.id);
                      } else {
                        _selectedPlugins.add(spec.id);
                      }
                    });
                  },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    spec.icon,
                    size: 19,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              spec.title(l10n),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (installed) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: cs.secondaryContainer,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                l10n.onboardingPluginInstalledTag,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        spec.description(l10n),
                        style: TextStyle(
                          fontSize: 11.8,
                          color: cs.onSurfaceVariant,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Checkbox(
                  value: selected,
                  onChanged: installed
                      ? null
                      : (v) {
                          LauncherApi.instance.haptic();
                          setState(() {
                            if (v == true) {
                              _selectedPlugins.add(spec.id);
                            } else {
                              _selectedPlugins.remove(spec.id);
                            }
                          });
                        },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.onboardingPluginsTitle,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
          const SizedBox(height: 8),
          GlassSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            tintColor: cs.secondaryContainer.withValues(alpha: 0.45),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: cs.onSecondaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.onboardingPluginsAdvice,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSecondaryContainer,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionHeader(title: l10n.onboardingPluginsRecommendedSection),
          for (final spec in recommended) buildPluginTile(spec),
          const SizedBox(height: 6),
          SectionHeader(title: l10n.onboardingPluginsOptionalSection),
          for (final spec in optional) buildPluginTile(spec),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final dots = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < _totalPages; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == _page ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == _page
                  ? cs.primary
                  : cs.onSurfaceVariant.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
      ],
    );

    final row = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: dots,
        ),
        Row(
          children: [
            if (_page > 0) ...[
              TextButton.icon(
                onPressed: () => _goTo(_page - 1),
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: Text(l10n.back),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: _page == 1
                    ? const SizedBox.shrink()
                    : _page == _totalPages - 1
                        ? FilledButton.icon(
                            onPressed: _finish,
                            icon: const Icon(Icons.check_rounded, size: 17),
                            label: AutoMarqueeText(
                              _selectedPlugins.isNotEmpty
                                  ? l10n.onboardingInstallAndStart(_selectedPlugins.length)
                                  : l10n.getStarted,
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: () => _goTo(_page + 1),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                            label: AutoMarqueeText(l10n.next),
                            iconAlignment: IconAlignment.end,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                          ),
              ),
            ),
          ],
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
