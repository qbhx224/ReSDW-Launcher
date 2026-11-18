import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class ModsPage extends StatefulWidget {
  final List<ModItem> mods;
  final String initialFilter;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const ModsPage({
    super.key,
    required this.mods,
    required this.initialFilter,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<ModsPage> createState() => ModsPageState();
}

class ModsPageState extends State<ModsPage> {
  final _searchCtrl = TextEditingController();
  late String _filter;
  bool _showFilters = false;
  final Set<String> _expanded = {};

  // Multi-select batch mode
  bool _selectionMode = false;
  final Set<String> _selectedPaths = {};
  bool _batchBusy = false;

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
    // Prune deleted paths from selection
    final existing = widget.mods.map((m) => m.folderPath).toSet();
    _selectedPaths.removeWhere((p) => !existing.contains(p));
    if (_selectionMode && _selectedPaths.isEmpty) {
      _selectionMode = false;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _enterSelection(ModItem mod) {
    NativeBridge.instance.haptic('confirm');
    setState(() {
      _selectionMode = true;
      _selectedPaths.add(mod.folderPath);
    });
  }

  void _toggleSelection(ModItem mod) {
    NativeBridge.instance.haptic();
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
    NativeBridge.instance.haptic();
    setState(() {
      _selectionMode = false;
      _selectedPaths.clear();
    });
  }

  Future<void> _batchToggle(bool enable) async {
    if (_selectedPaths.isEmpty || _batchBusy) return;
    setState(() => _batchBusy = true);
    NativeBridge.instance.haptic('confirm');
    final targets = widget.mods
        .where((m) => _selectedPaths.contains(m.folderPath) && !m.broken && m.enabled != enable)
        .toList();
    int changed = 0;
    try {
      for (final m in targets) {
        await NativeBridge.instance.call('toggleMod', {
          'folderPath': m.folderPath,
          'enable': enable,
        });
        changed++;
      }
      widget.onToast(enable ? '已批量启用 $changed 个模组' : '已批量禁用 $changed 个模组');
      _exitSelection();
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('批量操作失败：$e');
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
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('deleteMods', {
        'folderPaths': _selectedPaths.toList(),
      });
      final deleted = res is Map ? (res['deleted'] ?? count) : count;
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
    NativeBridge.instance.haptic();
    try {
      await NativeBridge.instance.call('toggleMod', {
        'folderPath': mod.folderPath,
        'enable': !mod.enabled,
      });
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('操作失败：$e');
    }
  }

  Future<void> _enableDependency(String uniqueId) async {
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('enableModById', {'uniqueId': uniqueId});
      if (res is Map && res['ok'] == true) {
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
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('backupMod', {'folderPath': mod.folderPath});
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
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteMods', {
        'folderPaths': [mod.folderPath],
      });
      widget.onToast('已删除 ${mod.name}');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  Future<void> _openConfigEditor(ModItem mod) async {
    NativeBridge.instance.haptic();
    try {
      final structured = await NativeBridge.instance.call('readModConfigStructured', {
        'folderPath': mod.folderPath,
      });
      final rawRes = await NativeBridge.instance.call('readModConfig', {
        'folderPath': mod.folderPath,
      });
      final rawJson = (rawRes is Map ? rawRes['content']?.toString() : null) ?? '{}';
      final fields = (structured is Map && structured['fields'] is List)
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabledCount = widget.mods.where((m) => m.enabled && !m.broken).length;
    final issueCount = widget.mods.where((m) => m.hasIssue).length;
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = widget.mods.where((m) {
      if (_filter == 'enabled' && !m.enabled) return false;
      if (_filter == 'disabled' && m.enabled) return false;
      if (_filter == 'issues' && !m.hasIssue) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.uniqueId.toLowerCase().contains(q) ||
          m.author.toLowerCase().contains(q) ||
          m.description.toLowerCase().contains(q);
    }).toList();

    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final allFilteredSelected = filtered.isNotEmpty &&
        filtered.every((m) => _selectedPaths.contains(m.folderPath));
    final headerHeight = _showFilters ? 196.0 : 148.0;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: topPad + headerHeight,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(20, topPad + headerHeight + 4, 20, bottomPad + 98),
            children: [
              if (filtered.isEmpty)
                EmptyStateCard(
                  icon: Icons.extension_outlined,
                  title: widget.mods.isEmpty ? '还没有安装模组' : '没有找到匹配的模组',
                  subtitle: widget.mods.isEmpty
                      ? '点击右下角 + 号导入模组压缩包（支持 .zip / .7z），系统会自动解压并检查所需前置。'
                      : '请尝试清空搜索内容或切换筛选条件。',
                )
              else
                for (final mod in filtered) ...[
                  _buildModCard(context, mod),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),

        // Pinned Top Header + Stadium Glass Search Bar + Collapsible Filters with Progressive Blur
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: PinnedBlurHeader(
            bottomFade: 14,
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
                                    NativeBridge.instance.haptic();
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
                                subtitle: '共 ${widget.mods.length} 个模组 · 已启用 $enabledCount 个',
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                GlassSurfaceCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  tintColor: isLiquid
                      ? (isDark
                          ? cs.surfaceContainerHigh.withValues(alpha: 0.50)
                          : Colors.white.withValues(alpha: 0.66))
                      : cs.surfaceContainerHigh,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '搜索模组名称、作者或简介',
                      hintStyle: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                      prefixIcon: Icon(Icons.search_rounded, size: 21, color: cs.onSurfaceVariant),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchCtrl.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 19),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                          IconButton(
                            icon: Icon(
                              Icons.filter_list_rounded,
                              size: 21,
                              color: _filter != 'all' ? cs.primary : cs.onSurfaceVariant,
                            ),
                            onPressed: () {
                              NativeBridge.instance.haptic();
                              setState(() => _showFilters = !_showFilters);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: _showFilters
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final chip in [
                                  ('all', '全部 (${widget.mods.length})'),
                                  ('enabled', '已启用 ($enabledCount)'),
                                  ('disabled', '已禁用 (${widget.mods.length - enabledCount})'),
                                  ('issues', '异常 ($issueCount)'),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: FilterChip(
                                      label: Text(chip.$2),
                                      selected: _filter == chip.$1,
                                      onSelected: (_) {
                                        NativeBridge.instance.haptic();
                                        setState(() => _filter = chip.$1);
                                      },
                                    ),
                                  ),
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

        // Bottom Floating Controls: Glass FAB (normal) <-> Liquid Glass Batch Bar (selection mode)
        Positioned(
          left: _selectionMode ? 18 : null,
          right: _selectionMode ? 18 : 20,
          bottom: bottomPad + 14,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _selectionMode
                ? _buildBatchActionBar(context)
                : GlassFab(
                    key: const ValueKey('mod_fab'),
                    icon: Icons.add_rounded,
                    tooltip: '导入 Mod 压缩包',
                    onPressed: () async {
                      NativeBridge.instance.haptic('confirm');
                      try {
                        await NativeBridge.instance.call('pickAndImportMod');
                      } catch (e) {
                        widget.onToast('打开选择器失败：$e');
                      }
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildBatchActionBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
          icon: Icons.delete_outline_rounded,
          label: '删除',
          color: cs.error,
          disabled: _batchBusy,
          onTap: _batchDelete,
        ),
      ],
    );

    if (!isLiquid) {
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

    return GlassContainer.card(
      key: const ValueKey('batch_bar_glass'),
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: isDark
          ? cs.surfaceContainerHighest.withValues(alpha: 0.55)
          : Colors.white.withValues(alpha: 0.65),
      child: row,
    );
  }

  Widget _buildModCard(BuildContext context, ModItem mod) {
    final cs = Theme.of(context).colorScheme;
    final isExpanded = !_selectionMode && _expanded.contains(mod.folderPath);
    final isSelected = _selectedPaths.contains(mod.folderPath);

    return Opacity(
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
                  NativeBridge.instance.haptic();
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
                      active: mod.enabled,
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
                            value: mod.enabled,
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

class _BatchBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool disabled;
  final VoidCallback onTap;

  const _BatchBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: disabled ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: disabled ? color.withValues(alpha: 0.4) : color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: disabled ? color.withValues(alpha: 0.4) : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModConfigSheet extends StatefulWidget {
  final ModItem mod;
  final String initialRaw;
  final List<Map<String, dynamic>> initialFields;
  final VoidCallback onSaved;
  final void Function(String msg) onError;

  const _ModConfigSheet({
    required this.mod,
    required this.initialRaw,
    required this.initialFields,
    required this.onSaved,
    required this.onError,
  });

  @override
  State<_ModConfigSheet> createState() => _ModConfigSheetState();
}

class _ModConfigSheetState extends State<_ModConfigSheet> {
  late TextEditingController _rawCtrl;
  late List<Map<String, dynamic>> _fields;
  bool _formMode = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rawCtrl = TextEditingController(text: widget.initialRaw);
    _fields = widget.initialFields.map((e) => Map<String, dynamic>.from(e)).toList();
    _formMode = _fields.isNotEmpty;
  }

  @override
  void dispose() {
    _rawCtrl.dispose();
    super.dispose();
  }

  void _updateField(int idx, dynamic nextVal) {
    setState(() {
      _fields[idx]['value'] = nextVal;
      try {
        final decoded = jsonDecode(_rawCtrl.text);
        if (decoded is Map<String, dynamic>) {
          final key = _fields[idx]['key'].toString();
          if (_fields[idx]['type'] == 'json' && nextVal is String) {
            decoded[key] = jsonDecode(nextVal);
          } else {
            decoded[key] = nextVal;
          }
          _rawCtrl.text = const JsonEncoder.withIndent('  ').convert(decoded);
        }
      } catch (_) {}
    });
  }

  Future<void> _save() async {
    try {
      jsonDecode(_rawCtrl.text);
    } catch (_) {
      widget.onError('配置格式有误，请检查括号或引号后再保存');
      return;
    }
    setState(() => _saving = true);
    try {
      await NativeBridge.instance.call('writeModConfig', {
        'folderPath': widget.mod.folderPath,
        'content': _rawCtrl.text,
      });
      NativeBridge.instance.haptic('confirm');
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onError('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.mod.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('模组配置（保存时自动防损坏）', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (_fields.isNotEmpty)
                  FilledButton.tonal(
                    onPressed: () => setState(() => _formMode = !_formMode),
                    child: Text(_formMode ? '代码视图' : '常规视图', style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _formMode && _fields.isNotEmpty
                  ? ListView.separated(
                      itemCount: _fields.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final f = _fields[i];
                        final type = (f['type'] ?? 'string').toString();
                        final key = (f['key'] ?? '').toString();
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(key, style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace')),
                              ),
                              if (type == 'bool')
                                Switch(
                                  value: f['value'] == true,
                                  onChanged: (v) => _updateField(i, v),
                                )
                              else
                                SizedBox(
                                  width: 140,
                                  child: TextFormField(
                                    initialValue: '${f['value'] ?? ''}',
                                    keyboardType: type == 'number' ? TextInputType.number : TextInputType.text,
                                    textAlign: type == 'number' ? TextAlign.end : TextAlign.start,
                                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      filled: true,
                                      fillColor: cs.surfaceContainerLowest,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onChanged: (val) {
                                      if (type == 'number') {
                                        final n = num.tryParse(val);
                                        if (n != null) _updateField(i, n);
                                      } else {
                                        _updateField(i, val);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    )
                  : TextField(
                      controller: _rawCtrl,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: cs.surfaceContainerLowest,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '保存中...' : '保存配置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
