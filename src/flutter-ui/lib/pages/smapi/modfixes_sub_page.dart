part of '../smapi_page.dart';

enum _PatchCategory { all, controlsUi, utilityCoop, framework, modFix }

class _ModFixesSubPage extends StatefulWidget {
  final List<ModFixPlugin> initialFixes;
  final int initialPluginUpdateCount;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _ModFixesSubPage({
    required this.initialFixes,
    this.initialPluginUpdateCount = 0,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_ModFixesSubPage> createState() => _ModFixesSubPageState();
}

class _ModFixesSubPageState extends State<_ModFixesSubPage> with LocalizedState<_ModFixesSubPage> {
  late List<ModFixPlugin> _fixes;
  StreamSubscription<NativeEvent>? _eventSub;

  int _tab = 0; // 0 = 已安装, 1 = 在线下载中心
  _PatchCategory _category = _PatchCategory.all;
  OnlineRegistryData? _registry;
  bool _loadingOnline = false;
  bool _checkingUpdates = false;
  String? _onlineError;
  final Map<String, int> _downloadingPct = {};
  final Set<String> _expandedInstalled = {};
  final Set<String> _expandedOnline = {};
  bool _batchInstalling = false;

  @override
  void initState() {
    super.initState();
    _fixes = List.of(widget.initialFixes);
    _eventSub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'refresh') {
        _reload(syncParent: false);
      } else if (ev.name == 'downloadProgress') {
        final targetId = (ev.payload['targetId'] ?? '').toString();
        final pct = (ev.payload['percent'] as num?)?.toInt() ?? 0;
        final done = ev.payload['done'] == true;
        if (targetId.isNotEmpty && targetId != 'smapi') {
          setState(() {
            if (done) {
              _downloadingPct.remove(targetId);
            } else {
              _downloadingPct[targetId] = pct;
            }
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _reload({bool syncParent = true}) async {
    final loaded = await LauncherApi.instance.smapi.getModFixes();
    if (mounted) {
      setState(() => _fixes = loaded);
    }
    if (_registry != null) {
      _loadOnlineRegistry(force: false);
    }
    if (syncParent) await widget.onRefresh();
  }

  Future<void> _loadOnlineRegistry({bool force = false, bool refreshLocal = false}) async {
    setState(() {
      _loadingOnline = true;
      _onlineError = null;
    });
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: force);
      if (reg != null && mounted) {
        setState(() => _registry = reg);
      }
      if (refreshLocal) {
        final local = await LauncherApi.instance.smapi.getModFixes();
        if (mounted) {
          setState(() => _fixes = local);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _onlineError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingOnline = false);
    }
  }

  Future<void> _installOnlinePlugin(OnlinePluginItem item) async {
    if (_downloadingPct.containsKey(item.id)) return;
    LauncherApi.instance.haptic('confirm');

    // If plugin is already installed, verify latest cloud version before downloading
    if (item.installed) {
      try {
        final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
        if (reg != null && mounted) {
          setState(() => _registry = reg);
          final latest = reg.plugins.where((p) => p.id.toLowerCase() == item.id.toLowerCase()).firstOrNull;
          if (latest != null && latest.status == 'up_to_date') {
            widget.onToast(l10n.patchUpToDate(l10n.patchName(item.id, item.name), latest.version));
            return;
          }
        }
      } catch (_) {}
    }

    setState(() => _downloadingPct[item.id] = 5);
    try {
      await LauncherApi.instance.smapi.installOnlineModFix(item.id);
      final name = l10n.patchName(item.id, item.name);
      widget.onToast(item.status == 'update_available' ? l10n.updated(name) : l10n.patchInstalledMessage(name));
      await _reload();
      await _loadOnlineRegistry(force: false);
    } catch (e) {
      widget.onToast(l10n.couldNotDownload(l10n.patchName(item.id, item.name), formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _downloadingPct.remove(item.id));
    }
  }

  Future<void> _checkPluginUpdates() async {
    if (_checkingUpdates || _batchInstalling) return;
    LauncherApi.instance.haptic();
    setState(() => _checkingUpdates = true);
    OnlineRegistryData? reg;
    try {
      final fetched = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      if (fetched != null && mounted) {
        reg = fetched;
        setState(() => _registry = reg);
      }
    } catch (e) {
      widget.onToast(l10n.updateCheckFailed(formatRpcError(e, l10n)));
      if (mounted) setState(() => _checkingUpdates = false);
      return;
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }

    if (!mounted || reg == null) return;
    final updatable = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    if (updatable.isEmpty) {
      widget.onToast(l10n.allInstalledPatchesUpToDate(_fixes.length));
      return;
    }

    final lines = updatable
        .map((p) => '· ${l10n.patchName(p.id, p.name)}: v${p.installedVersion} → v${p.version}')
        .join('\n');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.patchUpdateCount(updatable.length)),
        content: SingleChildScrollView(child: Text(lines)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.skipUpdate)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.updateNowCount(updatable.length)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _installBatch(updatable, isUpdateOnly: true);
    }
  }

  Future<void> _installBatch(List<OnlinePluginItem> targets, {bool isUpdateOnly = false}) async {
    if (targets.isEmpty || _batchInstalling) return;
    LauncherApi.instance.haptic('confirm');
    setState(() => _batchInstalling = true);
    int okCount = 0;
    try {
      for (final item in targets) {
        if (!mounted) break;
        setState(() => _downloadingPct[item.id] = 5);
        try {
          await LauncherApi.instance.smapi.installOnlineModFix(item.id);
          okCount++;
        } catch (e) {
          widget.onToast(
            l10n.patchOperationFailed(l10n.patchName(item.id, item.name), isUpdateOnly ? l10n.update : l10n.install, formatRpcError(e, l10n)),
          );
        } finally {
          if (mounted) setState(() => _downloadingPct.remove(item.id));
        }
      }
      widget.onToast(l10n.patchBatchResult(okCount, targets.length, isUpdateOnly ? l10n.update : l10n.install));
      await _reload();
      await _loadOnlineRegistry(force: false);
    } finally {
      if (mounted) setState(() => _batchInstalling = false);
    }
  }

  Future<void> _toggle(ModFixPlugin item, bool val) async {
    LauncherApi.instance.haptic();
    setState(() {
      _fixes = _fixes
          .map((f) => f.id == item.id
              ? ModFixPlugin(
                  id: f.id,
                  name: f.name,
                  description: f.description,
                  targetModId: f.targetModId,
                  version: f.version,
                  enabled: val,
                  configurable: f.configurable,
                  configEditor: f.configEditor,
                  hotReload: f.hotReload,
                )
              : f)
          .toList();
    });
    try {
      await LauncherApi.instance.smapi.toggleModFix(item.id, val);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.couldNotTogglePlugin(formatRpcError(e, l10n)));
      await _reload();
    }
  }

  Future<void> _openPluginSettings(ModFixPlugin item) async {
    LauncherApi.instance.haptic();
    if (item.configEditor == 'screen_key_overlay') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ScreenKeyPage(onToast: widget.onToast)),
      );
      return;
    }

    try {
      final payload = await LauncherApi.instance.smapi.getPluginConfig(item.id);
      if (!mounted || payload == null) return;
      final cfg = payload['config'] is Map
          ? Map<String, dynamic>.from(payload['config'] as Map)
          : <String, dynamic>{};
      final schema = (payload['schema'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final hotReload = payload['hotReload'] == true || item.hotReload;
      if (schema.isEmpty) {
        widget.onToast(l10n.noSettingsForThisPlugin);
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => _PluginConfigSheet(
          plugin: item,
          hotReload: hotReload,
          schema: schema,
          initialConfig: cfg,
          onSaved: () => widget.onToast(l10n.pluginSettingsSaved(l10n.patchName(item.id, item.name))),
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast(l10n.couldNotReadPatchSettings(formatRpcError(e, l10n)));
    }
  }

  Future<void> _deletePlugin(ModFixPlugin item) async {
    final displayName = l10n.patchName(item.id, item.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.uninstallPatch),
        content: Text(l10n.uninstallPatchDetail(displayName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.uninstall),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.smapi.deleteModFix(item.id);
      widget.onToast(l10n.uninstalled(displayName));
      await _reload();
    } catch (e) {
      widget.onToast(l10n.couldNotUninstall(formatRpcError(e, l10n)));
    }
  }

  void _switchTab(int next) {
    LauncherApi.instance.haptic();
    setState(() => _tab = next);
    if (next == 1 && !_loadingOnline) {
      _loadOnlineRegistry(force: true, refreshLocal: true);
    }
  }

  static const Set<String> _controlsUiIds = {
    'virtualjoypadenhancer',
    'screenkeyoverlay',
    'menuautofit',
    'mobilemoduifix',
    'titleexitbutton',
  };

  static const Set<String> _utilityCoopIds = {
    'smartsavebackup',
    'heavymodperffix',
    'mobilecoopenhancer',
  };

  static const Set<String> _frameworkIds = {
    'spacecorefix',
    'svefix',
    'sunberryvillagefix',
    'farmtypemanagerfix',
    'custommuseumframeworkfix',
    'custombackpackfix',
  };

  _PatchCategory _classifyPlugin(String id, String targetModId) {
    final key = id.trim().toLowerCase();
    if (_controlsUiIds.contains(key)) return _PatchCategory.controlsUi;
    if (_utilityCoopIds.contains(key)) return _PatchCategory.utilityCoop;
    if (_frameworkIds.contains(key)) return _PatchCategory.framework;
    return targetModId.trim().isNotEmpty ? _PatchCategory.modFix : _PatchCategory.utilityCoop;
  }

  bool _matchesCategory(String id, String targetModId) {
    if (_category == _PatchCategory.all) return true;
    return _classifyPlugin(id, targetModId) == _category;
  }

  Widget _buildCategoryFilterBar(ColorScheme cs, Map<_PatchCategory, int> counts, int totalCount) {
    Widget chip(_PatchCategory cat, String label, int count, IconData icon) {
      final selected = _category == cat;
      return ChoiceChip(
        selected: selected,
        showCheckmark: false,
        avatar: Icon(
          icon,
          size: 16,
          color: selected ? cs.onSecondaryContainer : cs.onSurfaceVariant,
        ),
        label: Text('$label ($count)'),
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          if (_category == cat) return;
          LauncherApi.instance.haptic();
          setState(() => _category = cat);
        },
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(Responsive.hPad(context), 0, Responsive.hPad(context), 8),
      child: ResponsiveCenter(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              chip(_PatchCategory.all, l10n.patchCategoryAll, totalCount, Icons.apps_rounded),
              const SizedBox(width: 8),
              chip(_PatchCategory.controlsUi, l10n.patchCategoryControlsUi, counts[_PatchCategory.controlsUi] ?? 0, Icons.gamepad_outlined),
              const SizedBox(width: 8),
              chip(_PatchCategory.utilityCoop, l10n.patchCategoryUtilityCoop, counts[_PatchCategory.utilityCoop] ?? 0, Icons.auto_awesome_outlined),
              const SizedBox(width: 8),
              chip(_PatchCategory.framework, l10n.patchCategoryFramework, counts[_PatchCategory.framework] ?? 0, Icons.extension_outlined),
              const SizedBox(width: 8),
              chip(_PatchCategory.modFix, l10n.patchCategoryModFix, counts[_PatchCategory.modFix] ?? 0, Icons.build_outlined),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: AutoMarqueeText(
            l10n.patchesPageTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_tab == 0 && _fixes.isNotEmpty) ...[
              HeaderActionButton(
                icon: Icons.system_update_alt_rounded,
                tooltip: l10n.checkForPatchUpdates,
                showBadge: (_registry != null
                        ? _registry!.plugins.where((p) => p.installed && p.status == 'update_available').length
                        : widget.initialPluginUpdateCount) >
                    0,
                onPressed: (_checkingUpdates || _batchInstalling) ? null : _checkPluginUpdates,
              ),
              const SizedBox(width: 14),
            ],
            if (_tab == 1) ...[
              HeaderActionButton(
                icon: Icons.refresh_rounded,
                tooltip: l10n.reloadCatalog,
                onPressed: _loadingOnline ? null : () => _loadOnlineRegistry(force: true, refreshLocal: true),
              ),
              const SizedBox(width: 14),
            ],
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(Responsive.hPad(context), 4, Responsive.hPad(context), 10),
              child: ResponsiveCenter(
                maxWidth: 460,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 0,
                        icon: const Icon(Icons.inventory_2_outlined, size: 17),
                        label: AutoMarqueeText(l10n.installedCount(_fixes.length)),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: const Icon(Icons.cloud_download_outlined, size: 17),
                        label: AutoMarqueeText(l10n.catalog),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => _switchTab(s.first),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _tab == 0 ? _buildInstalledTab(cs) : _buildOnlineTab(cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstalledTab(ColorScheme cs) {
    final hPad = Responsive.hPad(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    if (_fixes.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 32 + bottomInset),
          children: [
            ResponsiveCenter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmptyStateCard(
                    icon: Icons.build_circle_outlined,
                    title: l10n.noPatchesInstalled,
                    subtitle: l10n.noPatchesHint,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _switchTab(1),
                    icon: const Icon(Icons.cloud_download_outlined, size: 18),
                    label: Text(l10n.browseCatalog),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final counts = <_PatchCategory, int>{};
    for (final f in _fixes) {
      final cat = _classifyPlugin(f.id, f.targetModId);
      counts[cat] = (counts[cat] ?? 0) + 1;
    }
    final visibleFixes = _fixes.where((f) => _matchesCategory(f.id, f.targetModId)).toList();

    return Column(
      children: [
        _buildCategoryFilterBar(cs, counts, _fixes.length),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32 + bottomInset),
              children: [
                ResponsiveCenter(
                  child: visibleFixes.isEmpty
                      ? EmptyStateCard(
                          icon: Icons.filter_list_off_rounded,
                          title: l10n.noPatchesInCategory,
                          subtitle: l10n.noPatchesInCategoryHint,
                        )
                      : ResponsiveTwoColumn(
                          gap: 10,
                          columnGap: 14,
                          children: [
                            for (final f in visibleFixes) _buildInstalledPluginCard(cs, f),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnifiedPluginCard({
    required ColorScheme cs,
    required String title,
    required String metaLine,
    required String description,
    required bool active,
    required bool expanded,
    required VoidCallback onToggleExpand,
    required Widget trailing,
    bool dimmed = false,
    bool highlightMeta = false,
    String? badgeLabel,
    int? downloadPct,
    Widget? expandedFooter,
  }) {
    return Opacity(
      opacity: dimmed ? 0.72 : 1.0,
      child: GlassSurfaceCard(
        borderRadius: 22,
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        onTap: onToggleExpand,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    LetterAvatar(letter: title, size: 38, active: active),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (expanded)
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                              ),
                            )
                          else
                            AutoMarqueeText(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: AutoMarqueeText(
                                  metaLine,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: highlightMeta ? FontWeight.w600 : FontWeight.w500,
                                    color: highlightMeta ? cs.primary : cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              if (badgeLabel != null && badgeLabel.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badgeLabel,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    trailing,
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: Text(
                      description,
                      maxLines: expanded ? null : 2,
                      overflow: expanded ? null : TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurfaceVariant,
                        height: 1.48,
                      ),
                    ),
                  ),
                ],
                if (downloadPct != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(value: (downloadPct.clamp(5, 100)) / 100.0, minHeight: 5),
                  ),
                ],
                if (expandedFooter != null)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: expanded ? expandedFooter : const SizedBox.shrink(),
                  ),
              ],
            ),
      ),
    );
  }

  Widget _buildInstalledPluginCard(ColorScheme cs, ModFixPlugin f) {
    final displayName = l10n.patchName(f.id, f.name);
    final expanded = _expandedInstalled.contains(f.id);
    final metaLine = l10n.patchVersion(f.version, f.enabled ? '' : l10n.disabledSuffix);

    return _buildUnifiedPluginCard(
      cs: cs,
      title: displayName,
      metaLine: metaLine,
      description: f.description,
      active: f.enabled,
      dimmed: !f.enabled,
      expanded: expanded,
      badgeLabel: f.configurable ? l10n.configurable : null,
      onToggleExpand: () {
        LauncherApi.instance.haptic();
        setState(() {
          if (expanded) {
            _expandedInstalled.remove(f.id);
          } else {
            _expandedInstalled.add(f.id);
          }
        });
      },
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: f.name,
            child: Switch(
              value: f.enabled,
              onChanged: (v) => _toggle(f, v),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          SizedBox(
            width: 22,
            child: AnimatedRotation(
              turns: expanded ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 19,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      expandedFooter: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          children: [
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                if (f.configurable) ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _openPluginSettings(f),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(l10n.patchSettings, style: TextStyle(fontSize: 12.5)),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else
                  const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => _deletePlugin(f),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: cs.error,
                    side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(l10n.uninstall, style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnlineTab(ColorScheme cs) {
    if (_loadingOnline && _registry == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(l10n.loadingPatchCatalog),
          ],
        ),
      );
    }

    final hPad = Responsive.hPad(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    if (_onlineError != null && _registry == null) {
      return RefreshIndicator(
        onRefresh: () => _loadOnlineRegistry(force: true, refreshLocal: true),
        child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 32 + bottomInset),
          children: [
            ResponsiveCenter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmptyStateCard(
                    icon: Icons.cloud_off_rounded,
                    title: l10n.cannotConnectToPatchRepository,
                    subtitle: _onlineError!,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _loadOnlineRegistry(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l10n.reconnect),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final reg = _registry;
    if (reg == null || reg.plugins.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadOnlineRegistry(force: true, refreshLocal: true),
        child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 32 + bottomInset),
          children: [
            ResponsiveCenter(
              child: EmptyStateCard(
                icon: Icons.cloud_queue_rounded,
                title: l10n.noPatchesAvailable,
                subtitle: l10n.pullDownToRefreshLater,
              ),
            ),
          ],
        ),
      );
    }

    final updatableList = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    final missingList = reg.plugins.where((p) => !p.installed).toList();
    final counts = <_PatchCategory, int>{};
    for (final p in reg.plugins) {
      final cat = _classifyPlugin(p.id, p.targetModId);
      counts[cat] = (counts[cat] ?? 0) + 1;
    }
    final visibleOnline = reg.plugins.where((p) => _matchesCategory(p.id, p.targetModId)).toList();

    return Column(
      children: [
        _buildCategoryFilterBar(cs, counts, reg.plugins.length),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _loadOnlineRegistry(force: true, refreshLocal: true),
            child: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32 + bottomInset),
              children: [
                ResponsiveCenter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bolt_rounded, size: 15, color: cs.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: AutoMarqueeText(
                              l10n.patchSource(reg.activeMirrorName.isNotEmpty ? reg.activeMirrorName : l10n.automatic, reg.plugins.length),
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ),
                          if (updatableList.isNotEmpty)
                            TextButton.icon(
                              onPressed: _batchInstalling ? null : () => _installBatch(updatableList, isUpdateOnly: true),
                              icon: _batchInstalling
                                  ? const SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.system_update_alt_rounded, size: 16),
                              label: Text(_batchInstalling ? l10n.updating : l10n.updatePatchCount(updatableList.length)),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                            )
                          else if (missingList.isNotEmpty)
                            TextButton.icon(
                              onPressed: _batchInstalling ? null : () => _installBatch(missingList),
                              icon: _batchInstalling
                                  ? const SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.download_for_offline_outlined, size: 16),
                              label: Text(_batchInstalling ? l10n.installing : l10n.installAllCount(missingList.length)),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (visibleOnline.isEmpty)
                        EmptyStateCard(
                          icon: Icons.filter_list_off_rounded,
                          title: l10n.noPatchesInCategory,
                          subtitle: l10n.noPatchesInCategoryHint,
                        )
                      else
                        ResponsiveTwoColumn(
                          gap: 10,
                          columnGap: 14,
                          children: [for (final item in visibleOnline) _buildOnlinePluginCard(cs, item)],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOnlinePluginCard(ColorScheme cs, OnlinePluginItem item) {
    final pct = _downloadingPct[item.id];
    final isDownloading = pct != null;
    final expanded = _expandedOnline.contains(item.id);
    final sizeText = formatBytes(item.sizeBytes, hideZero: true);
    final hasUpdate = item.status == 'update_available';
    final metaLine = hasUpdate && item.installedVersion.isNotEmpty
        ? 'v${item.installedVersion} → v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}'
        : 'v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}';

    final Widget trailing;
    if (isDownloading) {
      trailing = SizedBox(
        width: 56,
        child: Center(
          child: Text(
            '$pct%',
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ),
      );
    } else if (item.status == 'up_to_date') {
      trailing = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_rounded, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 3),
            Text(
              l10n.installed,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    } else if (hasUpdate) {
      trailing = FilledButton(
        onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(l10n.update, style: TextStyle(fontSize: 12.5)),
      );
    } else {
      trailing = FilledButton.tonal(
        onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(l10n.downloadPatch, style: TextStyle(fontSize: 12.5)),
      );
    }

    return _buildUnifiedPluginCard(
      cs: cs,
      title: l10n.patchName(item.id, item.name),
      metaLine: metaLine,
      description: item.description,
      active: item.installed,
      expanded: expanded,
      highlightMeta: hasUpdate,
      downloadPct: pct,
      onToggleExpand: () {
        LauncherApi.instance.haptic();
        setState(() {
          if (expanded) {
            _expandedOnline.remove(item.id);
          } else {
            _expandedOnline.add(item.id);
          }
        });
      },
      trailing: trailing,
    );
  }
}

