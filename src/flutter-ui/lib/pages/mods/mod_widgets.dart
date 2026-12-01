part of '../mods_page.dart';

class _GlassFilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  const _GlassFilterPill({
    required this.label,
    this.icon,
    required this.selected,
    this.danger = false,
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

