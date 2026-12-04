import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import 'md3_components.dart';

Future<void> showModProfilesSheet({
  required BuildContext context,
  required ModProfilesState profilesState,
  required List<ModItem> mods,
  required Future<void> Function() onRefresh,
  required void Function(String msg) onToast,
}) async {
  LauncherApi.instance.haptic();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => _ModProfilesSheet(
      profilesState: profilesState,
      mods: mods,
      onRefresh: onRefresh,
      onToast: onToast,
    ),
  );
}

class _ModProfilesSheet extends StatefulWidget {
  final ModProfilesState profilesState;
  final List<ModItem> mods;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _ModProfilesSheet({
    required this.profilesState,
    required this.mods,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_ModProfilesSheet> createState() => _ModProfilesSheetState();
}

class _ModProfilesSheetState extends State<_ModProfilesSheet> {
  late ModProfilesState _state;
  StreamSubscription<NativeEvent>? _eventSub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _state = widget.profilesState;
    _eventSub = LauncherApi.instance.events.listen((ev) {
      if (ev.name == 'refresh' && mounted) {
        _reloadState(syncParent: false);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _reloadState({bool syncParent = true}) async {
    final loaded = await LauncherApi.instance.profiles.getModProfiles();
    if (loaded != null && mounted) {
      setState(() => _state = loaded);
    }
    if (syncParent) await widget.onRefresh();
  }

  Future<void> _apply(ModProfile p) async {
    if (_busy) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      final res = await LauncherApi.instance.profiles.applyProfile(p.id);
      widget.onToast('已切换到「${p.name}」（开启 ${res.enabledCount} 个模组）');
      await _reloadState();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onToast('切换失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createNew() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建模组方案'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(
            hintText: '例如：只开 CJB / 大型扩展',
            helperText: '会记住现在开启的模组，以后一键切换',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;

    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.profiles.createProfile(name);
      widget.onToast('已保存方案「$name」');
      await _reloadState();
    } catch (e) {
      widget.onToast('保存失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importProfile() async {
    if (_busy) return;
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.profiles.pickAndImport();
    } catch (e) {
      widget.onToast('无法打开文件选择器：${formatRpcError(e)}');
    }
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _shareProfile(ModProfile p) async {
    if (_busy) return;
    LauncherApi.instance.haptic();

    int packModCount = p.enabledModIds.length;
    int packBytes = 0;
    try {
      final info = await LauncherApi.instance.profiles.getShareInfo(p.id);
      packModCount = info.modCount;
      packBytes = info.totalBytes;
    } catch (_) {}

    if (!mounted) return;
    final mode = await showModalBottomSheet<String>(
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
              Text('分享「${p.name}」', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                '可以直接把模组打成整合包发给好友，或者只发轻量的方案清单。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (packModCount > 0) ...[
                GlassSurfaceCard(
                  lightweight: true,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  borderColor: cs.primary.withValues(alpha: 0.45),
                  onTap: () => Navigator.pop(ctx, 'bundle'),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.folder_zip_outlined, color: cs.onPrimaryContainer, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '打包模组一起分享（推荐）',
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '包含 $packModCount 个模组 · 约 ${_fmtSize(packBytes)}，好友导入一键装齐',
                              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              GlassSurfaceCard(
                lightweight: true,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                onTap: () => Navigator.pop(ctx, 'manifest'),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.description_outlined, color: cs.onSecondaryContainer, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '仅分享方案清单',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '轻量文件，只记录模组列表与版本，好友缺模组时自动提醒',
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
    if (mode == null) return;

    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    if (mode == 'bundle') {
      widget.onToast('正在打包 $packModCount 个模组，请稍候...');
    }
    try {
      await LauncherApi.instance.profiles.exportAndShare(p.id, includeMods: mode == 'bundle');
    } catch (e) {
      widget.onToast('分享失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showMissingModsForProfile(ModProfile p, List<String> missingIds) async {
    if (missingIds.isEmpty) return;
    LauncherApi.instance.haptic();
    await showModalBottomSheet<void>(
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
              Text(
                '「${p.name}」缺少 ${missingIds.length} 个模组',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '以下模组尚未安装到手机，补装后切换此方案会自动启用。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.42),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: missingIds.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final uid = missingIds[idx];
                    final hint = p.hintFor(uid);
                    final name = (hint != null && hint.name.isNotEmpty) ? hint.name : uid;
                    final ver = hint?.version ?? '';
                    return GlassSurfaceCard(
                      lightweight: true,
                      borderRadius: 15,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.8, fontWeight: FontWeight.w600),
                                ),
                                if (uid != name) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    uid,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (ver.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: cs.secondaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'v$ver',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        LauncherApi.instance.haptic('confirm');
                        final lines = missingIds.asMap().entries.map((e) {
                          final uid = e.value;
                          final hint = p.hintFor(uid);
                          final n = (hint != null && hint.name.isNotEmpty) ? hint.name : uid;
                          final v = hint?.version ?? '';
                          return '${e.key + 1}. $n${v.isNotEmpty ? ' (v$v)' : ''}${uid != n ? ' [$uid]' : ''}';
                        }).join('\n');
                        await LauncherApi.instance.system.copyText('方案「${p.name}」缺少的模组清单：\n$lines');
                        widget.onToast('已复制缺失模组清单');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('复制清单'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('知道了'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _snapshotIntoProfile(ModProfile p) async {
    if (_busy || p.builtin) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.profiles.snapshotProfile(p.id);
      widget.onToast('已用当前开启的模组更新「${p.name}」');
      await _reloadState();
    } catch (e) {
      widget.onToast('更新失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editProfile(ModProfile p) async {
    if (_busy || p.builtin) return;
    LauncherApi.instance.haptic();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => _EditModProfileSheet(
        profile: p,
        mods: widget.mods,
        onToast: widget.onToast,
      ),
    );
    if (saved == true && mounted) {
      await _reloadState();
    }
  }

  Future<void> _delete(ModProfile p) async {
    if (_busy || p.builtin) return;
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.profiles.deleteProfile(p.id);
      widget.onToast('已删除方案「${p.name}」');
      await _reloadState();
    } catch (e) {
      widget.onToast('删除失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '模组方案 (${_state.profiles.length})',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _state.profiles.length > 3
                          ? '上下滑动查看全部方案，可分享或导入'
                          : '不同存档可搭配不同模组，不额外占空间',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: _busy ? null : _importProfile,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: const Text('导入', style: TextStyle(fontSize: 12.5)),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _createNew,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('新建', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_state.isCustomUnsaved) ...[
            GlassSurfaceCard(
              lightweight: true,
              borderRadius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              tintColor: cs.primaryContainer.withValues(alpha: 0.65),
              borderColor: cs.primary.withValues(alpha: isDark ? 0.35 : 0.28),
              child: Row(
                children: [
                  Icon(Icons.edit_note_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '当前为临时调整，点「新建」存成新方案，或点方案右侧菜单更新',
                      style: TextStyle(fontSize: 11.8, color: cs.onPrimaryContainer),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          // Fixed-height scrollable container: fits 3 cards neatly; 4+ cards scroll smoothly upward
          SizedBox(
            height: 236,
            child: ListView.separated(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: const EdgeInsets.only(bottom: 6),
              itemCount: _state.profiles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = _state.profiles[i];
                final active = p.id == _state.activeProfileId;
                final installedLower = widget.mods
                    .where((m) => !m.broken && m.uniqueId.isNotEmpty)
                    .map((m) => m.uniqueId.toLowerCase())
                    .toSet();
                final missingIds = p.builtin
                    ? const <String>[]
                    : p.enabledModIds.where((id) => !installedLower.contains(id.toLowerCase())).toList();
                return GlassSurfaceCard(
                  lightweight: true,
                  padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
                  borderColor: active ? cs.primary : null,
                  borderWidth: active ? 1.8 : 1.0,
                  onTap: _busy ? null : () => _apply(p),
                  child: Row(
                    children: [
                      Icon(
                        p.id == 'vanilla'
                            ? Icons.spa_outlined
                            : active
                                ? Icons.check_circle_rounded
                                : Icons.layers_outlined,
                        size: 20,
                        color: active ? cs.primary : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.id == 'vanilla'
                                  ? '关掉全部模组，玩纯原版${active ? ' · 当前使用' : ''}'
                                  : p.id == 'default'
                                      ? '开启全部 ${p.enabledModIds.length} 个模组${active ? ' · 当前使用' : ''}'
                                      : missingIds.isNotEmpty
                                          ? '开启 ${p.enabledModIds.length - missingIds.length} 个 · 缺 ${missingIds.length} 个未装${active ? ' · 当前使用' : ''}'
                                          : '开启 ${p.enabledModIds.length} 个模组${active ? ' · 当前使用' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: missingIds.isNotEmpty ? cs.error : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (p.id == 'default')
                        IconButton(
                          onPressed: _busy ? null : () => _shareProfile(p),
                          icon: Icon(Icons.ios_share_rounded, size: 18, color: cs.onSurfaceVariant),
                          tooltip: '分享方案',
                          visualDensity: VisualDensity.compact,
                        )
                      else if (!p.builtin)
                        PopupMenuButton<String>(
                          enabled: !_busy,
                          tooltip: '更多操作',
                          icon: Icon(Icons.more_vert_rounded, size: 20, color: cs.onSurfaceVariant),
                          onSelected: (action) {
                            switch (action) {
                              case 'missing':
                                _showMissingModsForProfile(p, missingIds);
                                break;
                              case 'edit':
                                _editProfile(p);
                                break;
                              case 'snapshot':
                                _snapshotIntoProfile(p);
                                break;
                              case 'share':
                                _shareProfile(p);
                                break;
                              case 'delete':
                                _delete(p);
                                break;
                            }
                          },
                          itemBuilder: (ctx) => [
                            if (missingIds.isNotEmpty)
                              PopupMenuItem(
                                value: 'missing',
                                child: Row(
                                  children: [
                                    Icon(Icons.warning_amber_rounded, size: 18, color: cs.error),
                                    const SizedBox(width: 10),
                                    Text('查看缺失模组 (${missingIds.length})', style: TextStyle(color: cs.error)),
                                  ],
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 10),
                                  Text('修改方案'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'snapshot',
                              child: Row(
                                children: [
                                  Icon(Icons.sync_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text('用当前模组更新'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'share',
                              child: Row(
                                children: [
                                  Icon(Icons.ios_share_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text('分享方案'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 18, color: cs.error),
                                  const SizedBox(width: 10),
                                  Text('删除方案', style: TextStyle(color: cs.error)),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        const SizedBox(width: 8),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EditModProfileSheet extends StatefulWidget {
  final ModProfile profile;
  final List<ModItem> mods;
  final void Function(String msg) onToast;

  const _EditModProfileSheet({
    required this.profile,
    required this.mods,
    required this.onToast,
  });

  @override
  State<_EditModProfileSheet> createState() => _EditModProfileSheetState();
}

class _EditModProfileSheetState extends State<_EditModProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final Set<String> _selectedIds;
  late final List<ModItem> _validMods;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.name);
    _validMods = widget.mods.where((m) => !m.broken && m.uniqueId.isNotEmpty).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _selectedIds = widget.profile.enabledModIds.map((e) => e.toLowerCase()).toSet();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  bool _isSelected(ModItem mod) => _selectedIds.contains(mod.uniqueId.toLowerCase());

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      widget.onToast('方案名称不能为空');
      return;
    }
    setState(() => _saving = true);
    LauncherApi.instance.haptic('confirm');
    try {
      // Preserve canonical UniqueId casing for local mods + any un-installed IDs already in profile
      final resultIds = <String>[];
      final seenLower = <String>{};
      for (final m in _validMods) {
        final key = m.uniqueId.toLowerCase();
        if (_selectedIds.contains(key) && seenLower.add(key)) {
          resultIds.add(m.uniqueId);
        }
      }
      for (final orig in widget.profile.enabledModIds) {
        final key = orig.toLowerCase();
        if (_selectedIds.contains(key) && seenLower.add(key)) {
          resultIds.add(orig);
        }
      }

      await LauncherApi.instance.profiles.updateProfile(
        profileId: widget.profile.id,
        name: name,
        enabledModIds: resultIds,
      );
      widget.onToast('已保存「$name」（共 ${resultIds.length} 个模组）');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      widget.onToast('保存失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selectedLocalCount = _validMods.where(_isSelected).length;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('修改模组方案', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              maxLength: 24,
              decoration: InputDecoration(
                labelText: '方案名称',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '已选 $selectedLocalCount / ${_validMods.length} 个模组',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    LauncherApi.instance.haptic();
                    setState(() {
                      _selectedIds
                        ..clear()
                        ..addAll(_validMods.where((m) => m.enabled).map((m) => m.uniqueId.toLowerCase()));
                    });
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: const Text('用当前开启的', style: TextStyle(fontSize: 12)),
                ),
                TextButton(
                  onPressed: () {
                    LauncherApi.instance.haptic();
                    setState(() {
                      if (selectedLocalCount == _validMods.length) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds
                          ..clear()
                          ..addAll(_validMods.map((m) => m.uniqueId.toLowerCase()));
                      }
                    });
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Text(
                    selectedLocalCount == _validMods.length ? '全不选' : '全选',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Expanded(
              child: _validMods.isEmpty
                  ? Center(
                      child: Text(
                        '还没有安装模组',
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      ),
                    )
                  : ListView.separated(
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      itemCount: _validMods.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (_, idx) {
                        final mod = _validMods[idx];
                        final checked = _isSelected(mod);
                        return CheckboxListTile(
                          value: checked,
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          title: Text(
                            mod.name.isNotEmpty ? mod.name : mod.uniqueId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'v${mod.version} · ${mod.author}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                          ),
                          onChanged: (v) {
                            LauncherApi.instance.haptic();
                            setState(() {
                              final key = mod.uniqueId.toLowerCase();
                              if (v == true) {
                                _selectedIds.add(key);
                              } else {
                                _selectedIds.remove(key);
                              }
                            });
                          },
                        );
                      },
                    ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '保存中...' : '保存修改'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
