import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';
import '../widgets/mod_profiles_sheet.dart';

part 'mods/mod_widgets.dart';
part 'mods/mod_config_sheet.dart';

class ModsPage extends StatefulWidget {
  final List<ModItem> mods;
  final ModProfilesState profiles;
  final String initialFilter;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onModsChanged;
  final void Function(String msg) onToast;

  const ModsPage({
    super.key,
    required this.mods,
    this.profiles = const ModProfilesState(),
    required this.initialFilter,
    required this.onRefresh,
    required this.onModsChanged,
    required this.onToast,
  });

  @override
  State<ModsPage> createState() => ModsPageState();
}

class ModsPageState extends State<ModsPage> {
  final _searchCtrl = TextEditingController();
  Timer? _searchTimer;
  String _query = '';
  bool _hasSearchText = false;
  late int _enabledCount, _issueCount, _configurableCount, _contentPackCount;
  (List<ModItem>, String, String, bool, bool, String)? _filterKey;
  late List<ModItem> _filtered;

  late String _filter; // all | enabled | disabled | issues
  String _sortBy = 'default'; // default | recent | name | issues
  bool _onlyConfigurable = false;
  bool _onlyContentPack = false;
  bool _showFilters = false;
  final Set<String> _expanded = {};

  // Multi-select batch mode
  bool _selectionMode = false;
  final Set<String> _selectedPaths = {};
  bool _batchBusy = false;
  final Map<String, bool> _optimisticEnabled = {};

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
    _countMods();
    _filter = widget.initialFilter;
    _showFilters = _filter != 'all';
  }

  @override
  void didUpdateWidget(covariant ModsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != oldWidget.initialFilter) {
      setState(() {
        _filter = widget.initialFilter;
        if (_filter != 'all') _showFilters = true;
      });
    }
    if (identical(widget.mods, oldWidget.mods)) return;
    _optimisticEnabled.clear();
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
    super.dispose();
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
      if (mounted) widget.onToast('批量操作失败：$e');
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
      widget.onToast('批量备份失败：$e');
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
      widget.onToast('批量删除失败：$e');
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
        widget.onToast('操作失败：$e');
      }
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
      widget.onToast('开启失败：$e');
    }
  }

  Future<void> _backupMod(ModItem mod) async {
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.mods.backupMod(mod.folderPath);
      widget.onToast('备份完成，可在「设置 → 备份管理」查看');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：$e');
    }
  }

  Future<void> _deleteMod(ModItem mod) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除模组'),
        content: Text('将永久删除「${mod.name}」，删除后无法恢复。'),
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
      widget.onToast('已删除 ${mod.name}');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：$e');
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
      widget.onToast('读取配置失败：$e');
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
      default:
        return '排序';
    }
  }

  Future<void> _openSortSheet() async {
    LauncherApi.instance.haptic();
    const options = [
      ('default', '默认顺序', '损坏置顶，已开启的模组排在前面', Icons.sort_rounded),
      ('recent', '最近安装', '最新导入或刚更新的模组排在最前', Icons.schedule_rounded),
      ('name', '按名称排序', '按模组名称 A–Z 字母顺序排列', Icons.sort_by_alpha_rounded),
      ('issues', '异常优先', '损坏、缺前置或重复模组排在最前', Icons.warning_amber_rounded),
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('模组排序方式', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final opt in options) ...[
                GlassSurfaceCard(
                  lightweight: true,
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
    _enabledCount = widget.mods.where((m) => m.enabled && !m.broken).length;
    _issueCount = widget.mods.where((m) => m.hasIssue).length;
    _configurableCount = widget.mods.where((m) => m.hasConfig).length;
    _contentPackCount = widget.mods.where((m) => m.isContentPack).length;
  }

  List<ModItem> get _filteredMods {
    final key = (widget.mods, _filter, _sortBy, _onlyConfigurable, _onlyContentPack, _query);
    if (_filterKey == key) return _filtered;
    final q = _query;
    final filtered = widget.mods.where((m) {
      if (_filter == 'enabled' && !m.enabled) return false;
      if (_filter == 'disabled' && m.enabled) return false;
      if (_filter == 'issues' && !m.hasIssue) return false;
      if (_onlyConfigurable && !m.hasConfig) return false;
      if (_onlyContentPack && !m.isContentPack) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.uniqueId.toLowerCase().contains(q) ||
          m.author.toLowerCase().contains(q) ||
          m.description.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'recent':
          final tCmp = b.installedAtMs.compareTo(a.installedAtMs);
          if (tCmp != 0) return tCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'name':
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'issues':
          final iCmp = (b.hasIssue ? 1 : 0).compareTo(a.hasIssue ? 1 : 0);
          if (iCmp != 0) return iCmp;
          final bCmp = (b.broken ? 1 : 0).compareTo(a.broken ? 1 : 0);
          if (bCmp != 0) return bCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        default:
          final bCmp = (b.broken ? 1 : 0).compareTo(a.broken ? 1 : 0);
          if (bCmp != 0) return bCmp;
          final eCmp = (b.enabled ? 1 : 0).compareTo(a.enabled ? 1 : 0);
          if (eCmp != 0) return eCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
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
    final headerHeight = _showFilters ? 192.0 : 146.0;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: topPad + headerHeight,
          child: ListView.builder(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(hPad, topPad + headerHeight + 4, hPad, bottomPad + (isTablet ? 76 : 98)),
            itemCount: filtered.isEmpty ? 1 : rows,
            itemBuilder: (context, row) {
              if (filtered.isEmpty) {
                return ResponsiveCenter(
                  child: EmptyStateCard(
                    icon: Icons.extension_outlined,
                    title: widget.mods.isEmpty ? '还没有安装模组' : '没有找到匹配的模组',
                    subtitle: widget.mods.isEmpty
                        ? '点击右上角 + 号可单选或多选批量导入压缩包（支持 .zip / .7z），系统会自动识别类型并检查前置。'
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
            },
          ),
        ),

        // Pinned Top Header + Stadium Glass Search Bar + Collapsible Filters with Progressive Blur
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            bottomFade: 14,
            child: ResponsiveCenter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                // Fixed height (56dp) keeps the search bar 100% stationary when toggling multi-select
                SizedBox(
                  height: 56,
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
                            height: 56,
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
                        : SizedBox(
                            key: const ValueKey('normal_hdr'),
                            height: 56,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ScreenHeader(
                                title: 'Mod 管理',
                                subtitle: widget.profiles.isCustomUnsaved
                                    ? '临时调整 · 已开 $_enabledCount / ${widget.mods.length}'
                                    : widget.profiles.activeProfile != null &&
                                            widget.profiles.activeProfileId != 'default'
                                        ? '${widget.profiles.activeProfile!.name} · 已开 $_enabledCount / ${widget.mods.length}'
                                        : '共 ${widget.mods.length} 个模组 · 已开 $_enabledCount 个',
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    HeaderActionButton(
                                      icon: Icons.layers_outlined,
                                      tooltip: '切换模组方案',
                                      onPressed: _openProfilesSheet,
                                    ),
                                    const SizedBox(width: 8),
                                    HeaderActionButton(
                                      icon: Icons.add_rounded,
                                      tooltip: '导入 Mod 压缩包',
                                      onPressed: () async {
                                        LauncherApi.instance.haptic('confirm');
                                        try {
                                          await LauncherApi.instance.mods.pickAndImportMod();
                                        } catch (e) {
                                          widget.onToast('打开选择器失败：$e');
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GlassSurfaceCard(
                        lightweight: true,
                        borderRadius: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        tintColor: cs.surfaceContainerHigh,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: _searchChanged,
                          style: const TextStyle(fontSize: 13.8),
                          decoration: InputDecoration(
                            hintText: '搜索模组名、作者或简介',
                            hintStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                            prefixIcon: Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
                            prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                            border: InputBorder.none,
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
                      lightweight: true,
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
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: _showFilters
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                for (final chip in [
                                  ('all', '全部 ${widget.mods.length}'),
                                  ('enabled', '已开 $_enabledCount'),
                                  ('disabled', '已关 ${widget.mods.length - _enabledCount}'),
                                  ('issues', '异常 $_issueCount'),
                                ]) ...[
                                  _GlassFilterPill(
                                    label: chip.$2,
                                    selected: _filter == chip.$1,
                                    danger: chip.$1 == 'issues' && _issueCount > 0,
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
                        )
                      : const SizedBox.shrink(),
                ),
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

    return Opacity(
      key: ValueKey(mod.folderPath),
      opacity: (mod.enabled || mod.broken || isSelected) ? 1.0 : 0.72,
      child: GlassSurfaceCard(
        lightweight: true,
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
                      letter: mod.name.isNotEmpty ? mod.name : mod.uniqueId,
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
                            mod.name.isNotEmpty ? mod.name : mod.uniqueId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'v${mod.version} · ${mod.author}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                ),
                              ),
                              if (mod.isContentPack) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: cs.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '内容包',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onTertiaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                              if (mod.hasIssue) ...[
                                const SizedBox(width: 6),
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
                            ],
                          ),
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
                          InfoLine(label: '模组编号', value: mod.uniqueId, mono: true),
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
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (mod.hasConfig)
                                FilledButton.tonalIcon(
                                  onPressed: () => _openConfigEditor(mod),
                                  icon: const Icon(Icons.tune_rounded, size: 16),
                                  label: const Text('编辑配置', style: TextStyle(fontSize: 12.5)),
                                ),
                              OutlinedButton.icon(
                                onPressed: () => _backupMod(mod),
                                icon: const Icon(Icons.backup_outlined, size: 16),
                                label: const Text('备份', style: TextStyle(fontSize: 12.5)),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _deleteMod(mod),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: cs.error,
                                  side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                label: const Text('删除', style: TextStyle(fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

