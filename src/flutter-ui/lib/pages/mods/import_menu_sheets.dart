part of '../mods_page.dart';

class _ImportMenuSheet extends StatelessWidget {
  final VoidCallback onInstallMod;
  final VoidCallback onImportPortraits;
  final VoidCallback onImportTranslation;
  final VoidCallback onImportOverlay;

  const _ImportMenuSheet({
    required this.onInstallMod,
    required this.onImportPortraits,
    required this.onImportTranslation,
    required this.onImportOverlay,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                l10n.importMenuTitle,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2),
              ),
            ),
            GlassSurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _ImportOptionTile(
                    icon: Icons.extension_outlined,
                    tint: cs.primaryContainer,
                    iconColor: cs.onPrimaryContainer,
                    title: l10n.importOptionModTitle,
                    subtitle: l10n.importOptionModSub,
                    onTap: onInstallMod,
                  ),
                  Divider(height: 1, indent: 64, endIndent: 16, color: cs.outlineVariant.withValues(alpha: 0.45)),
                  _ImportOptionTile(
                    icon: Icons.face_retouching_natural_rounded,
                    tint: cs.secondaryContainer,
                    iconColor: cs.onSecondaryContainer,
                    title: l10n.importOptionPortraitTitle,
                    subtitle: l10n.importOptionPortraitSub,
                    onTap: onImportPortraits,
                  ),
                  Divider(height: 1, indent: 64, endIndent: 16, color: cs.outlineVariant.withValues(alpha: 0.45)),
                  _ImportOptionTile(
                    icon: Icons.translate_rounded,
                    tint: cs.tertiaryContainer,
                    iconColor: cs.onTertiaryContainer,
                    title: l10n.importOptionTranslationTitle,
                    subtitle: l10n.importOptionTranslationSub,
                    onTap: onImportTranslation,
                  ),
                  Divider(height: 1, indent: 64, endIndent: 16, color: cs.outlineVariant.withValues(alpha: 0.45)),
                  _ImportOptionTile(
                    icon: Icons.layers_outlined,
                    tint: cs.surfaceContainerHigh,
                    iconColor: cs.onSurface,
                    title: l10n.importOptionOverlayTitle,
                    subtitle: l10n.importOptionOverlaySub,
                    onTap: onImportOverlay,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportOptionTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ImportOptionTile({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AutoMarqueeText(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _PortraitureSheet extends StatefulWidget {
  final Future<void> Function(String? packName) onPickPortraitFiles;
  final VoidCallback onOpenPortraitureDownload;
  final void Function(String msg) onToast;

  const _PortraitureSheet({
    required this.onPickPortraitFiles,
    required this.onOpenPortraitureDownload,
    required this.onToast,
  });

  @override
  State<_PortraitureSheet> createState() => _PortraitureSheetState();
}

class _PortraitureSheetState extends State<_PortraitureSheet> with LocalizedState<_PortraitureSheet> {
  final TextEditingController _packNameCtrl = TextEditingController();
  bool _loading = true;
  bool _installed = false;
  bool _enabled = true;
  List<({String name, int imageCount})> _packs = const [];

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _packNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final status = await LauncherApi.instance.mods.getPortraitureStatus();
      if (!mounted) return;
      setState(() {
        _installed = status.installed;
        _enabled = status.enabled;
        _packs = status.packs;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deletePack(String name) async {
    LauncherApi.instance.haptic();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.portraitDeleteTitle),
        content: Text(l10n.portraitDeleteConfirm(name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await LauncherApi.instance.mods.deletePortraitPack(name);
      widget.onToast(l10n.portraitDeletedToast(name));
      await _loadStatus();
    } catch (e) {
      if (mounted) widget.onToast(formatRpcError(e, l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 2, 18, sheetBottomPadding(context, extra: 18)),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.importOptionPortraitTitle,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.portraitSheetDesc,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.35),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else if (!_installed) ...[
                GlassSurfaceCard(
                  tintColor: cs.primaryContainer,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.portraitMissingTitle,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.portraitMissingBody,
                        style: TextStyle(fontSize: 12.5, color: cs.onPrimaryContainer, height: 1.4),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onOpenPortraitureDownload();
                        },
                        icon: const Icon(Icons.public_rounded, size: 18),
                        label: Text(l10n.portraitDownloadAction),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                if (!_enabled) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: cs.errorContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, size: 18, color: cs.onErrorContainer),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.portraitDisabledWarning,
                            style: TextStyle(fontSize: 12, color: cs.onErrorContainer, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _packNameCtrl,
                  textInputAction: TextInputAction.done,
                  onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    labelText: l10n.portraitPackNameLabel,
                    hintText: l10n.portraitPackNameHint,
                    isDense: true,
                    filled: true,
                    fillColor: cs.surfaceContainerHigh,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    final name = _packNameCtrl.text.trim();
                    Navigator.pop(context);
                    widget.onPickPortraitFiles(name.isEmpty ? null : name);
                  },
                  icon: const Icon(Icons.add_photo_alternate_outlined, size: 19),
                  label: Text(l10n.portraitPickFilesAction),
                ),
                if (_packs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  SectionHeader(title: l10n.portraitInstalledPacks(_packs.length)),
                  GlassSurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (int i = 0; i < _packs.length; i++) ...[
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.folder_outlined, size: 20, color: cs.primary),
                            title: AutoMarqueeText(
                              _packs[i].name,
                              style: const TextStyle(fontSize: 13.8, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              l10n.portraitImageCount(_packs[i].imageCount),
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline_rounded, size: 19, color: cs.error),
                              tooltip: l10n.delete,
                              onPressed: () => _deletePack(_packs[i].name),
                            ),
                          ),
                          if (i < _packs.length - 1)
                            Divider(height: 1, indent: 52, endIndent: 16, color: cs.outlineVariant.withValues(alpha: 0.45)),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetModPickerSheet extends StatefulWidget {
  final List<ModItem> mods;
  final String Function(ModItem) displayName;

  const _TargetModPickerSheet({required this.mods, required this.displayName});

  @override
  State<_TargetModPickerSheet> createState() => _TargetModPickerSheetState();
}

class _TargetModPickerSheetState extends State<_TargetModPickerSheet> with LocalizedState<_TargetModPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final candidates = widget.mods.where((m) {
      if (m.broken || m.uniqueId.trim().isEmpty) return false;
      if (q.isEmpty) return true;
      return widget.displayName(m).toLowerCase().contains(q) ||
          m.name.toLowerCase().contains(q) ||
          m.uniqueId.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollCtrl) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: sheetBottomPadding(context, extra: 8)),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.pickOverlayTargetTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      LauncherSearchField(
                        controller: _searchCtrl,
                        hintText: l10n.modSearchHint,
                        onChanged: (v) => setState(() => _query = v),
                        onCleared: () => setState(() => _query = ''),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: candidates.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              l10n.noMatchingMods,
                              style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          itemCount: candidates.length,
                          itemBuilder: (_, i) {
                            final mod = candidates[i];
                            return ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              title: AutoMarqueeText(
                                widget.displayName(mod),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                              subtitle: AutoMarqueeText(
                                mod.uniqueId,
                                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                              ),
                              trailing: Icon(Icons.chevron_right_rounded, size: 19, color: cs.onSurfaceVariant),
                              onTap: () => Navigator.pop(context, mod),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
