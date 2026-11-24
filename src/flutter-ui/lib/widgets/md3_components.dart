import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../bridge/native_bridge.dart';

/// Propagates whether the Rich Liquid Glass visual mode is active down the widget tree
/// (including pushed secondary routes).
class LiquidStyleScope extends InheritedWidget {
  final bool isLiquid;

  const LiquidStyleScope({
    super.key,
    required this.isLiquid,
    required super.child,
  });

  static bool of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LiquidStyleScope>();
    return scope?.isLiquid ?? true;
  }

  @override
  bool updateShouldNotify(LiquidStyleScope oldWidget) => isLiquid != oldWidget.isLiquid;
}

/// Soft organic luminous backdrop derived from the active MD3 / Material You ColorScheme.
/// Keeps a stable Stack tree across liquid/classic toggles so child state (e.g. Onboarding
/// step or scroll offsets) is NEVER unmounted, and caches the radial glow inside a
/// RepaintBoundary for zero per-frame gradient repaint cost at 120Hz.
class AmbientGlassBackdrop extends StatelessWidget {
  final Widget child;
  final bool? forceLiquid;

  const AmbientGlassBackdrop({
    super.key,
    required this.child,
    this.forceLiquid,
  });

  @override
  Widget build(BuildContext context) {
    final isLiquid = forceLiquid ?? LiquidStyleScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final orb1 = cs.primaryContainer.withValues(alpha: isDark ? 0.34 : 0.68);
    final orb2 = cs.tertiaryContainer.withValues(alpha: isDark ? 0.30 : 0.60);
    final orb3 = cs.secondaryContainer.withValues(alpha: isDark ? 0.24 : 0.52);

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: cs.surface),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: isLiquid ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.85, -0.78),
                          radius: 1.15,
                          colors: [orb1, orb1.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0.92, -0.10),
                          radius: 1.05,
                          colors: [orb2, orb2.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.35, 0.92),
                          radius: 1.1,
                          colors: [orb3, orb3.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// High-craft card container tuned for 120Hz Impeller performance:
/// - In `liquid` mode: renders a zero-capture crystalline glass surface (translucent tinted
///   fill + diagonal specular sheen + luminous Fresnel rim border + soft ambient shadow) that
///   composites cleanly over [AmbientGlassBackdrop] without spawning redundant full-screen GPU
///   backdrop captures per card.
/// - In `classic` mode: renders a clean Material 3 tonal surface Card.
class GlassSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool lightweight;

  const GlassSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1.0,
    this.onTap,
    this.onLongPress,
    this.lightweight = false,
  });

  @override
  Widget build(BuildContext context) {
    final isLiquid = LiquidStyleScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content = Padding(padding: padding, child: child);
    if (onTap != null || onLongPress != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadius),
          onTap: onTap,
          onLongPress: onLongPress,
          child: content,
        ),
      );
    }

    if (!isLiquid) {
      return Material(
        color: tintColor ?? cs.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: borderColor != null
              ? BorderSide(color: borderColor!, width: borderWidth)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }

    final baseFill = tintColor ??
        (isDark
            ? cs.surfaceContainerHigh.withValues(alpha: 0.56)
            : Colors.white.withValues(alpha: 0.64));
    final sheenTop = isDark
        ? Colors.white.withValues(alpha: 0.11)
        : Colors.white.withValues(alpha: 0.42);
    final sheenBottom = isDark
        ? Colors.white.withValues(alpha: 0.02)
        : Colors.white.withValues(alpha: 0.06);
    final rim = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.88));

    return Container(
      decoration: BoxDecoration(
        color: baseFill,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(sheenTop, baseFill),
            Color.alphaBlend(sheenBottom, baseFill),
          ],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: rim, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.055),
            blurRadius: lightweight ? 14 : 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

/// Minimalist 40x40 circular header action button (e.g. '+' import):
/// - In `liquid` mode: uses real Impeller [GlassButton] optics matching the bottom bar.
/// - In `classic` mode: uses a clean circular tonal surface button.
class HeaderActionButton extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final bool showBadge;

  const HeaderActionButton({
    super.key,
    required this.icon,
    this.tooltip,
    required this.onPressed,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final isLiquid = LiquidStyleScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final disabled = onPressed == null;
    final iconColor = disabled ? cs.onSurface.withValues(alpha: 0.38) : cs.onSurface;

    final Widget core = isLiquid
        ? Opacity(
            opacity: disabled ? 0.55 : 1.0,
            child: GlassButton(
              useOwnLayer: true,
              width: 40,
              height: 40,
              iconSize: 21,
              stretch: 0.18,
              icon: Icon(icon, color: iconColor),
              onTap: onPressed ?? () {},
            ),
          )
        : Material(
            color: cs.surfaceContainerHigh,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(icon, size: 21, color: iconColor),
              ),
            ),
          );

    return Tooltip(
      message: tooltip ?? '',
      child: showBadge
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                core,
                Positioned(
                  right: 1,
                  top: 1,
                  child: IgnorePointer(
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: cs.error,
                        shape: BoxShape.circle,
                        border: Border.all(color: cs.surface, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : core,
    );
  }
}

class PinnedBlurHeader extends StatelessWidget {
  final Widget child;
  final double bottomFade;
  final bool enableGpuBlur;

  const PinnedBlurHeader({
    super.key,
    required this.child,
    this.bottomFade = 16,
    this.enableGpuBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPad = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (isLiquid && enableGpuBlur)
                  const ProgressiveBlur(
                    maxSigma: 12,
                    direction: ProgressiveBlurDirection.topToBottom,
                    falloff: 1.5,
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.74, 1.0],
                      colors: [
                        cs.surface.withValues(alpha: isLiquid ? (isDark ? 0.80 : 0.82) : 0.96),
                        cs.surface.withValues(alpha: isLiquid ? (isDark ? 0.56 : 0.60) : 0.92),
                        cs.surface.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, bottomFade),
          child: child,
        ),
      ],
    );
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onRefresh;
  final Widget? trailing;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onRefresh,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        ?trailing,
        if (onRefresh != null)
          isLiquid
              ? GlassButton(
                  useOwnLayer: true,
                  width: 40,
                  height: 40,
                  iconSize: 20,
                  stretch: 0.2,
                  icon: Icon(Icons.refresh_rounded, color: cs.onSurface),
                  onTap: () {
                    NativeBridge.instance.haptic();
                    onRefresh!();
                  },
                )
              : IconButton(
                  onPressed: () {
                    NativeBridge.instance.haptic();
                    onRefresh!();
                  },
                  icon: Icon(Icons.refresh_rounded, color: cs.onSurfaceVariant),
                  tooltip: '刷新',
                ),
      ],
    );
  }
}

class StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color containerColor;
  final Color contentColor;
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.containerColor,
    required this.contentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isLiquid
        ? containerColor.withValues(alpha: isDark ? 0.44 : 0.58)
        : containerColor;

    return GlassSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      tintColor: fill,
      onTap: onTap == null
          ? null
          : () {
              NativeBridge.instance.haptic();
              onTap!();
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 21, color: contentColor),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: contentColor,
            ),
            maxLines: 1,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: contentColor.withValues(alpha: 0.8),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class LetterAvatar extends StatelessWidget {
  final String letter;
  final double size;
  final bool active;
  final bool danger;
  final bool selected;

  const LetterAvatar({
    super.key,
    required this.letter,
    this.size = 40,
    this.active = true,
    this.danger = false,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = selected
        ? cs.primary
        : danger
            ? cs.errorContainer
            : active
                ? cs.primaryContainer
                : cs.surfaceContainerHighest;
    final fg = selected
        ? cs.onPrimary
        : danger
            ? cs.onErrorContainer
            : active
                ? cs.onPrimaryContainer
                : cs.onSurfaceVariant;
    final ch = letter.isNotEmpty ? letter.substring(0, 1).toUpperCase() : '?';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size >= 38 ? 13 : 10),
      ),
      alignment: Alignment.center,
      child: selected
          ? Icon(Icons.check_rounded, color: fg, size: size * 0.54)
          : Text(
              ch,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.4,
              ),
            ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const ErrorBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLiquid = LiquidStyleScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassSurfaceCard(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      tintColor: isLiquid
          ? cs.errorContainer.withValues(alpha: isDark ? 0.50 : 0.70)
          : cs.errorContainer,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: cs.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onErrorContainer,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onErrorContainer.withValues(alpha: 0.86),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: () {
                NativeBridge.instance.haptic();
                onAction!();
              },
              style: TextButton.styleFrom(
                foregroundColor: cs.onErrorContainer,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 32),
              ),
              child: Text(actionLabel!, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 30, color: cs.primary),
          ),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class InfoLine extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;

  const InfoLine({super.key, required this.label, required this.value, this.mono = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: mono ? 11.5 : 12.5,
                fontWeight: FontWeight.w500,
                fontFamily: mono ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
