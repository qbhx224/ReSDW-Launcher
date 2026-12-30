part of '../mods_page.dart';

class _ModPageHeader extends StatelessWidget {
  final String profileName;
  final String enabledSummary;
  final int activeDownloadCount;
  final VoidCallback onProfiles;
  final VoidCallback onBrowseOnline;
  final VoidCallback onDownloads;
  final VoidCallback onImport;
  final Key? actionsKey;

  const _ModPageHeader({
    super.key,
    required this.profileName,
    required this.enabledSummary,
    this.activeDownloadCount = 0,
    required this.onProfiles,
    required this.onBrowseOnline,
    required this.onDownloads,
    required this.onImport,
    this.actionsKey,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AutoMarqueeText(context.l10n.manageMods,
                style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
              const SizedBox(height: 4),
              Tooltip(
                message: context.l10n.switchModProfile,
                child: Material(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onProfiles,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.layers_outlined, color: cs.primary, size: 14),
                          const SizedBox(width: 4),
                          Flexible(child: AutoMarqueeText(profileName,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                          Text(' · $enabledSummary', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
                          Icon(Icons.arrow_drop_down_rounded, size: 16, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          key: actionsKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            HeaderActionButton(
              icon: Icons.travel_explore_rounded,
              tooltip: context.l10n.browseModsOnline,
              onPressed: onBrowseOnline,
            ),
            const SizedBox(width: 8),
            HeaderActionButton(
              icon: Icons.download_for_offline_outlined,
              tooltip: context.l10n.modDownloadsTitle,
              showBadge: activeDownloadCount > 0,
              onPressed: onDownloads,
            ),
            const SizedBox(width: 8),
            HeaderActionButton(
              icon: Icons.add_rounded,
              tooltip: context.l10n.importModArchives,
              onPressed: onImport,
            ),
          ],
        ),
      ],
    );
  }
}

class _ModUpdatesBanner extends StatelessWidget {
  final int count;
  final int checkedAtMs;
  final VoidCallback? onIgnore;

  const _ModUpdatesBanner({required this.count, required this.checkedAtMs, required this.onIgnore});

  String _lastChecked(AppLocalizations l10n) {
    final checked = DateTime.fromMillisecondsSinceEpoch(checkedAtMs);
    final age = DateTime.now().difference(checked);
    if (age.inMinutes < 1) return l10n.justNow;
    if (age.inHours < 1) return l10n.minutesAgo(age.inMinutes);
    if (age.inDays < 1) return l10n.hoursAgo(age.inHours);
    return l10n.monthDay(checked.month, checked.day);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ResponsiveCenter(
        child: GlassSurfaceCard(
          tintColor: cs.primaryContainer,
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.system_update_alt_rounded, size: 18, color: cs.onPrimaryContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.modUpdateCount(count),
                      style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13, fontWeight: FontWeight.w700)),
                    if (checkedAtMs > 0) ...[
                      const SizedBox(height: 3),
                      Text(context.l10n.lastChecked(_lastChecked(context.l10n)),
                        style: TextStyle(color: cs.onPrimaryContainer, fontSize: 11.5)),
                    ],
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: cs.onPrimaryContainer),
                onPressed: onIgnore,
                child: Text(context.l10n.ignore, style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _compatWarningAccent(Brightness brightness) =>
    LauncherSemanticColors.forBrightness(brightness).warning;

class _ModUpdateStrip extends StatelessWidget {
  final ModUpdateInfo update;
  final bool expanded;
  final VoidCallback? onIgnore;
  final VoidCallback onOpen;

  const _ModUpdateStrip({
    required this.update,
    required this.expanded,
    required this.onIgnore,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final horizontalPadding = expanded ? EdgeInsets.zero : const EdgeInsets.only(left: 12, right: 8);
    final source = switch (update.source) {
      'nexus' => 'Nexus Files',
      'github' => 'GitHub',
      'moddrop' => 'ModDrop',
      'curseforge' => 'CurseForge',
      _ => context.l10n.website,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!expanded)
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.55)),
        Padding(
          padding: horizontalPadding,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  expanded ? context.l10n.newModVersion(update.latestVersion, source) : context.l10n.modVersionAvailable(update.latestVersion, source),
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              ),
              TextButton(
                onPressed: onIgnore,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: cs.onSurfaceVariant,
                  textStyle: const TextStyle(fontSize: 12),
                ),
                child: Text(context.l10n.ignore),
              ),
              FilledButton.tonalIcon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded, size: 14),
                iconAlignment: IconAlignment.end,
                label: Text(context.l10n.download),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  backgroundColor: cs.primaryContainer,
                  foregroundColor: cs.onPrimaryContainer,
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        if (update.testedMaxVersion case final maxVersion? when update.untestedUpdate)
          Padding(
            padding: horizontalPadding.copyWith(bottom: 8),
            child: Text(
              context.l10n.untestedUpdateWarning(maxVersion),
              style: TextStyle(fontSize: 12, color: _compatWarningAccent(theme.brightness)),
            ),
          ),
      ],
    );
  }
}

class _ModCardAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onPressed;

  const _ModCardAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: Size.zero,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: color,
        textStyle: const TextStyle(fontSize: 12),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15),
            const SizedBox(width: 4),
            Text(label),
          ],
        ),
      ),
    );
  }
}

class _GlassFilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final bool danger;
  final bool highlight;
  final VoidCallback onTap;

  const _GlassFilterPill({
    required this.label,
    this.icon,
    required this.selected,
    this.danger = false,
    this.highlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bg;
    final Color fg;
    final Color border;

    if (selected) {
      if (danger) {
        bg = cs.errorContainer;
        fg = cs.onErrorContainer;
        border = cs.error.withValues(alpha: isDark ? 0.55 : 0.42);
      } else {
        bg = cs.primaryContainer;
        fg = cs.onPrimaryContainer;
        border = cs.primary.withValues(alpha: isDark ? 0.55 : 0.42);
      }
    } else if (highlight) {
      bg = cs.primaryContainer.withValues(alpha: 0.62);
      fg = cs.onPrimaryContainer;
      border = cs.primary.withValues(alpha: 0.30);
    } else {
      bg = cs.surfaceContainerHigh;
      fg = danger ? cs.error : cs.onSurfaceVariant;
      border = cs.outlineVariant.withValues(alpha: 0.38);
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border, width: selected ? 1.2 : 0.9),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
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
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: disabled ? color.withValues(alpha: 0.4) : color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: disabled ? color.withValues(alpha: 0.4) : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModAliasDialog extends StatefulWidget {
  final String originalName;
  final String initialAlias;

  const _ModAliasDialog({
    required this.originalName,
    required this.initialAlias,
  });

  @override
  State<_ModAliasDialog> createState() => _ModAliasDialogState();
}

class _ModAliasDialogState extends State<_ModAliasDialog> with LocalizedState<_ModAliasDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialAlias);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l10n.editModAlias, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.originalName.isNotEmpty) ...[
              Text(
                l10n.originalName(widget.originalName),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 60,
              textInputAction: TextInputAction.done,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
              decoration: InputDecoration(
                labelText: l10n.customAlias,
                hintText: l10n.leaveBlankToReset,
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.initialAlias.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: Text(l10n.restoreDefault),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

