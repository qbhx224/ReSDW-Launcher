import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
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

class _ModProfilesSheetState extends State<_ModProfilesSheet> with LocalizedState<_ModProfilesSheet> {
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
      widget.onToast(l10n.switchedProfile(p.displayName(l10n), res.enabledCount));
      await _reloadState();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onToast(l10n.couldNotSwitch(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createNew() async {
    String draft = '';
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.newModProfile),
        content: TextField(
          autofocus: true,
          maxLength: 24,
          textInputAction: TextInputAction.done,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: (v) => draft = v,
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          decoration: InputDecoration(
            labelText: l10n.profileName,
            hintText: l10n.profileNameHint,
            helperText: l10n.createProfileHint,
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, draft.trim()), child: Text(l10n.save)),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.profiles.createProfile(name);
      widget.onToast(l10n.savedProfile(name));
      await _reloadState();
    } catch (e) {
      widget.onToast(l10n.saveFailed(formatRpcError(e, l10n)));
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
      widget.onToast(l10n.cannotOpenFilePicker(formatRpcError(e, l10n)));
    }
  }

  Future<void> _shareProfile(ModProfile p) async {
    if (_busy) return;
    LauncherApi.instance.haptic();

    setState(() => _busy = true);
    try {
      final info = await LauncherApi.instance.profiles.getShareInfo(p.id);
      if (!mounted) return;
      final packModCount = info.modCount;
      final packSize = formatBytes(info.totalBytes, showBytes: false, kbDecimals: 0);
      final mode = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) {
          final cs = Theme.of(ctx).colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(ctx)),
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(l10n.shareProfileTitle(p.displayName(l10n)), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  l10n.shareProfileHint,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                GlassSurfaceCard(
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
                            Text(
                              l10n.bundleExport,
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.profileBundleSize(packModCount, packSize),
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
                GlassSurfaceCard(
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
                            Text(
                              l10n.profileListOnly,
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.profileListHint,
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
      if (!mounted || mode == null) return;
      Map<String, dynamic>? options;
      if (mode == 'bundle') {
        options = await showModalBottomSheet<Map<String, dynamic>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => ProfileBundleSheet(info: info),
        );
        if (!mounted || options == null) return;
        widget.onToast(l10n.packingMods(packModCount));
      }
      LauncherApi.instance.haptic('confirm');
      await LauncherApi.instance.profiles.exportAndShare(p.id, includeMods: mode == 'bundle', options: options);
    } catch (e) {
      widget.onToast(l10n.couldNotShareBackup(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showMissingModsForProfile(ModProfile p, List<String> missingIds) async {
    if (missingIds.isEmpty) return;
    LauncherApi.instance.haptic();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(ctx)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.profileMissingCount(p.displayName(l10n), missingIds.length),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.missingProfileModsHint,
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
                        await LauncherApi.instance.system.copyText(l10n.missingModList(p.displayName(l10n), lines));
                        widget.onToast(l10n.missingModsCopied);
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(l10n.copyList),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l10n.ok),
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
      widget.onToast(l10n.updatedWithEnabledMods(p.displayName(l10n)));
      await _reloadState();
    } catch (e) {
      widget.onToast(l10n.updateFailed(formatRpcError(e, l10n)));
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
      widget.onToast(l10n.deletedProfile(p.displayName(l10n)));
      await _reloadState();
    } catch (e) {
      widget.onToast(l10n.couldNotDelete(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.modProfiles(_state.profiles.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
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
                label: Text(l10n.importCodeAction, style: TextStyle(fontSize: 12.5)),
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
                label: Text(l10n.createNew, style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _state.profiles.length > 3
                ? l10n.profileScrollHint
                : l10n.profilesHint,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          if (_state.isCustomUnsaved) ...[
            GlassSurfaceCard(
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
                      l10n.temporaryProfileHint,
                      style: TextStyle(fontSize: 11.8, color: cs.onPrimaryContainer),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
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
                  borderRadius: 18,
                  padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
                  borderColor: active ? cs.primary : null,
                  borderWidth: active ? 1.8 : 1.0,
                  onTap: _busy ? null : () => _apply(p),
                  child: Row(
                    children: [
                      Icon(
                        active
                            ? Icons.check_circle_rounded
                            : p.id == 'vanilla'
                                ? Icons.spa_outlined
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
                              p.displayName(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.id == 'vanilla'
                                  ? l10n.profileVanilla(active ? l10n.currentProfileSuffix : '')
                                  : p.id == 'default'
                                      ? l10n.profileAllMods(p.enabledModIds.length, active ? l10n.currentProfileSuffix : '')
                                      : missingIds.isNotEmpty
                                          ? l10n.profileMissingMods(p.enabledModIds.length - missingIds.length, missingIds.length, active ? l10n.currentProfileSuffix : '')
                                          : l10n.profileEnabledMods(p.enabledModIds.length, active ? l10n.currentProfileSuffix : ''),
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
                          tooltip: l10n.shareProfile,
                          visualDensity: VisualDensity.compact,
                        )
                      else if (!p.builtin)
                        PopupMenuButton<String>(
                          enabled: !_busy,
                          tooltip: l10n.moreActions,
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
                                    Text(l10n.viewMissingMods(missingIds.length), style: TextStyle(color: cs.error)),
                                  ],
                                ),
                              ),
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 10),
                                  Text(l10n.editProfile),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'snapshot',
                              child: Row(
                                children: [
                                  Icon(Icons.sync_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text(l10n.useEnabledMods),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'share',
                              child: Row(
                                children: [
                                  Icon(Icons.ios_share_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text(l10n.shareProfile),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 18, color: cs.error),
                                  const SizedBox(width: 10),
                                  Text(l10n.deleteProfile, style: TextStyle(color: cs.error)),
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

class _EditModProfileSheetState extends State<_EditModProfileSheet> with LocalizedState<_EditModProfileSheet> {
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
      widget.onToast(l10n.enterAProfileName);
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
      widget.onToast(l10n.savedProfileCount(name, resultIds.length));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      widget.onToast(l10n.saveFailed(formatRpcError(e, l10n)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selectedLocalCount = _validMods.where(_isSelected).length;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, sheetBottomPadding(context)),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.editModProfile, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              maxLength: 24,
              textInputAction: TextInputAction.done,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              decoration: InputDecoration(
                labelText: l10n.profileName,
                isDense: true,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  l10n.selectedMods(selectedLocalCount, _validMods.length),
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
                  child: Text(l10n.useActive, style: TextStyle(fontSize: 12)),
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
                    selectedLocalCount == _validMods.length ? l10n.clearAll : l10n.selectAll,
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
                        l10n.noModsInstalled,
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
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? l10n.saving : l10n.saveChanges),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String profileExtrasSummary(AppLocalizations l10n, Map<String, dynamic> payload) {
  return [
    l10n.bundleSummary(
      payload['importedSaveCount'] ?? 0,
      payload['mergedPluginCount'] ?? 0,
      payload['skippedSaveCount'] ?? 0,
    ),
    if (payload['importedScreenKeyPreset'] == true)
      l10n.bundleKeysAdded
    else if (payload['hasScreenKeyPreset'] == true)
      l10n.bundleKeysSkipped,
  ].join(' ');
}

class ProfileBundleSheet extends StatefulWidget {
  const ProfileBundleSheet({super.key, required this.info});
  final ProfileBundleInfo info;

  @override
  State<ProfileBundleSheet> createState() => _ProfileBundleSheetState();
}

class _ProfileBundleSheetState extends State<ProfileBundleSheet> {
  final selected = <String>{};
  bool keys = false;
  bool plugins = false;

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final l = context.l10n;
    final total = info.totalBytes + (keys ? info.presetBytes : 0) +
        (plugins ? info.pluginBytes : 0) +
        selected.fold<int>(0, (sum, name) => sum + info.saves[name]!);
    return SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: ListView(shrinkWrap: true, children: [
          CheckboxListTile(
            value: true, onChanged: null,
            title: Text(l.bundleRequired), subtitle: Text(l.bundlePrivacy),
          ),
          ExpansionTile(
            enabled: info.saves.isNotEmpty,
            leading: const Icon(Icons.save_outlined),
            title: Text('${l.bundleSaves} (${selected.length}/${info.saves.length})'),
            children: [
              for (final entry in info.saves.entries)
                CheckboxListTile(
                  title: Text(entry.key), subtitle: Text(formatBytes(entry.value)),
                  value: selected.contains(entry.key),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      selected.add(entry.key);
                    } else {
                      selected.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
          CheckboxListTile(
            title: Text(l.bundleKeys), value: keys,
            onChanged: info.presetBytes == 0 ? null : (v) => setState(() => keys = v!),
          ),
          CheckboxListTile(
            title: Text(l.bundlePlugins(info.pluginCount)), value: plugins,
            onChanged: info.pluginCount == 0 ? null : (v) => setState(() => plugins = v!),
          ),
        ])),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: Text(l.profileBundleSize(info.modCount, formatBytes(total)))),
            FilledButton(
              onPressed: () => Navigator.pop(context, <String, dynamic>{
                'saveFolders': selected.toList(),
                'includeScreenKeyPreset': keys,
                'includePluginConfigs': plugins,
              }),
              child: Text(l.bundleExport),
            ),
          ]),
        ),
      ]),
    );
  }
}
