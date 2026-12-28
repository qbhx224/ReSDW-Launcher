import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../widgets/md3_components.dart';
import '../widgets/mod_profiles_sheet.dart';
import 'mods/mod_downloads_page.dart';

part 'mods/mod_widgets.dart';
part 'mods/mod_config_sheet.dart';
part 'mods/import_menu_sheets.dart';

const _contentPackFrameworks = {
  'pathoschild.contentpatcher': 'CP',
  'peacefulend.alternativetextures': 'AT',
  'peacefulend.fashionsense': 'FS',
  'spacechase0.jsonassets': 'JA',
  'esca.farmtypemanager': 'FTM',
  'platonymous.tmxloader': 'TMX',
  'digus.producerframeworkmod': 'PFM',
  'cherry.shoptileframework': 'STF',
  'digus.mailframeworkmod': 'MFM',
  'spacechase0.dynamicgameassets': 'DGA',
};
final _contentPackNameTag = RegExp(r'^\s*\[([A-Za-z]{2,4})\]');

String formatContentPackBadge(ModItem mod, AppLocalizations l10n) {
  final framework = _contentPackFrameworks[mod.contentPackFor?.toLowerCase()];
  final tag = framework ??
      _contentPackNameTag.firstMatch(mod.name)?.group(1)?.toUpperCase();
  return tag == null ? l10n.contentPack : l10n.frameworkPack(tag);
}

class ModsPage extends StatefulWidget {
  final List<ModItem> mods;
  final ModProfilesState profiles;
  final String initialFilter;
  final ModUpdateCheckResult? modUpdates;
  final bool checkingModUpdates;
  final ValueChanged<ModUpdateCheckResult>? onModUpdatesChanged;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onModsChanged;
  final void Function(String msg) onToast;

  const ModsPage({
    super.key,
    required this.mods,
    this.profiles = const ModProfilesState(),
    required this.initialFilter,
    this.modUpdates,
    this.checkingModUpdates = false,
    this.onModUpdatesChanged,
    required this.onRefresh,
    required this.onModsChanged,
    required this.onToast,
  });

  @override
  State<ModsPage> createState() => ModsPageState();
}

class ModsPageState extends State<ModsPage> with SingleTickerProviderStateMixin, LocalizedState<ModsPage> {
  static const double _titleHeight = 70;
  static const double _searchHeight = 48;
  static const double _filterHeight = 32;
  static const double _headerSpacing = 8;
  static const double _headerFade = 14;

  final _searchCtrl = TextEditingController();
  final _listCtrl = ScrollController();
  late final AnimationController _highlight;
  GlobalKey? _targetCardKey;
  String? _targetPath;
  int _revealRequest = 0;
  (int first, int last)? _laidOutRows;
  Timer? _searchTimer;
  String _query = '';
  bool _hasSearchText = false;
  late int _enabledCount, _disabledCount, _issueCount, _configurableCount, _contentPackCount;
  final Map<String, int> _compatIssueCounts = {};
  final Set<String> _compatActions = {};
  late ({int all, int updatable, int enabled, int disabled, int issues}) _filterCounts;
  (List<ModItem>, Map<String, ModUpdateInfo>, String, String, bool, bool, String, int)? _filterKey;
  late List<ModItem> _filtered;

  late String _filter; // all | updatable | enabled | disabled | issues | compat
  String _sortBy = 'default'; // default | updates | recent | name | issues
  bool _onlyConfigurable = false;
  bool _onlyContentPack = false;
  bool _showFilters = false;
  final Set<String> _expanded = {};
  Map<String, ModUpdateInfo> _updatesById = const {};
  Set<String> _updatePaths = const {};
  bool _changingIgnore = false;

  // Multi-select batch mode
  bool _selectionMode = false;
  final Set<String> _selectedPaths = {};
  bool _batchBusy = false;
  final Map<String, bool> _optimisticEnabled = {};
  final Map<String, String> _optimisticAliases = {};
  int _aliasRevision = 0;
  int _activeDownloadCount = 0;
  StreamSubscription<NativeEvent>? _downloadEventSub;
  bool _downloadsPageOpen = false;

  /// Called by the root PopScope on system back gesture.
  /// Returns true if multi-select mode was active and has now been dismissed.
  bool handleBack() {
    if (_selectionMode) {
      _exitSelection();
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _highlight = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _targetPath = null);
        }
      });
    _filter = widget.initialFilter;
    _countMods();
    _showFilters = _filter != 'all';
    _syncUpdates();
    _downloadEventSub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'modDownloadsChanged') {
        final active = (ev.payload['activeCount'] as num?)?.toInt() ?? 0;
        if (active != _activeDownloadCount) {
          setState(() => _activeDownloadCount = active);
        }
      } else if (ev.name == 'openModDownloads') {
        _openModDownloadsPage();
      }
    });
  }

  Future<void> _openModDownloadsPage() async {
    if (_downloadsPageOpen || !mounted) return;
    _downloadsPageOpen = true;
    LauncherApi.instance.haptic();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ModDownloadsPage(
            onModsChanged: widget.onModsChanged,
            onOpenBrowser: _openModBrowserHome,
            onToast: widget.onToast,
          ),
        ),
      );
    } finally {
      _downloadsPageOpen = false;
    }
  }

  @override
  void didUpdateWidget(covariant ModsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != oldWidget.initialFilter) {
      _filter = widget.initialFilter;
      if (_filter != 'all') _showFilters = true;
    }
    final modsChanged = !identical(widget.mods, oldWidget.mods);
    if (modsChanged ||
        !identical(widget.modUpdates, oldWidget.modUpdates) ||
        widget.checkingModUpdates != oldWidget.checkingModUpdates) {
      _syncUpdates();
    }
    if (!modsChanged) return;
    _optimisticEnabled.clear();
    _optimisticAliases.clear();
    _countMods();
    if (_selectedPaths.isEmpty) return;
    // Prune deleted paths from selection
    final existing = widget.mods.map((m) => m.folderPath).toSet();
    _selectedPaths.removeWhere((p) => !existing.contains(p));
    if (_selectionMode && _selectedPaths.isEmpty) {
      _selectionMode = false;
    }
  }

  @override
  void dispose() {
    _downloadEventSub?.cancel();
    _searchTimer?.cancel();
    _searchCtrl.dispose();
    _listCtrl.dispose();
    _highlight.dispose();
    super.dispose();
  }

  double _scaledTitleHeight(double scale) => _titleHeight + (scale - 1.0) * 44.0;
  double _scaledSearchHeight(double scale) => _searchHeight + (scale - 1.0) * 18.0;
  double _scaledFilterHeight(double scale) => _filterHeight + (scale - 1.0) * 18.0;

  double _headerHeightFor(double scale) => 14 + _scaledTitleHeight(scale) + _headerSpacing + _scaledSearchHeight(scale)
      + (_showFilters ? _headerSpacing + _scaledFilterHeight(scale) : 0) + _headerFade;

  void showFilter(String filter) {
    setState(() {
      _filter = filter;
      if (filter != 'all') _showFilters = true;
    });
    if (_listCtrl.hasClients) _listCtrl.jumpTo(0);
  }

  Future<void> _chooseBatchIgnoreMode() async {
    if (_updatesById.isEmpty) return;
    LauncherApi.instance.haptic();
    final count = _updatesById.length;
    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, sheetBottomPadding(sheetContext, extra: 12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(8, 2, 8, 8),
              child: Text(l10n.modUpdateAlerts, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.skip_next_rounded),
              title: Text(l10n.skipTheseUpdates),
              subtitle: Text(l10n.skipVersionCount(count)),
              onTap: () => Navigator.pop(sheetContext, 'version'),
            ),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.notifications_off_outlined),
              title: Text(l10n.muteTheseMods),
              subtitle: Text(l10n.muteModsDetail(count)),
              onTap: () => Navigator.pop(sheetContext, 'all'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || mode == null) return;
    final items = [
      for (final entry in _updatesById.entries)
        (
          uniqueId: entry.value.uniqueId.isNotEmpty ? entry.value.uniqueId : entry.key,
          version: mode == 'version' ? entry.value.latestVersion : null,
        ),
    ];
    await _changeIgnoreRule(() => LauncherApi.instance.mods.ignoreModUpdatesBatch(
      items,
      mode: mode,
    ));
    if (mounted && _filter == 'updatable' && _updatesById.isEmpty) {
      setState(() => _filter = 'all');
    }
  }

  Future<void> _chooseIgnoreMode(ModItem mod, ModUpdateInfo update) async {
    LauncherApi.instance.haptic();
    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, sheetBottomPadding(sheetContext, extra: 12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(8, 2, 8, 8),
              child: Text(l10n.muteModUpdates, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.skip_next_rounded),
              title: Text(l10n.skipThisVersion),
              subtitle: Text(l10n.skipVersionDetail(update.latestVersion)),
              onTap: () => Navigator.pop(sheetContext, 'version'),
            ),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.notifications_off_outlined),
              title: Text(l10n.muteUpdates),
              subtitle: Text(l10n.stopUpdateAlertsForThisMod),
              onTap: () => Navigator.pop(sheetContext, 'all'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || mode == null) return;
    await _changeIgnoreRule(() => LauncherApi.instance.mods.ignoreModUpdate(
      mod.uniqueId,
      mode: mode,
      version: mode == 'version' ? update.latestVersion : null,
    ));
  }

  Future<void> _changeIgnoreRule(Future<ModUpdateCheckResult> Function() change) async {
    if (_changingIgnore) return;
    setState(() => _changingIgnore = true);
    try {
      final result = await change();
      if (mounted) widget.onModUpdatesChanged?.call(result);
    } catch (e) {
      if (mounted) widget.onToast(l10n.couldNotSaveAlerts(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _changingIgnore = false);
    }
  }

  void _syncUpdates() {
    final result = widget.modUpdates;
    final mods = result?.applicableMods(widget.mods) ?? const <String, ModItem>{};
    final updates = {for (final id in mods.keys) id: result!.updates[id]!};
    if (_updatesById.isEmpty && updates.isNotEmpty) _showFilters = true;
    _updatesById = updates;
    _updatePaths = {for (final mod in mods.values) mod.folderPath};
    if (updates.isEmpty && _filter == 'updatable' &&
        (result != null || !widget.checkingModUpdates)) {
      _filter = 'all';
    }
  }

  ModUpdateInfo? _updateFor(ModItem mod) => _updatePaths.contains(mod.folderPath)
      ? _updatesById[mod.uniqueId.toLowerCase()]
      : null;

  Map<String, dynamic> _browserThemePayload() {
    final cs = Theme.of(context).colorScheme;
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return {
      'isDark': cs.brightness == Brightness.dark,
      'surface': hex(cs.surface),
      'surfaceContainerLow': hex(cs.surfaceContainerLow),
      'surfaceContainer': hex(cs.surfaceContainer),
      'surfaceContainerHigh': hex(cs.surfaceContainerHigh),
      'primary': hex(cs.primary),
      'onPrimary': hex(cs.onPrimary),
      'primaryContainer': hex(cs.primaryContainer),
      'onPrimaryContainer': hex(cs.onPrimaryContainer),
      'onSurface': hex(cs.onSurface),
      'onSurfaceVariant': hex(cs.onSurfaceVariant),
      'outlineVariant': hex(cs.outlineVariant),
    };
  }

  Future<void> _openDownloadPage(String url, {ModItem? mod, ModUpdateInfo? update}) async {
    LauncherApi.instance.haptic();
    final theme = _browserThemePayload();
    try {
      if (update != null && update.source == 'github' && mod != null) {
        widget.onToast(l10n.updatingFromGitHub);
        final res = await LauncherApi.instance.mods.installGitHubModUpdate(mod.uniqueId, update.url);
        if (!mounted) return;
        if (res.installed) {
          widget.onToast(res.message.isNotEmpty ? res.message : l10n.directUpdateInstalled(_displayName(mod)));
          widget.onRefresh();
          return;
        }
        await LauncherApi.instance.system.openModBrowser(
          res.url.isNotEmpty ? res.url : url,
          title: _displayName(mod),
          theme: theme,
        );
        return;
      }
      await LauncherApi.instance.system.openModBrowser(
        url,
        title: mod != null ? _displayName(mod) : null,
        theme: theme,
      );
    } catch (e) {
      if (mounted) widget.onToast(l10n.couldNotOpenDownloadPage(formatRpcError(e, l10n)));
    }
  }

  Future<void> _showImportMenuSheet() async {
    LauncherApi.instance.haptic();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => _ImportMenuSheet(
        onInstallMod: () async {
          Navigator.pop(ctx);
          LauncherApi.instance.haptic('confirm');
          try {
            await LauncherApi.instance.mods.pickAndImportMod();
          } catch (e) {
            if (mounted) widget.onToast(l10n.couldNotOpenPicker(formatRpcError(e, l10n)));
          }
        },
        onImportPortraits: () {
          Navigator.pop(ctx);
          _openPortraitureSheet();
        },
        onImportTranslation: () async {
          Navigator.pop(ctx);
          LauncherApi.instance.haptic('confirm');
          try {
            await LauncherApi.instance.mods.pickAndImportModTranslation();
          } catch (e) {
            if (mounted) widget.onToast(l10n.couldNotOpenPicker(formatRpcError(e, l10n)));
          }
        },
        onImportOverlay: () {
          Navigator.pop(ctx);
          _pickTargetModForOverlay();
        },
      ),
    );
  }

  Future<void> _openPortraitureSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _PortraitureSheet(
        onPickPortraitFiles: (packName) async {
          LauncherApi.instance.haptic('confirm');
          try {
            await LauncherApi.instance.mods.pickAndImportPortraitPack(packName: packName);
          } catch (e) {
            if (mounted) widget.onToast(l10n.couldNotOpenPicker(formatRpcError(e, l10n)));
          }
        },
        onOpenPortraitureDownload: () {
          _openDownloadPage('https://www.nexusmods.com/stardewvalley/mods/999?tab=files');
        },
        onToast: widget.onToast,
      ),
    );
  }

  Future<void> _pickTargetModForOverlay() async {
    final target = await showModalBottomSheet<ModItem>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _TargetModPickerSheet(mods: widget.mods, displayName: _displayName),
    );
    if (target != null && mounted) {
      await _importModOverlay(target);
    }
  }

  Future<void> _openModBrowserHome() async {
    LauncherApi.instance.haptic();
    final theme = _browserThemePayload();
    try {
      await LauncherApi.instance.system.openModBrowser(
        'https://www.nexusmods.com/stardewvalley/mods/',
        title: l10n.browseModsOnline,
        theme: theme,
      );
    } catch (e) {
      if (mounted) widget.onToast(l10n.couldNotOpenDownloadPage(formatRpcError(e, l10n)));
    }
  }

  Future<void> revealMod(String folderPath) async {
    final request = ++_revealRequest;
    _highlight.stop();
    final index = widget.mods.indexWhere((mod) => mod.folderPath == folderPath);
    if (index < 0) {
      setState(() => _targetPath = null);
      widget.onToast(l10n.modNoLongerListed);
      return;
    }

    final mod = widget.mods[index];
    final query = _searchCtrl.text.trim().toLowerCase();
    final resetFilters = !_matchesStatus(mod, _filter) || !_matchesSearchAndOptions(mod, query);
    _searchTimer?.cancel();
    final cardKey = GlobalKey();
    setState(() {
      _targetPath = folderPath;
      _targetCardKey = cardKey;
      if (resetFilters) {
        _filter = 'all';
        _onlyConfigurable = false;
        _onlyContentPack = false;
        _searchCtrl.clear();
        _hasSearchText = false;
      }
      _query = resetFilters ? '' : query;
    });

    double? earlierOffset;
    double? laterOffset;
    List<ModItem>? previousList;
    int? previousColumns;
    // Rows have variable heights. Use the laid-out range to correct offset estimates.
    for (var attempt = 0; attempt < 24; attempt++) {
      await SchedulerBinding.instance.endOfFrame;
      if (!mounted || request != _revealRequest) return;

      final filtered = _filteredMods;
      final targetIndex = filtered.indexWhere((mod) => mod.folderPath == folderPath);
      if (targetIndex < 0) break;
      final laidOut = _laidOutRows;
      if (!_listCtrl.hasClients || laidOut == null) continue;
      final position = _listCtrl.position;
      final card = cardKey.currentContext?.findRenderObject();
      if (card != null && card.attached) {
        final top = RenderAbstractViewport.of(card).getOffsetToReveal(card, 0).offset;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
        final header = MediaQuery.paddingOf(context).top + _headerHeightFor(textScale) + 4;
        final offset = (top - header)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
        if ((position.pixels - offset).abs() > 0.5) {
          await position.animateTo(offset,
              duration: const Duration(milliseconds: 160), curve: Curves.easeOutCubic);
        }
        if (!mounted || request != _revealRequest) return;
        if (cardKey.currentContext == null) break;
        setState(() {
          unawaited(_highlight.forward(from: 0));
        });
        return;
      }

      final columns = Responsive.isTablet(context) && filtered.length > 1 ? 2 : 1;
      if (!identical(previousList, filtered) || previousColumns != columns) {
        earlierOffset = null;
        laterOffset = null;
        previousList = filtered;
        previousColumns = columns;
      }
      final row = targetIndex ~/ columns;
      final before = row < laidOut.$1;
      if (before) {
        laterOffset = position.pixels;
      } else {
        earlierOffset = position.pixels;
      }
      final double next;
      if (earlierOffset != null && laterOffset != null) {
        next = (earlierOffset + laterOffset) / 2;
      } else {
        final rows = (filtered.length + columns - 1) ~/ columns;
        final averageHeight = (position.maxScrollExtent + position.viewportDimension) / rows;
        final distance = before ? laidOut.$1 - row : math.max(1, row - laidOut.$2);
        final step = math.max(position.viewportDimension * 0.7, distance * averageHeight);
        next = before ? math.max(position.minScrollExtent, position.pixels - step) : position.pixels + step;
      }
      if ((position.pixels - next).abs() < 0.5) break;
      position.jumpTo(next);
    }

    setState(() => _targetPath = null);
    widget.onToast(widget.mods.any((mod) => mod.folderPath == folderPath)
        ? l10n.cannotLocateModTryAgain
        : l10n.modNoLongerListed);
  }

  void _enterSelection(ModItem mod) {
    LauncherApi.instance.haptic('confirm');
    setState(() {
      _selectionMode = true;
      _selectedPaths.add(mod.folderPath);
    });
  }

  void _toggleSelection(ModItem mod) {
    LauncherApi.instance.haptic();
    setState(() {
      if (_selectedPaths.contains(mod.folderPath)) {
        _selectedPaths.remove(mod.folderPath);
        if (_selectedPaths.isEmpty) _selectionMode = false;
      } else {
        _selectedPaths.add(mod.folderPath);
      }
    });
  }

  void _exitSelection() {
    LauncherApi.instance.haptic();
    setState(() {
      _selectionMode = false;
      _selectedPaths.clear();
    });
  }

  Future<void> _batchToggle(bool enable) async {
    if (_selectedPaths.isEmpty || _batchBusy) return;
    setState(() => _batchBusy = true);
    LauncherApi.instance.haptic('confirm');
    final targets = widget.mods
        .where((m) => _selectedPaths.contains(m.folderPath) && !m.broken && m.enabled != enable)
        .toList();
    if (targets.isEmpty) {
      if (mounted) {
        widget.onToast(enable ? l10n.selectionAlreadyEnabled : l10n.selectionAlreadyDisabled);
        _exitSelection();
        setState(() => _batchBusy = false);
      }
      return;
    }
    try {
      final changed = await LauncherApi.instance.mods.toggleMods(
        targets.map((m) => m.folderPath).toList(), enable,
      );
      if (!mounted) return;
      widget.onToast(enable ? l10n.modsEnabled(changed) : l10n.modsDisabled(changed));
      _exitSelection();
    } catch (e) {
      if (mounted) widget.onToast(l10n.batchActionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) await widget.onModsChanged();
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _batchBackup() async {
    if (_selectedPaths.isEmpty || _batchBusy) return;
    setState(() => _batchBusy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final res = await LauncherApi.instance.mods.backupMods(_selectedPaths.toList());
      widget.onToast(l10n.modsBackedUp(res.count));
      _exitSelection();
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.batchBackupFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _batchDelete() async {
    if (_selectedPaths.isEmpty || _batchBusy) return;
    final count = _selectedPaths.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.confirmDeleteMods),
        content: Text(l10n.deleteModsDetail(count)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteCount(count)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _batchBusy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final deleted = await LauncherApi.instance.mods.deleteMods(_selectedPaths.toList());
      widget.onToast(l10n.modsDeleted(deleted));
      _exitSelection();
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.batchDeletionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _toggleMod(ModItem mod) async {
    final targetEnabled = !(_optimisticEnabled[mod.folderPath] ?? mod.enabled);
    LauncherApi.instance.haptic();
    setState(() => _optimisticEnabled[mod.folderPath] = targetEnabled);
    try {
      await LauncherApi.instance.mods.toggleMod(mod.folderPath, targetEnabled);
      await widget.onModsChanged();
    } catch (e) {
      if (mounted) {
        setState(() => _optimisticEnabled.remove(mod.folderPath));
        widget.onToast(l10n.actionFailed(formatRpcError(e, l10n)));
      }
    }
  }

  Future<void> _applyCompatAction(
    ModItem mod,
    Future<void> Function() apply,
    String successMessage,
  ) async {
    if (_compatActions.contains(mod.folderPath)) return;
    LauncherApi.instance.haptic('confirm');
    setState(() => _compatActions.add(mod.folderPath));
    try {
      await apply();
      if (!mounted) return;
      widget.onToast(successMessage);
      await widget.onModsChanged();
    } catch (e) {
      if (mounted) widget.onToast(l10n.actionFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _compatActions.remove(mod.folderPath));
    }
  }

  Future<void> _enableDependency(String uniqueId) async {
    LauncherApi.instance.haptic('confirm');
    try {
      final ok = await LauncherApi.instance.mods.enableModById(uniqueId);
      if (ok) {
        widget.onToast(l10n.dependencyEnabled(uniqueId));
        await widget.onRefresh();
      } else {
        widget.onToast(l10n.dependencyMissing(uniqueId));
      }
    } catch (e) {
      widget.onToast(l10n.couldNotEnable(formatRpcError(e, l10n)));
    }
  }

  String _resolvedAlias(ModItem mod) {
    final key = mod.uniqueId.trim().toLowerCase();
    if (key.isNotEmpty && _optimisticAliases.containsKey(key)) {
      return _optimisticAliases[key]!;
    }
    return mod.alias;
  }

  String _displayName(ModItem mod) {
    final alias = _resolvedAlias(mod);
    if (alias.isNotEmpty) return alias;
    return mod.name.isNotEmpty ? mod.name : mod.uniqueId;
  }

  Future<void> _editModAlias(ModItem mod) async {
    final id = mod.uniqueId.trim();
    if (id.isEmpty) return;
    LauncherApi.instance.haptic();
    final currentAlias = _resolvedAlias(mod);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _ModAliasDialog(
        originalName: mod.name,
        initialAlias: currentAlias,
      ),
    );
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    if (trimmed == currentAlias) return;

    final key = id.toLowerCase();
    try {
      final saved = await LauncherApi.instance.mods.setModAlias(id, trimmed);
      if (!mounted) return;
      setState(() {
        _optimisticAliases[key] = saved;
        _aliasRevision++;
      });
      widget.onToast(saved.isEmpty ? l10n.defaultNameRestored : l10n.aliasSetTo(saved));
      await widget.onRefresh();
    } catch (e) {
      if (mounted) widget.onToast(l10n.couldNotSaveAlias(formatRpcError(e, l10n)));
    }
  }

  Future<void> _backupMod(ModItem mod) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.backupMod(mod.folderPath);
      widget.onToast(l10n.backupComplete);
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.backupFailed(formatRpcError(e, l10n)));
    }
  }

  Future<void> _importModOverlay(ModItem mod) async {
    final id = mod.uniqueId.trim();
    if (id.isEmpty) return;
    LauncherApi.instance.haptic();
    List<String> subdirs = [''];
    try {
      subdirs = await LauncherApi.instance.mods.listModSubdirs(mod.folderPath);
    } catch (_) {}
    if (!mounted) return;
    if (subdirs.isEmpty) subdirs = [''];

    String selectedSubdir = '';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final cs = theme.colorScheme;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 2, 18, sheetBottomPadding(ctx, extra: 18)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.importOverlayTitle(_displayName(mod)),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.importOverlayHint,
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.importOverlayTargetDir,
                      style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final dir in subdirs)
                          ChoiceChip(
                            label: Text(
                              dir.isEmpty ? l10n.importOverlayModRoot : '$dir/',
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: selectedSubdir == dir,
                            onSelected: (_) => setSheetState(() => selectedSubdir = dir),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(ctx, true),
                        icon: const Icon(Icons.layers_outlined, size: 18),
                        label: Text(l10n.importOverlayPickFiles),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;
    try {
      await LauncherApi.instance.mods.pickAndImportModOverlay(
        id,
        targetSubdir: selectedSubdir.isEmpty ? null : selectedSubdir,
      );
    } catch (e) {
      if (mounted) widget.onToast(formatRpcError(e, l10n));
    }
  }

  Future<void> _deleteMod(ModItem mod) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.confirmDeleteMods),
        content: Text(l10n.deleteModDetail(mod.displayName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.deleteMods([mod.folderPath]);
      widget.onToast(l10n.modDeleted(mod.displayName));
      await widget.onRefresh();
    } catch (e) {
      widget.onToast(l10n.couldNotDelete(formatRpcError(e, l10n)));
    }
  }

  Future<void> _openProfilesSheet() async {
    await showModProfilesSheet(
      context: context,
      profilesState: widget.profiles,
      mods: widget.mods,
      onRefresh: widget.onRefresh,
      onToast: widget.onToast,
    );
  }

  Future<void> _openConfigEditor(ModItem mod) async {
    LauncherApi.instance.haptic();
    try {
      final structured = await LauncherApi.instance.mods.readModConfigStructured(mod.folderPath);
      final rawJson = structured?['content'] as String? ??
          await LauncherApi.instance.mods.readModConfig(mod.folderPath);
      final fields = (structured != null && structured['fields'] is List)
          ? (structured['fields'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => _ModConfigSheet(
          mod: mod,
          initialRaw: rawJson,
          initialFields: fields,
          onSaved: () {
            widget.onToast(l10n.savedSettingsFor(mod.name));
            widget.onRefresh();
          },
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast(l10n.couldNotLoadSettings(formatRpcError(e, l10n)));
    }
  }

  String _sortShortLabel(String sortBy) {
    switch (sortBy) {
      case 'recent':
        return l10n.recent;
      case 'name':
        return l10n.name;
      case 'issues':
        return l10n.issues;
      case 'updates':
        return l10n.update;
      default:
        return l10n.sort;
    }
  }

  Future<void> _openSortSheet() async {
    LauncherApi.instance.haptic();
    final options = [
      ('default', l10n.defaultOrder, l10n.sortDefaultHint, Icons.sort_rounded),
      ('updates', l10n.updatesFirst, l10n.sortUpdatesHint, Icons.system_update_alt_rounded),
      ('recent', l10n.recentlyInstalled, l10n.sortRecentHint, Icons.schedule_rounded),
      ('name', l10n.sortByName, l10n.sortNameHint, Icons.sort_by_alpha_rounded),
      ('issues', l10n.issuesFirst, l10n.sortIssuesHint, Icons.warning_amber_rounded),
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(ctx)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.sortMods, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final opt in options) ...[
                GlassSurfaceCard(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderColor: _sortBy == opt.$1 ? cs.primary : null,
                  borderWidth: _sortBy == opt.$1 ? 1.8 : 1.0,
                  onTap: () => Navigator.pop(ctx, opt.$1),
                  child: Row(
                    children: [
                      Icon(
                        opt.$4,
                        size: 20,
                        color: _sortBy == opt.$1 ? cs.primary : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(opt.$2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(opt.$3, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      if (_sortBy == opt.$1)
                        Icon(Icons.check_circle_rounded, size: 20, color: cs.primary),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
    if (chosen != null && chosen != _sortBy && mounted) {
      LauncherApi.instance.haptic();
      setState(() => _sortBy = chosen);
    }
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    if (value.isEmpty) {
      setState(() {
        _hasSearchText = false;
        _query = '';
      });
      return;
    }
    if (!_hasSearchText) setState(() => _hasSearchText = true);
    final query = value.trim().toLowerCase();
    if (query != _query) {
      _searchTimer = Timer(const Duration(milliseconds: 120), () {
        if (mounted) setState(() => _query = query);
      });
    }
  }

  void _countMods() {
    _enabledCount = widget.mods.where((m) => m.enabled).length;
    _disabledCount = widget.mods.where((m) => !m.enabled).length;
    _issueCount = widget.mods.where((m) => m.hasIssue).length;
    _configurableCount = widget.mods.where((m) => m.hasConfig).length;
    _contentPackCount = widget.mods.where((m) => m.isContentPack).length;
    _compatIssueCounts.clear();
    for (final mod in widget.mods) {
      if (mod.compat case final compat? when mod.enabled && compat.hasIssue) {
        _compatIssueCounts.update(compat.status, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    if (_compatIssueCounts.isEmpty && _filter == 'compat') _filter = 'all';
  }

  bool _matchesStatus(ModItem mod, String filter) => switch (filter) {
    'updatable' => _updateFor(mod) != null,
    'enabled' => mod.enabled,
    'disabled' => !mod.enabled,
    'issues' => mod.hasIssue,
    'compat' => mod.enabled && mod.hasCompatIssue,
    _ => true,
  };

  static int _issueRank(ModItem mod) {
    final compat = mod.compat;
    if (compat == null || !compat.hasIssue) return mod.hasIssue ? 1 : 0;
    return switch (compat.status) {
      'incompatible' => compat.severity == 'critical' ? 5 : 4,
      'needs_patch' || 'needs_smapi' => 3,
      _ => 2,
    };
  }

  bool _matchesSearchAndOptions(ModItem mod, String query) {
    if (_onlyConfigurable && !mod.hasConfig) return false;
    if (_onlyContentPack && !mod.isContentPack) return false;
    return query.isEmpty ||
        _resolvedAlias(mod).toLowerCase().contains(query) ||
        mod.name.toLowerCase().contains(query) ||
        mod.uniqueId.toLowerCase().contains(query) ||
        mod.author.toLowerCase().contains(query) ||
        mod.description.toLowerCase().contains(query) ||
        (mod.nexusId ?? '').contains(query);
  }

  List<ModItem> get _filteredMods {
    final key = (widget.mods, _updatesById, _filter, _sortBy, _onlyConfigurable, _onlyContentPack, _query, _aliasRevision);
    if (_filterKey == key) return _filtered;
    final narrowed = _query.isNotEmpty || _onlyConfigurable || _onlyContentPack;
    final candidates = narrowed
        ? widget.mods.where((mod) => _matchesSearchAndOptions(mod, _query)).toList()
        : widget.mods;
    _filterCounts = (
      all: candidates.length,
      updatable: narrowed ? candidates.where((mod) => _updateFor(mod) != null).length : _updatesById.length,
      enabled: narrowed ? candidates.where((mod) => _matchesStatus(mod, 'enabled')).length : _enabledCount,
      disabled: narrowed ? candidates.where((mod) => _matchesStatus(mod, 'disabled')).length : _disabledCount,
      issues: narrowed ? candidates.where((mod) => _matchesStatus(mod, 'issues')).length : _issueCount,
    );
    final filtered = candidates.where((mod) => _matchesStatus(mod, _filter)).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'recent':
          final tCmp = b.installedAtMs.compareTo(a.installedAtMs);
          if (tCmp != 0) return tCmp;
          return _displayName(a).toLowerCase().compareTo(_displayName(b).toLowerCase());
        case 'name':
          return _displayName(a).toLowerCase().compareTo(_displayName(b).toLowerCase());
        case 'issues':
          final iCmp = _issueRank(b).compareTo(_issueRank(a));
          if (iCmp != 0) return iCmp;
          final bCmp = (b.broken ? 1 : 0).compareTo(a.broken ? 1 : 0);
          if (bCmp != 0) return bCmp;
          return _displayName(a).toLowerCase().compareTo(_displayName(b).toLowerCase());
        case 'updates':
          final updateOrder = (_updateFor(b) != null ? 1 : 0).compareTo(_updateFor(a) != null ? 1 : 0);
          if (updateOrder != 0) return updateOrder;
          return _displayName(a).toLowerCase().compareTo(_displayName(b).toLowerCase());
        default:
          final bCmp = (b.broken ? 1 : 0).compareTo(a.broken ? 1 : 0);
          if (bCmp != 0) return bCmp;
          final eCmp = (b.enabled ? 1 : 0).compareTo(a.enabled ? 1 : 0);
          if (eCmp != 0) return eCmp;
          return _displayName(a).toLowerCase().compareTo(_displayName(b).toLowerCase());
      }
    });

    _filterKey = key;
    _filtered = filtered;
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasActiveFilters = _filter != 'all' || _onlyConfigurable || _onlyContentPack;
    final filtered = _filteredMods;
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final isTablet = Responsive.isTablet(context);
    final hPad = Responsive.hPad(context);
    final allFilteredSelected = _selectionMode && filtered.isNotEmpty && _selectedPaths.length >= filtered.length &&
        filtered.every((m) => _selectedPaths.contains(m.folderPath));
    final twoColumns = isTablet && filtered.length > 1;
    final rows = twoColumns ? (filtered.length + 1) ~/ 2 : filtered.length;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final titleHeight = _scaledTitleHeight(textScale);
    final searchHeight = _scaledSearchHeight(textScale);
    final filterHeight = _scaledFilterHeight(textScale);
    final headerHeight = _headerHeightFor(textScale);
    final hasUpdates = _updatesById.isNotEmpty;
    final bannerRows = (hasUpdates ? 1 : 0) + (_compatIssueCounts.isEmpty ? 0 : 1);

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: topPad + headerHeight,
          child: ListView.custom(
            controller: _listCtrl,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(hPad, topPad + headerHeight + 4, hPad, bottomPad + (isTablet ? 76 : 98)),
            childrenDelegate: _ModRowDelegate((context, index) {
              if (hasUpdates && index == 0) {
                return _ModUpdatesBanner(
                  count: _updatesById.length,
                  checkedAtMs: widget.modUpdates?.checkedAtMs ?? 0,
                  onIgnore: (!_changingIgnore && widget.onModUpdatesChanged != null)
                      ? _chooseBatchIgnoreMode
                      : null,
                );
              }
              if (index < bannerRows) return _buildCompatBanner(context);
              final row = index - bannerRows;
              if (filtered.isEmpty) {
                return ResponsiveCenter(
                  child: EmptyStateCard(
                    icon: Icons.extension_outlined,
                    title: widget.mods.isEmpty ? l10n.noModsInstalled : l10n.noMatchingMods,
                    subtitle: widget.mods.isEmpty
                        ? l10n.modImportHint
                        : l10n.noModsHint,
                  ),
                );
              }
              final first = twoColumns ? row * 2 : row;
              final card = _buildModCard(context, filtered[first]);
              return Padding(
                padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
                child: ResponsiveCenter(
                  child: twoColumns
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: card),
                            const SizedBox(width: 14),
                            Expanded(child: first + 1 < filtered.length
                                ? _buildModCard(context, filtered[first + 1])
                                : const SizedBox.shrink()),
                          ],
                        )
                      : SizedBox(width: double.infinity, child: card),
                ),
              );
            }, childCount: bannerRows + (filtered.isEmpty ? 1 : rows),
                onLayout: (first, last) => _laidOutRows = (first - bannerRows, last - bannerRows)),
          ),
        ),

        // Pinned Top Header + Stadium Glass Search Bar + Collapsible Filters with Progressive Blur
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            bottomFade: _headerFade,
            child: ResponsiveCenter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                SizedBox(
                  height: titleHeight,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        ...previousChildren,
                        ?currentChild,
                      ],
                    ),
                    child: _selectionMode
                        ? SizedBox(
                            key: const ValueKey('batch_hdr'),
                            height: titleHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                IconButton(
                                  onPressed: _exitSelection,
                                  icon: const Icon(Icons.close_rounded),
                                  tooltip: l10n.exitSelection,
                                  visualDensity: VisualDensity.compact,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: AutoMarqueeText(
                                    l10n.selectedCount(_selectedPaths.length),
                                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    LauncherApi.instance.haptic();
                                    setState(() {
                                      if (allFilteredSelected) {
                                        _selectedPaths.clear();
                                        _selectionMode = false;
                                      } else {
                                        _selectedPaths.addAll(filtered.map((m) => m.folderPath));
                                      }
                                    });
                                  },
                                  icon: Icon(
                                    allFilteredSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
                                    size: 18,
                                  ),
                                  label: Text(allFilteredSelected ? l10n.clearAll : l10n.selectAll),
                                ),
                              ],
                            ),
                          )
                        : _ModPageHeader(
                            key: const ValueKey('normal_hdr'),
                            profileName: widget.profiles.isCustomUnsaved
                                ? l10n.temporaryChanges
                                : widget.profiles.activeProfileId == 'default'
                                    ? l10n.defaultProfile
                                    : widget.profiles.activeProfile?.displayName(l10n) ?? l10n.defaultProfile,
                            enabledSummary: '$_enabledCount/${widget.mods.length}',
                            activeDownloadCount: _activeDownloadCount,
                            onProfiles: _openProfilesSheet,
                            onBrowseOnline: _openModBrowserHome,
                            onDownloads: _openModDownloadsPage,
                            onImport: _showImportMenuSheet,
                          ),
                  ),
                ),
                const SizedBox(height: _headerSpacing),
                SizedBox(height: searchHeight, child: Row(
                  children: [
                    Expanded(
                      child: GlassSurfaceCard(
                        borderRadius: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        tintColor: cs.surfaceContainerHigh,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: _searchChanged,
                          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                          style: const TextStyle(fontSize: 13.8),
                          decoration: InputDecoration(
                            hintText: l10n.modSearchHint,
                            hintStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                            prefixIcon: Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
                            prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_hasSearchText)
                                  IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    tooltip: l10n.clearSearch,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _searchChanged('');
                                    },
                                  ),
                                IconButton(
                                  tooltip: l10n.filters,
                                  visualDensity: VisualDensity.compact,
                                  icon: hasActiveFilters
                                      ? Badge(
                                          smallSize: 6,
                                          child: Icon(
                                            Icons.tune_rounded,
                                            size: 20,
                                            color: cs.primary,
                                          ),
                                        )
                                      : Icon(
                                          Icons.tune_rounded,
                                          size: 20,
                                          color: _showFilters ? cs.primary : cs.onSurfaceVariant,
                                        ),
                                  onPressed: () {
                                    LauncherApi.instance.haptic();
                                    setState(() => _showFilters = !_showFilters);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassSurfaceCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      borderColor: _sortBy != 'default'
                          ? cs.primary.withValues(alpha: isDark ? 0.62 : 0.48)
                          : null,
                      borderWidth: _sortBy != 'default' ? 1.3 : 1.0,
                      tintColor: _sortBy != 'default'
                          ? cs.primaryContainer
                          : cs.surfaceContainerHigh,
                      onTap: _openSortSheet,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swap_vert_rounded,
                            size: 18,
                            color: _sortBy != 'default' ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _sortShortLabel(_sortBy),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: _sortBy != 'default' ? FontWeight.w700 : FontWeight.w600,
                              color: _sortBy != 'default' ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )),
                if (_showFilters) ...[
                  const SizedBox(height: _headerSpacing),
                  SizedBox(
                          height: filterHeight,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                for (final chip in [
                                  ('all', l10n.allCount(_filterCounts.all)),
                                  if (hasUpdates) ('updatable', l10n.updateCount(_filterCounts.updatable)),
                                  ('enabled', l10n.enabledCount(_filterCounts.enabled)),
                                  ('disabled', l10n.disabledCount(_filterCounts.disabled)),
                                  ('issues', l10n.issuesCount(_filterCounts.issues)),
                                ]) ...[
                                  _GlassFilterPill(
                                    label: chip.$2,
                                    selected: _filter == chip.$1,
                                    highlight: chip.$1 == 'updatable',
                                    danger: chip.$1 == 'issues' && _filterCounts.issues > 0,
                                    onTap: () {
                                      LauncherApi.instance.haptic();
                                      setState(() => _filter = chip.$1);
                                    },
                                  ),
                                  const SizedBox(width: 7),
                                ],
                                Container(
                                  width: 1,
                                  height: 18,
                                  margin: const EdgeInsets.only(right: 7),
                                  color: cs.outlineVariant.withValues(alpha: 0.45),
                                ),
                                _GlassFilterPill(
                                  icon: Icons.tune_rounded,
                                  label: l10n.configurableCount(_configurableCount),
                                  selected: _onlyConfigurable,
                                  onTap: () {
                                    LauncherApi.instance.haptic();
                                    setState(() => _onlyConfigurable = !_onlyConfigurable);
                                  },
                                ),
                                const SizedBox(width: 7),
                                _GlassFilterPill(
                                  icon: Icons.inventory_2_outlined,
                                  label: l10n.packCount(_contentPackCount),
                                  selected: _onlyContentPack,
                                  onTap: () {
                                    LauncherApi.instance.haptic();
                                    setState(() => _onlyContentPack = !_onlyContentPack);
                                  },
                                ),
                                if (hasActiveFilters) ...[
                                  const SizedBox(width: 7),
                                  _GlassFilterPill(
                                    icon: Icons.restart_alt_rounded,
                                    label: l10n.reset,
                                    selected: false,
                                    onTap: () {
                                      LauncherApi.instance.haptic();
                                      setState(() {
                                        _filter = 'all';
                                        _onlyConfigurable = false;
                                        _onlyContentPack = false;
                                      });
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                ],
              ],
            ),
            ),
          ),
        ),

        // Bottom Floating Batch Action Bar (visible only in multi-select mode)
        if (_selectionMode)
          Positioned(
            left: 18,
            right: 18,
            bottom: bottomPad + 14,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: _buildBatchActionBar(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompatBanner(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final counts = _compatIssueCounts;
    final summary = [
      if (counts['incompatible'] case final count?) l10n.incompatibleCount(count),
      if (counts['needs_patch'] case final count?) l10n.requiringCompatibilityPatches(count),
      if (counts['needs_smapi'] case final count?) l10n.requiringNewerSmapi(count),
      if (counts['caution'] case final count?) l10n.needingReview(count),
    ];
    final hasIncompatible = counts.containsKey('incompatible');
    final bannerFg = hasIncompatible ? cs.onErrorContainer : cs.onTertiaryContainer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ResponsiveCenter(
        child: GlassSurfaceCard(
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          tintColor: hasIncompatible ? cs.errorContainer : cs.tertiaryContainer,
          child: Row(
            children: [
              Icon(
                hasIncompatible ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                size: 18,
                color: bannerFg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.compatSummary(summary.join(l10n.listSeparator)),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: bannerFg),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: bannerFg),
                onPressed: () {
                  LauncherApi.instance.haptic();
                  setState(() => _filter = _filter == 'compat' ? 'all' : 'compat');
                },
                child: Text(
                  _filter == 'compat' ? l10n.showAll : l10n.compatibilityOnly,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompatBadge(BuildContext context, ModCompatInfo compat) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = LauncherSemanticColors.of(context);
    final (label, background, foreground) = switch (compat.status) {
      'incompatible' => (
        compat.severity == 'critical' ? l10n.crashRisk : l10n.incompatible,
        cs.errorContainer,
        cs.onErrorContainer,
      ),
      'caution' || 'untested_version' => (
        compat.status == 'untested_version' ? l10n.untested : l10n.caution,
        semantic.cautionContainer,
        semantic.onCautionContainer,
      ),
      _ => (
        compat.status == 'needs_smapi' ? l10n.updateSmapi
            : compat.plugins.isNotEmpty && compat.plugins.every((plugin) => plugin.installed) ? l10n.patchOff : l10n.missingPatch,
        semantic.warningContainer,
        semantic.onWarningContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: foreground)),
    );
  }

  Widget _buildCompatDetails(BuildContext context, ModItem mod, ModCompatInfo compat) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final ready = compat.status == 'ready' || compat.status == 'verified';
    final untested = compat.status == 'untested_version';
    final semantic = LauncherSemanticColors.of(context);
    final warningAccent = semantic.warning;
    final accent = ready
        ? semantic.success
        : (compat.status == 'incompatible' && compat.hasIssue
            ? cs.error
            : (compat.hasIssue || untested ? warningAccent : cs.onSurface));
    final icon = switch (compat.status) {
      'ready' || 'verified' => Icons.check_circle_outline_rounded,
      'untested_version' => Icons.info_outline_rounded,
      _ => Icons.phone_android_rounded,
    };
    final title = switch (compat.status) {
      'verified' => l10n.testedAndCompatible,
      'untested_version' => l10n.newVersionNotYetTested,
      _ => compat.title,
    };
    final busy = _compatActions.contains(mod.folderPath);
    final api = LauncherApi.instance.mods;
    return GlassSurfaceCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(12),
      tintColor: cs.surfaceContainerHigh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 17),
              const SizedBox(width: 6),
              Expanded(child: Text(l10n.mobileCompatibility, style: TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(title,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent)),
            ),
          for (final text in [
            compat.reason,
            compat.suggestion,
            if (compat.smapiTooOld && compat.minSmapiVersion != null)
              l10n.requiredSmapiVersion(compat.minSmapiVersion!),
          ])
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(text, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              ),
          if (compat.testedMaxVersion case final maxVersion? when compat.untestedVersion &&
              (compat.status == 'needs_patch' || compat.status == 'needs_smapi'))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.rollbackHint(maxVersion),
                style: TextStyle(fontSize: 12.5, color: warningAccent),
              ),
            ),
          if ((compat.status == 'incompatible' || compat.status == 'caution') && mod.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonal(
                onPressed: busy ? null : () => _applyCompatAction(
                  mod, () => api.toggleMod(mod.folderPath, false), l10n.disabled(mod.name),
                ),
                child: Text(l10n.disableMod),
              ),
            ),
          if (compat.status == 'needs_patch')
            for (final plugin in compat.plugins)
              if (!plugin.installed || !plugin.enabled)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.tonal(
                    onPressed: busy ? null : () => _applyCompatAction(
                      mod,
                      () => plugin.installed ? api.enableCompatPlugin(plugin.pluginId) : api.installCompatPlugin(plugin.pluginId),
                      l10n.patchApplied(plugin.installed ? l10n.patchEnabled : l10n.patchInstalled, l10n.patchName(plugin.pluginId, plugin.pluginName)),
                    ),
                    child: Text(l10n.patchAction(plugin.installed ? l10n.enablePatch : l10n.install, l10n.patchName(plugin.pluginId, plugin.pluginName))),
                  ),
                ),
          if (busy)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(semanticsLabel: l10n.applyingCompatibilityChanges),
            ),
        ],
      ),
    );
  }

  Widget _buildBatchActionBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Expanded(
          child: _BatchBtn(
            icon: Icons.check_circle_outline_rounded,
            label: l10n.enable,
            color: cs.primary,
            disabled: _batchBusy,
            onTap: () => _batchToggle(true),
          ),
        ),
        Expanded(
          child: _BatchBtn(
            icon: Icons.pause_circle_outline_rounded,
            label: l10n.disable,
            color: cs.onSurface,
            disabled: _batchBusy,
            onTap: () => _batchToggle(false),
          ),
        ),
        Expanded(
          child: _BatchBtn(
            icon: Icons.backup_outlined,
            label: l10n.backUp,
            color: cs.secondary,
            disabled: _batchBusy,
            onTap: _batchBackup,
          ),
        ),
        Expanded(
          child: _BatchBtn(
            icon: Icons.delete_outline_rounded,
            label: l10n.delete,
            color: cs.error,
            disabled: _batchBusy,
            onTap: _batchDelete,
          ),
        ),
      ],
    );

    return Material(
      key: const ValueKey('batch_bar_classic'),
      color: cs.surfaceContainerHighest,
      elevation: 6,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: row,
      ),
    );
  }

  Widget _buildModCard(BuildContext context, ModItem mod) {
    final cs = Theme.of(context).colorScheme;
    final isExpanded = !_selectionMode && _expanded.contains(mod.folderPath);
    final isSelected = _selectedPaths.contains(mod.folderPath);
    final update = _updateFor(mod);
    final ignored = widget.modUpdates?.ignored[mod.uniqueId.toLowerCase()];
    final canChangeIgnore = !_changingIgnore && widget.onModUpdatesChanged != null;
    final metadataStyle = TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant);

    final card = GlassSurfaceCard(
        borderRadius: 22,
        padding: EdgeInsets.zero,
        borderColor: isSelected ? cs.primary : null,
        borderWidth: isSelected ? 2.0 : 1.0,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(22),
              onLongPress: () => _enterSelection(mod),
              onTap: () {
                if (_selectionMode) {
                  _toggleSelection(mod);
                } else {
                  LauncherApi.instance.haptic();
                  setState(() {
                    if (isExpanded) {
                      _expanded.remove(mod.folderPath);
                    } else {
                      _expanded
                        ..clear()
                        ..add(mod.folderPath);
                    }
                  });
                }
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
                child: Row(
                  children: [
                    LetterAvatar(
                      letter: _displayName(mod),
                      size: 38,
                      active: _optimisticEnabled[mod.folderPath] ?? mod.enabled,
                      danger: mod.hasIssue,
                      selected: isSelected,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AutoMarqueeText(
                            _displayName(mod),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AutoMarqueeText('v${mod.version}', style: metadataStyle),
                              if (update != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(6)),
                                  child: AutoMarqueeText('↗ v${update.latestVersion}',
                                    style: TextStyle(fontSize: 10, color: cs.onPrimaryContainer, fontWeight: FontWeight.w700)),
                                ),
                              AutoMarqueeText('· ${mod.author}', style: metadataStyle),
                              if (mod.isContentPack)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: cs.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    formatContentPackBadge(mod, l10n),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onTertiaryContainer,
                                    ),
                                  ),
                                ),
                              if (mod.broken || mod.isDuplicate || mod.missingDependencies.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: cs.errorContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    mod.broken
                                        ? l10n.broken
                                        : mod.isDuplicate
                                            ? l10n.duplicate
                                            : l10n.dependencyRequired,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: cs.onErrorContainer,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (mod.compat case final compat? when compat.hasIssue || compat.status == 'untested_version') ...[
                            const SizedBox(height: 4),
                            _buildCompatBadge(context, compat),
                          ],
                        ],
                      ),
                    ),
                    if (!_selectionMode) ...[
                      if (!mod.broken)
                        Semantics(
                          label: mod.displayName,
                          child: Switch(
                            value: _optimisticEnabled[mod.folderPath] ?? mod.enabled,
                            onChanged: (_) => _toggleMod(mod),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      SizedBox(
                        width: 24,
                        child: AnimatedRotation(
                          turns: isExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ] else if (!isSelected)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          Icons.radio_button_unchecked_rounded,
                          color: cs.onSurfaceVariant,
                          size: 22,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (update != null && !isExpanded && !_selectionMode)
              _ModUpdateStrip(
                update: update,
                expanded: false,
                onIgnore: canChangeIgnore ? () => _chooseIgnoreMode(mod, update) : null,
                onOpen: () => _openDownloadPage(update.url, mod: mod, update: update),
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(),
                          if (update != null && !_selectionMode)
                            _ModUpdateStrip(
                              update: update,
                              expanded: true,
                              onIgnore: canChangeIgnore ? () => _chooseIgnoreMode(mod, update) : null,
                              onOpen: () => _openDownloadPage(update.url, mod: mod, update: update),
                            ),
                          if (!_selectionMode && ignored != null)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ignored.mode == 'version'
                                        ? l10n.skippedV(ignored.version)
                                        : l10n.updateAlertsMuted,
                                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                  ),
                                ),
                                TextButton(
                                  onPressed: canChangeIgnore
                                      ? () => _changeIgnoreRule(() => LauncherApi.instance.mods.unignoreModUpdate(mod.uniqueId))
                                      : null,
                                  style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 12)),
                                  child: Text(l10n.resumeAlerts),
                                ),
                              ],
                            ),
                          const SizedBox(height: 8),
                          if (mod.description.isNotEmpty) ...[
                            Text(
                              mod.description,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (_resolvedAlias(mod).isNotEmpty && mod.name.isNotEmpty && _resolvedAlias(mod) != mod.name)
                            InfoLine(label: l10n.originalNameLabel, value: mod.name),
                          InfoLine(label: l10n.modId, value: mod.uniqueId, mono: true),
                          if (mod.nexusId case final nexusId?)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                LauncherApi.instance.haptic();
                                Clipboard.setData(ClipboardData(text: nexusId));
                                widget.onToast(l10n.copiedNexusId(nexusId));
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Row(
                                  children: [
                                    Text(l10n.nexusId, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Flexible(
                                            child: AutoMarqueeText(
                                              nexusId,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(Icons.copy_rounded, size: 13, color: cs.onSurfaceVariant),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (mod.compat case final compat?) ...[
                            const SizedBox(height: 10),
                            _buildCompatDetails(context, mod, compat),
                          ],
                          if (mod.broken && mod.brokenReason != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                l10n.cause(mod.brokenReason!),
                                style: TextStyle(fontSize: 12, color: cs.error),
                              ),
                            ),
                          if (mod.missingDependencies.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              l10n.missingDependencies(mod.missingDependencies.join(', ')),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: cs.error,
                              ),
                            ),
                          ],
                          if (mod.disabledDependencies.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final dep in mod.disabledDependencies)
                                  ActionChip(
                                    avatar: const Icon(Icons.bolt_rounded, size: 15),
                                    label: Text(l10n.enableDependency(dep), style: const TextStyle(fontSize: 11.5)),
                                    onPressed: () => _enableDependency(dep),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 36,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!mod.broken && mod.uniqueId.trim().isNotEmpty)
                                  Expanded(
                                    child: _ModCardAction(
                                      icon: Icons.edit_outlined,
                                      label: l10n.alias,
                                      onPressed: () => _editModAlias(mod),
                                    ),
                                  ),
                                if (mod.hasConfig)
                                  Expanded(
                                    child: _ModCardAction(
                                      icon: Icons.tune_rounded,
                                      label: l10n.configure,
                                      onPressed: () => _openConfigEditor(mod),
                                    ),
                                  ),
                                Expanded(
                                  child: _ModCardAction(
                                    icon: Icons.backup_outlined,
                                    label: l10n.backUp,
                                    onPressed: () => _backupMod(mod),
                                  ),
                                ),
                                Expanded(
                                  child: _ModCardAction(
                                    icon: Icons.delete_outline_rounded,
                                    label: l10n.delete,
                                    color: cs.error,
                                    onPressed: () => _deleteMod(mod),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
    );
    return Opacity(
      key: ValueKey(mod.folderPath),
      opacity: (mod.enabled || mod.broken || isSelected) ? 1.0 : 0.72,
      child: _targetPath == mod.folderPath
          ? KeyedSubtree(
              key: _targetCardKey,
              child: _highlight.isAnimating
                  ? AnimatedBuilder(
                      animation: _highlight,
                      child: card,
                      builder: (_, child) {
                        final pulse = (1 - math.cos(4 * math.pi * _highlight.value)) / 2;
                        return DecoratedBox(
                          key: ValueKey('mod-highlight:${mod.folderPath}'),
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.10 * pulse),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.65 * pulse),
                              width: 2,
                            ),
                          ),
                          child: child,
                        );
                      },
                    )
                  : card,
            )
          : card,
    );
  }
}

class _ModRowDelegate extends SliverChildBuilderDelegate {
  _ModRowDelegate(super.builder, {required super.childCount, required this.onLayout});

  final void Function(int first, int last) onLayout;

  @override
  void didFinishLayout(int firstIndex, int lastIndex) => onLayout(firstIndex, lastIndex);
}

