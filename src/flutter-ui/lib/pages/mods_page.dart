import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import '../theme/palettes.dart';
import '../widgets/md3_components.dart';
import '../widgets/mod_profiles_sheet.dart';

part 'mods/mod_widgets.dart';
part 'mods/mod_config_sheet.dart';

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

String formatContentPackBadge(ModItem mod) {
  final framework = _contentPackFrameworks[mod.contentPackFor?.toLowerCase()];
  final tag = framework ??
      _contentPackNameTag.firstMatch(mod.name)?.group(1)?.toUpperCase();
  return tag == null ? '内容包' : '$tag 内容包';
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

class ModsPageState extends State<ModsPage> with SingleTickerProviderStateMixin {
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
    _searchTimer?.cancel();
    _searchCtrl.dispose();
    _listCtrl.dispose();
    _highlight.dispose();
    super.dispose();
  }

  double get _headerHeight => 14 + _titleHeight + _headerSpacing + _searchHeight
      + (_showFilters ? _headerSpacing + _filterHeight : 0) + _headerFade;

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
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.skip_next_rounded),
              title: const Text('忽略这次更新'),
              subtitle: Text('跳过当前 $count 个模组的最新版本，有更高版本再提醒'),
              onTap: () => Navigator.pop(sheetContext, 'version'),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('永不提醒这些模组'),
              subtitle: Text('仅针对当前这 $count 个已装模组，删除重装或新装模组仍会提醒'),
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
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.skip_next_rounded),
              title: const Text('这次不更新'),
              subtitle: Text('跳过 v${update.latestVersion}，有更高版本再提醒'),
              onTap: () => Navigator.pop(sheetContext, 'version'),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('忽略更新'),
              subtitle: const Text('以后不再提醒此模组更新'),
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
      if (mounted) widget.onToast('保存更新提醒失败：${formatRpcError(e)}');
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

  Future<void> _openDownloadPage(String url) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openUrl(url);
    } catch (e) {
      if (mounted) widget.onToast('打开下载页失败：${formatRpcError(e)}');
    }
  }

  Future<void> revealMod(String folderPath) async {
    final request = ++_revealRequest;
    _highlight.stop();
    final index = widget.mods.indexWhere((mod) => mod.folderPath == folderPath);
    if (index < 0) {
      setState(() => _targetPath = null);
      widget.onToast('该模组已不在当前列表中');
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
        final header = MediaQuery.paddingOf(context).top + _headerHeight + 4;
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
        ? '暂时无法定位该模组，请重试'
        : '该模组已不在当前列表中');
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
        widget.onToast(enable ? '所选模组均已启用' : '所选模组均已禁用');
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
      widget.onToast(enable ? '已批量启用 $changed 个模组' : '已批量禁用 $changed 个模组');
      _exitSelection();
    } catch (e) {
      if (mounted) widget.onToast('批量操作失败：${formatRpcError(e)}');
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
      widget.onToast('已备份 ${res.count} 个模组，可在「设置 → 备份管理」恢复或分享');
      _exitSelection();
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('批量备份失败：${formatRpcError(e)}');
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
        title: const Text('确认删除模组'),
        content: Text('将永久删除已选中的 $count 个模组，删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('删除 ($count)'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _batchBusy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final deleted = await LauncherApi.instance.mods.deleteMods(_selectedPaths.toList());
      widget.onToast('已删除 $deleted 个模组');
      _exitSelection();
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('批量删除失败：${formatRpcError(e)}');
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
        widget.onToast('操作失败：${formatRpcError(e)}');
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
      if (mounted) widget.onToast('操作失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _compatActions.remove(mod.folderPath));
    }
  }

  Future<void> _enableDependency(String uniqueId) async {
    LauncherApi.instance.haptic('confirm');
    try {
      final ok = await LauncherApi.instance.mods.enableModById(uniqueId);
      if (ok) {
        widget.onToast('已开启所需前置：$uniqueId');
        await widget.onRefresh();
      } else {
        widget.onToast('未找到所需前置：$uniqueId');
      }
    } catch (e) {
      widget.onToast('开启失败：${formatRpcError(e)}');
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
      widget.onToast(saved.isEmpty ? '已恢复默认名称' : '已将别名设为「$saved」');
      await widget.onRefresh();
    } catch (e) {
      if (mounted) widget.onToast('保存别名失败：${formatRpcError(e)}');
    }
  }

  Future<void> _backupMod(ModItem mod) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.backupMod(mod.folderPath);
      widget.onToast('备份完成，可在「设置 → 备份管理」查看');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：${formatRpcError(e)}');
    }
  }

  Future<void> _deleteMod(ModItem mod) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除模组'),
        content: Text('将永久删除「${mod.displayName}」，删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.deleteMods([mod.folderPath]);
      widget.onToast('已删除 ${mod.displayName}');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：${formatRpcError(e)}');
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
            widget.onToast('已保存 ${mod.name} 配置');
            widget.onRefresh();
          },
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast('读取配置失败：${formatRpcError(e)}');
    }
  }

  static String _sortShortLabel(String sortBy) {
    switch (sortBy) {
      case 'recent':
        return '最近';
      case 'name':
        return '名称';
      case 'issues':
        return '异常';
      case 'updates':
        return '更新';
      default:
        return '排序';
    }
  }

  Future<void> _openSortSheet() async {
    LauncherApi.instance.haptic();
    const options = [
      ('default', '默认顺序', '损坏置顶，已开启的模组排在前面', Icons.sort_rounded),
      ('updates', '有更新优先', '有新版本的模组排在前面', Icons.system_update_alt_rounded),
      ('recent', '最近安装', '最新导入或刚更新的模组排在最前', Icons.schedule_rounded),
      ('name', '按名称排序', '按模组名称 A–Z 字母顺序排列', Icons.sort_by_alpha_rounded),
      ('issues', '异常优先', '优先显示兼容问题、损坏、缺前置或重复的模组', Icons.warning_amber_rounded),
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('模组排序方式', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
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
    final headerHeight = _headerHeight;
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
                    title: widget.mods.isEmpty ? '还没有安装模组' : '没有找到匹配的模组',
                    subtitle: widget.mods.isEmpty
                        ? '点击右上角 + 号可单选或多选批量导入压缩包（支持 .zip / .7z / .rar），系统会自动识别类型并检查前置。'
                        : '请尝试清空搜索内容或切换筛选条件。',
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
                  height: _titleHeight,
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
                            height: _titleHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                IconButton(
                                  onPressed: _exitSelection,
                                  icon: const Icon(Icons.close_rounded),
                                  tooltip: '退出多选',
                                  visualDensity: VisualDensity.compact,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '已选 ${_selectedPaths.length} 项',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                                  label: Text(allFilteredSelected ? '全不选' : '全选'),
                                ),
                              ],
                            ),
                          )
                        : _ModPageHeader(
                            key: const ValueKey('normal_hdr'),
                            profileName: widget.profiles.isCustomUnsaved
                                ? '临时调整'
                                : widget.profiles.activeProfileId == 'default'
                                    ? '默认方案'
                                    : widget.profiles.activeProfile?.name ?? '默认方案',
                            enabledSummary: '$_enabledCount/${widget.mods.length}',
                            onProfiles: _openProfilesSheet,
                            onImport: () async {
                              LauncherApi.instance.haptic('confirm');
                              try {
                                await LauncherApi.instance.mods.pickAndImportMod();
                              } catch (e) {
                                if (mounted) widget.onToast('打开选择器失败：${formatRpcError(e)}');
                              }
                            },
                          ),
                  ),
                ),
                const SizedBox(height: _headerSpacing),
                SizedBox(height: _searchHeight, child: Row(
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
                            hintText: '搜索模组名、别名、作者或尾号',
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
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _searchChanged('');
                                    },
                                  ),
                                IconButton(
                                  tooltip: '筛选条件',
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
                          height: _filterHeight,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                for (final chip in [
                                  ('all', '全部 ${_filterCounts.all}'),
                                  if (hasUpdates) ('updatable', '可更新 ${_filterCounts.updatable}'),
                                  ('enabled', '已开 ${_filterCounts.enabled}'),
                                  ('disabled', '已关 ${_filterCounts.disabled}'),
                                  ('issues', '异常 ${_filterCounts.issues}'),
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
                                  label: '可调配置 $_configurableCount',
                                  selected: _onlyConfigurable,
                                  onTap: () {
                                    LauncherApi.instance.haptic();
                                    setState(() => _onlyConfigurable = !_onlyConfigurable);
                                  },
                                ),
                                const SizedBox(width: 7),
                                _GlassFilterPill(
                                  icon: Icons.inventory_2_outlined,
                                  label: '内容包 $_contentPackCount',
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
                                    label: '重置',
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
      if (counts['incompatible'] case final count?) '$count 个不兼容模组',
      if (counts['needs_patch'] case final count?) '$count 个模组需配兼容性补丁',
      if (counts['needs_smapi'] case final count?) '$count 个模组需升级 SMAPI',
      if (counts['caution'] case final count?) '$count 个模组需留意',
    ];
    final hasIncompatible = counts.containsKey('incompatible');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ResponsiveCenter(
        child: GlassSurfaceCard(
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          tintColor: hasIncompatible ? cs.errorContainer : cs.tertiaryContainer,
          child: Row(
            children: [
              Expanded(
                child: Text('发现 ${summary.join('、')}', style: TextStyle(
                  fontSize: 12.5,
                  color: hasIncompatible ? cs.onErrorContainer : cs.onTertiaryContainer,
                )),
              ),
              TextButton(
                onPressed: () {
                  LauncherApi.instance.haptic();
                  setState(() => _filter = _filter == 'compat' ? 'all' : 'compat');
                },
                child: Text(_filter == 'compat' ? '显示全部' : '只看兼容问题'),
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
        compat.severity == 'critical' ? '高危不兼容' : '不兼容',
        cs.errorContainer,
        cs.onErrorContainer,
      ),
      'caution' || 'untested_version' => (
        compat.status == 'untested_version' ? '新版未实测' : '注意',
        semantic.cautionContainer,
        semantic.onCautionContainer,
      ),
      _ => (
        compat.status == 'needs_smapi' ? '需升级 SMAPI'
            : compat.plugins.isNotEmpty && compat.plugins.every((plugin) => plugin.installed) ? '补丁未开' : '缺补丁',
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
      'verified' => '已实测兼容',
      'untested_version' => '新版本尚未实测适配',
      _ => compat.title,
    };
    final busy = _compatActions.contains(mod.folderPath);
    final api = LauncherApi.instance.mods;
    return GlassSurfaceCard(
      padding: const EdgeInsets.all(12),
      tintColor: cs.surfaceContainerHigh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 17),
              const SizedBox(width: 6),
              const Expanded(child: Text('手机端兼容状态', style: TextStyle(fontWeight: FontWeight.w600))),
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
              '需要 SMAPI 核心 ≥ ${compat.minSmapiVersion}，请前往 SMAPI 页一键更新。',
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
                '当前版本高于已实测版本（v$maxVersion），升级后如遇异常建议先回退。',
                style: TextStyle(fontSize: 12.5, color: warningAccent),
              ),
            ),
          if ((compat.status == 'incompatible' || compat.status == 'caution') && mod.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonal(
                onPressed: busy ? null : () => _applyCompatAction(
                  mod, () => api.toggleMod(mod.folderPath, false), '已禁用「${mod.name}」',
                ),
                child: const Text('禁用此模组'),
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
                      '已${plugin.installed ? '开启' : '安装并开启'}兼容性补丁「${plugin.displayName}」',
                    ),
                    child: Text('一键${plugin.installed ? '开启' : '安装'}：${plugin.displayName}'),
                  ),
                ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(semanticsLabel: '正在应用兼容性操作'),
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
        _BatchBtn(
          icon: Icons.check_circle_outline_rounded,
          label: '启用',
          color: cs.primary,
          disabled: _batchBusy,
          onTap: () => _batchToggle(true),
        ),
        _BatchBtn(
          icon: Icons.pause_circle_outline_rounded,
          label: '禁用',
          color: cs.onSurface,
          disabled: _batchBusy,
          onTap: () => _batchToggle(false),
        ),
        _BatchBtn(
          icon: Icons.backup_outlined,
          label: '备份',
          color: cs.secondary,
          disabled: _batchBusy,
          onTap: _batchBackup,
        ),
        _BatchBtn(
          icon: Icons.delete_outline_rounded,
          label: '删除',
          color: cs.error,
          disabled: _batchBusy,
          onTap: _batchDelete,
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
        borderRadius: 20,
        padding: EdgeInsets.zero,
        borderColor: isSelected ? cs.primary : null,
        borderWidth: isSelected ? 2.0 : 1.0,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(20),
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
                      _expanded.add(mod.folderPath);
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
                          Text(
                            _displayName(mod),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                              Text('v${mod.version}', maxLines: 1, overflow: TextOverflow.ellipsis, style: metadataStyle),
                              if (update != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(6)),
                                  child: Text('↗ v${update.latestVersion}', maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 10, color: cs.onPrimaryContainer, fontWeight: FontWeight.w700)),
                                ),
                              Text('· ${mod.author}', maxLines: 1, overflow: TextOverflow.ellipsis, style: metadataStyle),
                              if (mod.isContentPack)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: cs.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    formatContentPackBadge(mod),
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
                                        ? '损坏'
                                        : mod.isDuplicate
                                            ? '重复'
                                            : '缺前置',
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
                        Transform.scale(
                          scale: 0.84,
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
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: isSelected ? cs.primary : cs.onSurfaceVariant,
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
                onOpen: () => _openDownloadPage(update.url),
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
                              onOpen: () => _openDownloadPage(update.url),
                            ),
                          if (!_selectionMode && ignored != null)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ignored.mode == 'version'
                                        ? '已跳过 v${ignored.version} 更新'
                                        : '已忽略此模组更新',
                                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                  ),
                                ),
                                TextButton(
                                  onPressed: canChangeIgnore
                                      ? () => _changeIgnoreRule(() => LauncherApi.instance.mods.unignoreModUpdate(mod.uniqueId))
                                      : null,
                                  style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 12)),
                                  child: const Text('恢复提醒'),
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
                            InfoLine(label: '原名称', value: mod.name),
                          InfoLine(label: '模组编号', value: mod.uniqueId, mono: true),
                          if (mod.nexusId case final nexusId?)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                LauncherApi.instance.haptic();
                                Clipboard.setData(ClipboardData(text: nexusId));
                                widget.onToast('已复制 Nexus 尾号：$nexusId');
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Row(
                                  children: [
                                    Text('Nexus 尾号', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              nexusId,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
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
                                '问题原因：${mod.brokenReason}',
                                style: TextStyle(fontSize: 12, color: cs.error),
                              ),
                            ),
                          if (mod.missingDependencies.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              '缺少前置：${mod.missingDependencies.join(', ')}',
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
                                    label: Text('一键启用 $dep', style: const TextStyle(fontSize: 11.5)),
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
                                      label: '别名',
                                      onPressed: () => _editModAlias(mod),
                                    ),
                                  ),
                                if (mod.hasConfig)
                                  Expanded(
                                    child: _ModCardAction(
                                      icon: Icons.tune_rounded,
                                      label: '编辑配置',
                                      onPressed: () => _openConfigEditor(mod),
                                    ),
                                  ),
                                Expanded(
                                  child: _ModCardAction(
                                    icon: Icons.backup_outlined,
                                    label: '备份',
                                    onPressed: () => _backupMod(mod),
                                  ),
                                ),
                                Expanded(
                                  child: _ModCardAction(
                                    icon: Icons.delete_outline_rounded,
                                    label: '删除',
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
                            borderRadius: BorderRadius.circular(20),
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

