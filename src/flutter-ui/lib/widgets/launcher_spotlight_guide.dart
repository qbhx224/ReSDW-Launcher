import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import 'md3_components.dart';

/// Shared anchor keys across root tabs for the interactive spotlight tour.
class LauncherGuideTargets {
  final GlobalKey startHeroKey = GlobalKey(debugLabel: 'guide_start_hero');
  final GlobalKey smapiCoreKey = GlobalKey(debugLabel: 'guide_smapi_core');
  final GlobalKey smapiHubKey = GlobalKey(debugLabel: 'guide_smapi_hub');
  final GlobalKey modsActionsKey = GlobalKey(debugLabel: 'guide_mods_actions');
  final GlobalKey savesImportKey = GlobalKey(debugLabel: 'guide_saves_import');
  final GlobalKey settingsGuideKey = GlobalKey(debugLabel: 'guide_settings_guide');
}

class SpotlightStep {
  final int tabIndex;
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;
  final double borderRadius;
  final EdgeInsets padding;

  const SpotlightStep({
    required this.tabIndex,
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
    this.borderRadius = 22,
    this.padding = const EdgeInsets.all(6),
  });
}

/// Interactive cross-tab spotlight coach-mark overlay for first-time users and manual replay.
class LauncherSpotlightOverlay extends StatefulWidget {
  final LauncherGuideTargets targets;
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onPrepareModsTab;
  final VoidCallback onFinish;

  const LauncherSpotlightOverlay({
    super.key,
    required this.targets,
    required this.onSwitchTab,
    required this.onPrepareModsTab,
    required this.onFinish,
  });

  @override
  State<LauncherSpotlightOverlay> createState() => LauncherSpotlightOverlayState();
}

class LauncherSpotlightOverlayState extends State<LauncherSpotlightOverlay> {
  int _stepIndex = 0;
  int _resolveToken = 0;
  Rect? _targetRect;
  Rect? _previousRect;

  List<SpotlightStep> _steps(AppLocalizations l10n) => [
        SpotlightStep(
          tabIndex: 2,
          targetKey: widget.targets.startHeroKey,
          icon: Icons.play_arrow_rounded,
          title: l10n.guideStepStartTitle,
          description: l10n.guideStepStartDesc,
          borderRadius: 28,
          padding: const EdgeInsets.all(4),
        ),
        SpotlightStep(
          tabIndex: 3,
          targetKey: widget.targets.smapiCoreKey,
          icon: Icons.downloading_rounded,
          title: l10n.guideStepSmapiCoreTitle,
          description: l10n.guideStepSmapiCoreDesc,
          borderRadius: 26,
          padding: const EdgeInsets.all(4),
        ),
        SpotlightStep(
          tabIndex: 3,
          targetKey: widget.targets.smapiHubKey,
          icon: Icons.build_circle_outlined,
          title: l10n.guideStepSmapiToolsTitle,
          description: l10n.guideStepSmapiToolsDesc,
          borderRadius: 24,
          padding: const EdgeInsets.all(6),
        ),
        SpotlightStep(
          tabIndex: 0,
          targetKey: widget.targets.modsActionsKey,
          icon: Icons.extension_outlined,
          title: l10n.guideStepModsTitle,
          description: l10n.guideStepModsDesc,
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        ),
        SpotlightStep(
          tabIndex: 1,
          targetKey: widget.targets.savesImportKey,
          icon: Icons.archive_outlined,
          title: l10n.guideStepSavesTitle,
          description: l10n.guideStepSavesDesc,
          borderRadius: 16,
          padding: const EdgeInsets.all(6),
        ),
        SpotlightStep(
          tabIndex: 4,
          targetKey: widget.targets.settingsGuideKey,
          icon: Icons.explore_outlined,
          title: l10n.guideStepSettingsTitle,
          description: l10n.guideStepSettingsDesc,
          borderRadius: 22,
          padding: const EdgeInsets.all(4),
        ),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _activateStep(0);
    });
  }

  /// Handles system back button while the spotlight overlay is active.
  bool handleBack() {
    if (_stepIndex > 0) {
      _goTo(_stepIndex - 1);
      return true;
    }
    _finish();
    return true;
  }

  void _goTo(int next) {
    final steps = _steps(context.l10n);
    if (next < 0 || next >= steps.length) return;
    LauncherApi.instance.haptic();
    setState(() {
      _previousRect = _targetRect;
      _stepIndex = next;
    });
    _activateStep(next);
  }

  void _finish() {
    LauncherApi.instance.haptic('confirm');
    widget.onFinish();
  }

  Future<void> _activateStep(int index) async {
    final token = ++_resolveToken;
    if (!mounted) return;
    final steps = _steps(context.l10n);
    if (index < 0 || index >= steps.length) return;
    final step = steps[index];

    if (step.tabIndex == 0) {
      widget.onPrepareModsTab();
    }
    widget.onSwitchTab(step.tabIndex);

    await _waitForNextFrame();
    if (!mounted || token != _resolveToken) return;

    final ctx = step.targetKey.currentContext;
    if (ctx != null && ctx.mounted && Scrollable.maybeOf(ctx) != null) {
      final raw = _measureRect(ctx);
      if (raw != null && mounted) {
        final media = MediaQuery.of(context);
        final topSafe = media.padding.top + 88;
        final bottomSafe = media.size.height - media.padding.bottom - 96;
        final outOfView = raw.top < topSafe || raw.bottom > bottomSafe;
        if (outOfView) {
          try {
            await Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: 0.32,
            );
          } catch (_) {}
          if (!mounted || token != _resolveToken) return;
          await _waitForNextFrame();
        }
      }
    }

    if (!mounted || token != _resolveToken) return;
    final latestCtx = step.targetKey.currentContext;
    final measured = (latestCtx != null && latestCtx.mounted) ? _measureRect(latestCtx) : null;
    final inflated = measured == null
        ? null
        : Rect.fromLTRB(
            measured.left - step.padding.left,
            measured.top - step.padding.top,
            measured.right + step.padding.right,
            measured.bottom + step.padding.bottom,
          );

    if (mounted && token == _resolveToken) {
      setState(() => _targetRect = inflated);
    }
  }

  Future<void> _waitForNextFrame() {
    final c = WidgetsBinding.instance;
    return Future<void>.delayed(Duration.zero).then((_) {
      return Future<void>(() async {
        await c.endOfFrame;
      });
    });
  }

  Rect? _measureRect(BuildContext targetContext) {
    final renderObj = targetContext.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final size = renderObj.size;
    if (size.isEmpty) return null;
    final overlayBox = context.findRenderObject();
    final Offset origin;
    if (overlayBox is RenderBox && overlayBox.hasSize) {
      origin = renderObj.localToGlobal(Offset.zero, ancestor: overlayBox);
    } else {
      origin = renderObj.localToGlobal(Offset.zero);
    }
    final rect = origin & size;
    if (!rect.isFinite) return null;
    return rect;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screen = media.size;
    final isTablet = Responsive.isTablet(context);
    final steps = _steps(l10n);
    final step = steps[_stepIndex.clamp(0, steps.length - 1)];
    final isFirst = _stepIndex == 0;
    final isLast = _stepIndex == steps.length - 1;

    final safeTop = media.padding.top + 12.0;
    final safeBottom = media.padding.bottom + (isTablet ? 20.0 : 86.0);
    final horizontalMargin = isTablet ? 28.0 : 16.0;
    final maxCardWidth = math.min(420.0, screen.width - horizontalMargin * 2);

    // Clamp spotlight rect inside the screen bounds.
    final clampedTarget = _targetRect?.intersect(
      Rect.fromLTWH(4, 4, math.max(0, screen.width - 8), math.max(0, screen.height - 8)),
    );

    const double gap = 14.0;
    double? cardTop;
    double? cardBottom;
    double maxCardHeight = math.max(180.0, screen.height - safeTop - safeBottom);

    if (clampedTarget != null && !clampedTarget.isEmpty) {
      final spaceAbove = clampedTarget.top - safeTop - gap;
      final spaceBelow = (screen.height - safeBottom) - clampedTarget.bottom - gap;

      if (spaceBelow >= spaceAbove && spaceBelow >= 170) {
        cardTop = clampedTarget.bottom + gap;
        maxCardHeight = math.max(160.0, spaceBelow);
      } else if (spaceAbove >= 170) {
        cardBottom = screen.height - clampedTarget.top + gap;
        maxCardHeight = math.max(160.0, spaceAbove);
      } else {
        // Target covers most of the viewport (e.g. very large font); dock cleanly at bottom.
        cardBottom = safeBottom;
        maxCardHeight = math.max(180.0, (screen.height - safeTop - safeBottom) * 0.62);
      }
    }

    final double cardLeft;
    if (clampedTarget != null && !clampedTarget.isEmpty && isTablet) {
      final desiredLeft = clampedTarget.center.dx - maxCardWidth / 2;
      cardLeft = desiredLeft.clamp(
        horizontalMargin,
        math.max(horizontalMargin, screen.width - horizontalMargin - maxCardWidth),
      );
    } else {
      cardLeft = (screen.width - maxCardWidth) / 2;
    }

    final card = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxCardWidth,
        maxHeight: maxCardHeight,
      ),
      child: Material(
        color: cs.surfaceContainerHigh,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.45 : 0.24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: cs.primary.withValues(alpha: 0.36),
            width: 1.2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(step.icon, size: 19, color: cs.onPrimaryContainer),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        l10n.guideStepProgress(_stepIndex + 1, steps.length),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onSecondaryContainer,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      child: Text(l10n.guideSkip),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  step.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  step.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: cs.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (!isFirst)
                      OutlinedButton(
                        onPressed: () => _goTo(_stepIndex - 1),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        child: Text(l10n.guidePrevious),
                      ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: isLast ? _finish : () => _goTo(_stepIndex + 1),
                      icon: Icon(
                        isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                        size: 17,
                      ),
                      iconAlignment: IconAlignment.end,
                      label: Text(isLast ? l10n.guideFinish : l10n.guideNext),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Positioned.fill(
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        label: step.title,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Absorb taps on the dimmed backdrop so users don't accidentally dismiss or click behind.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: clampedTarget == null || clampedTarget.isEmpty
                  ? CustomPaint(
                      painter: _SpotlightBackdropPainter(
                        cutout: null,
                        radius: step.borderRadius,
                        scrimColor: Colors.black.withValues(alpha: isDark ? 0.72 : 0.60),
                        ringColor: cs.primary,
                      ),
                      child: const SizedBox.expand(),
                    )
                  : TweenAnimationBuilder<Rect?>(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      tween: RectTween(begin: _previousRect ?? clampedTarget, end: clampedTarget),
                      builder: (context, animatedRect, _) {
                        return CustomPaint(
                          painter: _SpotlightBackdropPainter(
                            cutout: animatedRect,
                            radius: step.borderRadius,
                            scrimColor: Colors.black.withValues(alpha: isDark ? 0.72 : 0.60),
                            ringColor: cs.primary,
                          ),
                          child: const SizedBox.expand(),
                        );
                      },
                    ),
            ),
            if (cardTop != null)
              Positioned(
                left: cardLeft,
                top: cardTop,
                width: maxCardWidth,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: KeyedSubtree(key: ValueKey(_stepIndex), child: card),
                ),
              )
            else if (cardBottom != null)
              Positioned(
                left: cardLeft,
                bottom: cardBottom,
                width: maxCardWidth,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: KeyedSubtree(key: ValueKey(_stepIndex), child: card),
                ),
              )
            else
              Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(horizontalMargin, safeTop, horizontalMargin, safeBottom),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: KeyedSubtree(key: ValueKey(_stepIndex), child: card),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightBackdropPainter extends CustomPainter {
  final Rect? cutout;
  final double radius;
  final Color scrimColor;
  final Color ringColor;

  const _SpotlightBackdropPainter({
    required this.cutout,
    required this.radius,
    required this.scrimColor,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final scrimPaint = Paint()..color = scrimColor;

    if (cutout == null || cutout!.isEmpty) {
      canvas.drawPath(full, scrimPaint);
      return;
    }

    final rrect = RRect.fromRectAndRadius(cutout!, Radius.circular(radius));
    final hole = Path()..addRRect(rrect);
    final combined = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(combined, scrimPaint);

    // Subtle outer glow + crisp primary ring around the spotlight cutout.
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..color = ringColor.withValues(alpha: 0.28);
    canvas.drawRRect(rrect.inflate(1.5), glowPaint);

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = ringColor.withValues(alpha: 0.92);
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightBackdropPainter oldDelegate) {
    return oldDelegate.cutout != cutout ||
        oldDelegate.radius != radius ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.ringColor != ringColor;
  }
}
