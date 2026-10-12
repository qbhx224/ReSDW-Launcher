import 'dart:convert';
import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';

class ModsPage extends StatefulWidget {
  final List<ModItem> mods;
  final String initialFilter;
  final VoidCallback onRefresh;
  final void Function(String msg) onToast;

  const ModsPage({
    super.key,
    required this.mods,
    required this.initialFilter,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<ModsPage> createState() => _ModsPageState();
}

class _ModsPageState extends State<ModsPage> {
  final _searchCtrl = TextEditingController();
  late String _filter;
  bool _showFilters = false;
  final Set<String> _expanded = {};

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
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleMod(ModItem mod) async {
    NativeBridge.instance.haptic();
    try {
      await NativeBridge.instance.call('toggleMod', {
        'folderPath': mod.folderPath,
        'enable': !mod.enabled,
      });
      widget.onToast('${mod.name} 已${mod.enabled ? '禁用' : '启用'}');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('切换失败：$e');
    }
  }

  Future<void> _enableDep(String uniqueId) async {
    NativeBridge.instance.haptic();
    try {
      final res = await NativeBridge.instance.call('enableModById', {'uniqueId': uniqueId});
      final ok = res is Map && res['ok'] == true;
      widget.onToast(ok ? '已一键启用依赖：$uniqueId' : '未在禁用列表中找到 $uniqueId');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('启用依赖失败：$e');
    }
  }

  Future<void> _backupMod(ModItem mod) async {
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('backupMod', {'folderPath': mod.folderPath});
      final name = res is Map ? res['backupPath']?.toString() : null;
      widget.onToast(name != null ? '已备份模组：$name' : '备份完成');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('备份失败：$e');
    }
  }

  Future<void> _confirmDelete(ModItem mod) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除模组'),
        content: Text('将安全删除 ${mod.name} 所在目录，此操作不可撤销（建议先点击备份）。'),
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
    if (confirmed != true) return;
    try {
      await NativeBridge.instance.call('deleteMods', {
        'folderPaths': [mod.folderPath],
      });
      widget.onToast('已安全删除 ${mod.name}');
      widget.onRefresh();
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  Future<void> _openConfigEditor(ModItem mod) async {
    try {
      final res = await NativeBridge.instance
          .call('readModConfigStructured', {'folderPath': mod.folderPath});
      if (!mounted) return;
      if (res is! Map || res['ok'] != true) {
        widget.onToast('无法读取 config.json');
        return;
      }
      final raw = (res['content'] ?? '{}').toString();
      final fields = (res['fields'] as List?)
              ?.whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList() ??
          <Map<String, dynamic>>[];

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => _ConfigEditorSheet(
          mod: mod,
          initialRaw: raw,
          initialFields: fields,
          onSaved: () {
            widget.onToast('config.json 已原子保存');
          },
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast('打开配置失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _searchCtrl.text.trim().toLowerCase();
    final enabledCount = widget.mods.where((m) => m.enabled && !m.broken).length;
    final issueCount = widget.mods.where((m) => m.hasIssue).length;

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

    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 16,
            20,
            bottomPad + 136,
          ),
          children: [
            ScreenHeader(
              title: 'Mod 管理',
              subtitle: '共 ${widget.mods.length} 个模组 · $enabledCount 个已启用',
              onRefresh: widget.onRefresh,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '搜索 Mod 名称、作者或 UniqueID',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: cs.surfaceContainerLowest,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: cs.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: cs.outlineVariant),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searchCtrl.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      ),
                    IconButton(
                      icon: Icon(
                        Icons.filter_list_rounded,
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
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: _showFilters
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final entry in [
                              ('all', '全部'),
                              ('enabled', '已启用'),
                              ('disabled', '已禁用'),
                              ('issues', issueCount > 0 ? '问题 $issueCount' : '问题'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  selected: _filter == entry.$1,
                                  label: Text(entry.$2),
                                  onSelected: (_) {
                                    NativeBridge.instance.haptic();
                                    setState(() => _filter = entry.$1);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              EmptyStateCard(
                icon: Icons.inventory_2_outlined,
                title: q.isNotEmpty || _filter != 'all' ? '没有匹配的模组' : '还没有安装模组',
                subtitle: q.isNotEmpty || _filter != 'all'
                    ? '尝试清空搜索词或切换到「全部」查看已安装模组。'
                    : '点击右下角 + 按钮从 ZIP / 7z 压缩包原子安装模组。',
              )
            else
              for (final mod in filtered) ...[
                _buildModCard(context, mod),
                const SizedBox(height: 12),
              ],
          ],
        ),
        Positioned(
          right: 20,
          bottom: bottomPad + 16,
          child: FloatingActionButton(
            heroTag: 'fab_import_mod',
            onPressed: () async {
              NativeBridge.instance.haptic('confirm');
              try {
                await NativeBridge.instance.call('pickAndImportMod');
              } catch (e) {
                widget.onToast('打开选择器失败：$e');
              }
            },
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildModCard(BuildContext context, ModItem mod) {
    final cs = Theme.of(context).colorScheme;
    final isExpanded = _expanded.contains(mod.folderPath);

    return Opacity(
      opacity: (mod.enabled || mod.broken) ? 1.0 : 0.72,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: mod.broken ? BorderSide(color: cs.error, width: 1.2) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: () {
                NativeBridge.instance.haptic();
                setState(() {
                  if (isExpanded) {
                    _expanded.remove(mod.folderPath);
                  } else {
                    _expanded.add(mod.folderPath);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    LetterAvatar(letter: mod.name, active: mod.enabled, danger: mod.broken),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  mod.name,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (mod.hasIssue) ...[
                                const SizedBox(width: 4),
                                Icon(Icons.warning_amber_rounded, size: 16, color: cs.error),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${mod.broken ? 'Manifest 损坏' : 'v${mod.version}'} · ${mod.author}',
                                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (mod.isContentPack) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: cs.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '内容包',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onTertiaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (!mod.broken)
                      Switch(
                        value: mod.enabled,
                        onChanged: (_) => _toggleMod(mod),
                      ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.expand_more_rounded, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            if (mod.hasIssue)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (mod.broken)
                        Text(
                          'manifest.json 损坏：${mod.brokenReason ?? '解析失败'}',
                          style: TextStyle(fontSize: 11.5, color: cs.onErrorContainer),
                        ),
                      if (mod.isDuplicate)
                        Text(
                          '检测到重复 UniqueID，建议删除重复版本',
                          style: TextStyle(fontSize: 11.5, color: cs.onErrorContainer),
                        ),
                      if (mod.missingDependencies.isNotEmpty)
                        Text(
                          '缺少前置模组：${mod.missingDependencies.join(', ')}',
                          style: TextStyle(fontSize: 11.5, color: cs.onErrorContainer),
                        ),
                      if (mod.disabledDependencies.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final dep in mod.disabledDependencies)
                              FilledButton(
                                onPressed: () => _enableDep(dep),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                                child: Text('一键启用 $dep'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(),
                          const SizedBox(height: 8),
                          if (mod.description.isNotEmpty) ...[
                            Text(
                              mod.description,
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.45),
                            ),
                            const SizedBox(height: 8),
                          ],
                          InfoLine(label: 'UniqueID', value: mod.uniqueId, mono: true),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (mod.hasConfig)
                                TextButton.icon(
                                  onPressed: () => _openConfigEditor(mod),
                                  icon: const Icon(Icons.tune_rounded, size: 17),
                                  label: const Text('配置'),
                                ),
                              if (!mod.broken)
                                TextButton.icon(
                                  onPressed: () => _backupMod(mod),
                                  icon: const Icon(Icons.archive_outlined, size: 17),
                                  label: const Text('备份'),
                                ),
                              TextButton.icon(
                                style: TextButton.styleFrom(foregroundColor: cs.error),
                                onPressed: () => _confirmDelete(mod),
                                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                                label: const Text('删除'),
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

class _ConfigEditorSheet extends StatefulWidget {
  final ModItem mod;
  final String initialRaw;
  final List<Map<String, dynamic>> initialFields;
  final VoidCallback onSaved;
  final void Function(String) onError;

  const _ConfigEditorSheet({
    required this.mod,
    required this.initialRaw,
    required this.initialFields,
    required this.onSaved,
    required this.onError,
  });

  @override
  State<_ConfigEditorSheet> createState() => _ConfigEditorSheetState();
}

class _ConfigEditorSheetState extends State<_ConfigEditorSheet> {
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
      widget.onError('JSON 语法有误，请检查后再保存');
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
                      Text('config.json（原子落盘保护）', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (_fields.isNotEmpty)
                  FilledButton.tonal(
                    onPressed: () => setState(() => _formMode = !_formMode),
                    child: Text(_formMode ? '原始 JSON' : '表单视图', style: const TextStyle(fontSize: 12)),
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
