part of '../mods_page.dart';

class _ModPageHeader extends StatelessWidget {
  final String profileName;
  final String enabledSummary;
  final VoidCallback onProfiles;
  final VoidCallback onImport;

  const _ModPageHeader({
    super.key,
    required this.profileName,
    required this.enabledSummary,
    required this.onProfiles,
    required this.onImport,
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
              const Text('Mod 管理', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
              const SizedBox(height: 4),
              Tooltip(
                message: '切换模组方案',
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
                          Flexible(child: Text(profileName, maxLines: 1, overflow: TextOverflow.ellipsis,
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
        HeaderActionButton(
          icon: Icons.add_rounded,
          tooltip: '导入 Mod 压缩包',
          onPressed: onImport,
        ),
      ],
    );
  }
}

class _ModUpdatesBanner extends StatelessWidget {
  final int count;
  final int checkedAtMs;
  final bool filtering;
  final VoidCallback onToggleFilter;

  const _ModUpdatesBanner({required this.count, required this.checkedAtMs,
    required this.filtering, required this.onToggleFilter});

  String get _lastChecked {
    final checked = DateTime.fromMillisecondsSinceEpoch(checkedAtMs);
    final age = DateTime.now().difference(checked);
    if (age.inMinutes < 1) return '刚刚';
    if (age.inHours < 1) return '${age.inMinutes} 分钟前';
    if (age.inDays < 1) return '${age.inHours} 小时前';
    return '${checked.month}月${checked.day}日';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ResponsiveCenter(
        child: GlassSurfaceCard(
          tintColor: cs.primaryContainer,
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.system_update_alt_rounded, size: 18, color: cs.onPrimaryContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('发现 $count 个模组有新版本',
                      style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13, fontWeight: FontWeight.w700)),
                    if (checkedAtMs > 0) ...[
                      const SizedBox(height: 3),
                      Text('上次检查 $_lastChecked',
                        style: TextStyle(color: cs.onPrimaryContainer, fontSize: 11.5)),
                    ],
                  ],
                ),
              ),
              TextButton(onPressed: onToggleFilter, child: Text(filtering ? '显示全部' : '只看可更新')),
            ],
          ),
        ),
      ),
    );
  }
}

Color _compatWarningAccent(Brightness brightness) =>
    brightness == Brightness.dark ? const Color(0xffffd18a) : const Color(0xff9c5700);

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
      _ => '官网',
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
                  expanded ? '发现新版 v${update.latestVersion} · $source' : '新版 v${update.latestVersion} 可用 · $source',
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
                child: const Text('忽略'),
              ),
              FilledButton.tonalIcon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded, size: 14),
                iconAlignment: IconAlignment.end,
                label: const Text('前往下载'),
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
              '新版尚未实测适配（已测至 v$maxVersion），更新前建议先备份',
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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

class _ModAliasDialogState extends State<_ModAliasDialog> {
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
      title: const Text('修改 Mod 别名', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.originalName.isNotEmpty) ...[
              Text(
                '原名称：${widget.originalName}',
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
              onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
              decoration: InputDecoration(
                labelText: '自定义别名',
                hintText: '如：自动化、美化家具（留空恢复默认）',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
            child: const Text('恢复默认'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

