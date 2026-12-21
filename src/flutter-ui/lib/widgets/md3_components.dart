import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';

/// Unified bottom padding for modal bottom sheets, honoring both the soft keyboard
/// inset and system navigation bar inset.
double sheetBottomPadding(BuildContext context, {double extra = 20}) {
  final insetsBottom = MediaQuery.viewInsetsOf(context).bottom;
  final navBottom = MediaQuery.paddingOf(context).bottom;
  return math.max(insetsBottom, navBottom) + extra;
}

/// Shared responsive layout helpers for Phone / Foldable / Tablet adaptation.
class Responsive {
  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;
  static bool isTablet(BuildContext context) => width(context) >= 720;
  static double hPad(BuildContext context) => isTablet(context) ? 28.0 : 20.0;
}

/// Constrains content width on large tablets while remaining full-width on phones.
class ResponsiveCenter extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = 1080,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Renders [children] in a single column on phones (<720dp) or a balanced 2-column
/// masonry row on tablets (>=720dp), allowing expandable cards to animate height cleanly.
class ResponsiveTwoColumn extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  final double columnGap;

  const ResponsiveTwoColumn({
    super.key,
    required this.children,
    this.gap = 10,
    this.columnGap = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (!Responsive.isTablet(context) || children.length <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) SizedBox(height: gap),
          ],
        ],
      );
    }

    final left = <Widget>[];
    final right = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i.isEven) {
        left.add(children[i]);
      } else {
        right.add(children[i]);
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < left.length; i++) ...[
                left[i],
                if (i < left.length - 1) SizedBox(height: gap),
              ],
            ],
          ),
        ),
        SizedBox(width: columnGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < right.length; i++) ...[
                right[i],
                if (i < right.length - 1) SizedBox(height: gap),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Clean Material 3 surface backdrop using the active ColorScheme.surface.
class AmbientGlassBackdrop extends StatelessWidget {
  final Widget child;

  const AmbientGlassBackdrop({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: child,
    );
  }
}

/// Clean Material 3 tonal surface card container.
class GlassSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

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
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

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
}

/// Minimalist 40x40 circular tonal header action button.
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
    final cs = Theme.of(context).colorScheme;
    final disabled = onPressed == null;
    final iconColor = disabled ? cs.onSurface.withValues(alpha: 0.38) : cs.onSurface;

    final Widget core = Material(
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

  const PinnedBlurHeader({
    super.key,
    required this.child,
    this.bottomFade = 16,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topPad = MediaQuery.of(context).padding.top;

    return RepaintBoundary(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.78, 1.0],
                    colors: [
                      cs.surface.withValues(alpha: 0.98),
                      cs.surface.withValues(alpha: 0.94),
                      cs.surface.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              Responsive.hPad(context),
              topPad + 14,
              Responsive.hPad(context),
              bottomFade,
            ),
            child: child,
          ),
        ],
      ),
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
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AutoMarqueeText(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                AutoMarqueeText(
                  subtitle!,
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
        if (onRefresh != null)
          IconButton(
            onPressed: () {
              LauncherApi.instance.haptic();
              onRefresh!();
            },
            icon: Icon(Icons.refresh_rounded, color: cs.onSurfaceVariant),
            tooltip: context.l10n.refresh,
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
    return GlassSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      tintColor: containerColor,
      onTap: onTap == null
          ? null
          : () {
              LauncherApi.instance.haptic();
              onTap!();
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 21, color: contentColor),
          const SizedBox(height: 12),
          AutoMarqueeText(
            value,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: contentColor,
            ),
          ),
          const SizedBox(height: 4),
          AutoMarqueeText(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: contentColor.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

const _avatarTagClosers = {
  '[': ']',
  '【': '】',
  '(': ')',
  '（': '）',
  '「': '」',
  '『': '』',
  '《': '》',
  '{': '}',
};
final _avatarDecoration = RegExp(r'^[\s\p{P}~～]+$', unicode: true);
final _avatarLowercaseAscii = RegExp(r'^[a-z]$');

String extractAvatarGlyph(String raw) {
  final original = raw.trim().characters;
  if (original.isEmpty) return '?';

  var remaining = original;
  while (remaining.isNotEmpty) {
    remaining = remaining.skipWhile(
      (glyph) => !_avatarTagClosers.containsKey(glyph) && _avatarDecoration.hasMatch(glyph),
    );
    if (remaining.isEmpty) break;

    final closer = _avatarTagClosers[remaining.first];
    if (closer == null) break;
    final endOfTag = remaining.skip(1).skipWhile((glyph) => glyph != closer);
    if (endOfTag.isEmpty) break;
    remaining = endOfTag.skip(1);
  }

  final body = remaining.skipWhile(_avatarDecoration.hasMatch);
  final effective = body.isNotEmpty
      ? body
      : original.skipWhile(_avatarDecoration.hasMatch);
  if (effective.isEmpty) return original.first.toUpperCase();

  final glyph = effective.first;
  return _avatarLowercaseAscii.hasMatch(glyph) ? glyph.toUpperCase() : glyph;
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
              extractAvatarGlyph(letter),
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
    return GlassSurfaceCard(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      tintColor: cs.errorContainer,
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
                LauncherApi.instance.haptic();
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
            child: Icon(icon, size: 30, color: cs.onPrimaryContainer),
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
            child: AutoMarqueeText(
              value,
              textAlign: TextAlign.end,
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

/// Unified section heading used across primary pages and secondary sub-pages.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.only(left: 4, bottom: 8),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Unified scaffold for all secondary sub-pages with consistent AppBar, responsive
/// horizontal margins, bottom system-bar safe area, and optional pull-to-refresh.
class SubPageScaffold extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget child;
  final double maxWidth;
  final bool scrollable;
  final Future<void> Function()? onRefresh;
  final EdgeInsetsGeometry? padding;

  const SubPageScaffold({
    super.key,
    required this.title,
    this.actions,
    required this.child,
    this.maxWidth = 860,
    this.scrollable = true,
    this.onRefresh,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = Responsive.hPad(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final effectivePadding = padding ?? EdgeInsets.fromLTRB(hPad, 8, hPad, 32 + bottomInset);

    Widget body = scrollable
        ? SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: effectivePadding,
            child: child,
          )
        : child;

    if (onRefresh != null) {
      body = RefreshIndicator(
        onRefresh: onRefresh!,
        child: body,
      );
    }

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: AutoMarqueeText(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          actions: actions,
        ),
        body: ResponsiveCenter(
          maxWidth: maxWidth,
          child: body,
        ),
      ),
    );
  }
}

/// Unified hub navigation tile used across Settings and SMAPI hub pages.
class HubNavigationTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool showBadge;
  final VoidCallback onTap;

  const HubNavigationTile({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.showBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: () {
        LauncherApi.instance.haptic();
        onTap();
      },
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoMarqueeText(
                  title,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                AutoMarqueeText(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (showBadge) ...[
            const SizedBox(width: 8),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: cs.error,
                shape: BoxShape.circle,
              ),
            ),
          ],
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 20, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

/// Unified search input with built-in tap-outside unfocus and clear button.
class LauncherSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCleared;
  final FocusNode? focusNode;

  const LauncherSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onCleared,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.search,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: cs.onSurfaceVariant),
                    tooltip: context.l10n.clearSearch,
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                      onCleared?.call();
                    },
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
          ),
        );
      },
    );
  }
}

/// Unified MD3 dropdown selector for launcher display language.
class LauncherLanguageDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const LauncherLanguageDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final options = context.l10n.languageOptions;
    final selected = options.containsKey(value) ? value : 'system';

    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.language_rounded, size: 20, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selected,
                isExpanded: true,
                borderRadius: BorderRadius.circular(16),
                dropdownColor: cs.surfaceContainerHigh,
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: cs.onSurfaceVariant),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
                items: [
                  for (final entry in options.entries)
                    DropdownMenuItem<String>(
                      value: entry.key,
                      child: AutoMarqueeText(entry.value),
                    ),
                ],
                onChanged: (next) {
                  if (next == null || next == selected) return;
                  LauncherApi.instance.haptic();
                  onChanged(next);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Single-line text that stays static when it fits and gently scrolls back and forth when wider than available space.
/// Uses a RenderProxyBox width observer so it supports intrinsic dimension queries (safe in SegmentedButton, Chip, Dialog, etc.).
class AutoMarqueeText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  const AutoMarqueeText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
  });

  @override
  State<AutoMarqueeText> createState() => _AutoMarqueeTextState();
}

class _AutoMarqueeTextState extends State<AutoMarqueeText> {
  final ScrollController _controller = ScrollController();
  Timer? _timer;
  double? _maxWidth;
  bool _overflowing = false;
  bool _isAnimating = false;
  bool _scrollingForward = true;

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AutoMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _resetScroll();
    }
  }

  void _resetScroll() {
    _timer?.cancel();
    _timer = null;
    _isAnimating = false;
    _scrollingForward = true;
    if (_controller.hasClients) {
      _controller.jumpTo(0);
    }
  }

  void _handleMaxWidth(double? next) {
    if (_maxWidth == next) return;
    _maxWidth = next;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _scheduleNext(bool overflow) {
    if (!overflow) {
      if (_overflowing) {
        _overflowing = false;
        _resetScroll();
      }
      return;
    }
    if (_overflowing && ((_timer?.isActive ?? false) || _isAnimating)) return;
    _overflowing = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1400), _tick);
  }

  Future<void> _tick() async {
    _timer = null;
    if (!mounted || !_overflowing) return;
    if (!_controller.hasClients) {
      _timer = Timer(const Duration(milliseconds: 400), _tick);
      return;
    }
    final maxExtent = _controller.position.maxScrollExtent;
    if (maxExtent <= 2) {
      _timer = Timer(const Duration(milliseconds: 800), _tick);
      return;
    }
    final target = _scrollingForward ? maxExtent : 0.0;
    final distance = (target - _controller.offset).abs();
    final durationMs = ((distance / 36.0) * 1000).round().clamp(600, 8000);
    _isAnimating = true;
    try {
      await _controller.animateTo(
        target,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.linear,
      );
    } catch (_) {
      _isAnimating = false;
      return;
    }
    _isAnimating = false;
    if (!mounted || !_overflowing) return;
    _scrollingForward = !_scrollingForward;
    _timer = Timer(Duration(milliseconds: _scrollingForward ? 1800 : 1200), _tick);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(widget.style);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final tickersEnabled = TickerMode.valuesOf(context).enabled;

    var overflow = false;
    final boundedWidth = _maxWidth;
    if (boundedWidth != null && boundedWidth.isFinite && boundedWidth > 0 && !disableAnimations && tickersEnabled) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: effectiveStyle),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      overflow = painter.width > boundedWidth + 1.5;
    }

    _scheduleNext(overflow);

    final Widget content = overflow
        ? SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Text(
              widget.text,
              maxLines: 1,
              softWrap: false,
              style: widget.style,
            ),
          )
        : Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: widget.textAlign,
            style: widget.style,
          );

    return _MeasureMaxWidth(
      onMaxWidth: _handleMaxWidth,
      child: content,
    );
  }
}

class _MeasureMaxWidth extends SingleChildRenderObjectWidget {
  final ValueChanged<double?> onMaxWidth;

  const _MeasureMaxWidth({required this.onMaxWidth, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasureMaxWidth(onMaxWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasureMaxWidth renderObject) {
    renderObject.onMaxWidth = onMaxWidth;
  }
}

class _RenderMeasureMaxWidth extends RenderProxyBox {
  ValueChanged<double?> onMaxWidth;
  double? _lastMaxWidth;

  _RenderMeasureMaxWidth(this.onMaxWidth);

  @override
  void performLayout() {
    super.performLayout();
    final bounded = constraints.hasBoundedWidth ? constraints.maxWidth : null;
    if (_lastMaxWidth != bounded) {
      _lastMaxWidth = bounded;
      onMaxWidth(bounded);
    }
  }
}
