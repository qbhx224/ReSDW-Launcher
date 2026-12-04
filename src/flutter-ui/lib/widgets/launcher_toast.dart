import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'md3_components.dart';

const Key kLauncherTopToastKey = ValueKey('launcher-top-toast');
const double kLauncherCapsuleBarHeight = 64;

/// Computes the bottom inset for the root-overlay floating toast so it stays:
/// - 12dp above the soft keyboard when open;
/// - 12dp above the system bottom safe area on tablets, dialogs, bottom sheets,
///   and pushed sub-pages;
/// - 12dp above the phone root capsule navigation bar on primary tabs.
double resolveLauncherToastBottomOffset({
  required double keyboardInset,
  required double sysBottomInset,
  required bool isTablet,
  required bool hasOverlayRoute,
  required double Function(double) adaptiveBottomMargin,
}) {
  if (keyboardInset > 0) return keyboardInset + 12;
  if (isTablet || hasOverlayRoute) return sysBottomInset + 12;
  return adaptiveBottomMargin(sysBottomInset) + kLauncherCapsuleBarHeight + 12;
}

/// Renders launcher toasts inside the root [Navigator]'s [Overlay] so they
/// always appear above dialogs, modal bottom sheets, and secondary routes.
class LauncherToastController {
  OverlayEntry? _entry;
  Timer? _timer;
  int _generation = 0;

  bool get isShowing => _entry != null;

  bool show({
    required NavigatorState? navigatorState,
    required String message,
    required double Function(double) adaptiveBottomMargin,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    final overlay = navigatorState?.overlay;
    if (overlay == null) return false;

    dismiss();
    final gen = ++_generation;
    final hasOverlayRoute = navigatorState!.canPop();

    final entry = OverlayEntry(
      builder: (overlayContext) {
        final mq = MediaQuery.of(overlayContext);
        final isTablet = Responsive.isTablet(overlayContext);
        final sysBottom = math.max(mq.padding.bottom, mq.viewPadding.bottom);
        final bottomOffset = resolveLauncherToastBottomOffset(
          keyboardInset: mq.viewInsets.bottom,
          sysBottomInset: sysBottom,
          isTablet: isTablet,
          hasOverlayRoute: hasOverlayRoute,
          adaptiveBottomMargin: adaptiveBottomMargin,
        );

        return _TopOverlayToast(
          key: ValueKey('launcher-top-toast-$gen'),
          message: message,
          isTablet: isTablet,
          bottomOffset: bottomOffset,
          onDismiss: dismiss,
        );
      },
    );

    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(duration, () {
      if (_generation == gen) dismiss();
    });
    return true;
  }

  void dismiss() {
    _timer?.cancel();
    _timer = null;
    final current = _entry;
    _entry = null;
    if (current != null && current.mounted) {
      current.remove();
    }
  }

  void dispose() {
    dismiss();
  }
}

class _TopOverlayToast extends StatelessWidget {
  final String message;
  final bool isTablet;
  final double bottomOffset;
  final VoidCallback onDismiss;

  const _TopOverlayToast({
    super.key,
    required this.message,
    required this.isTablet,
    required this.bottomOffset,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final card = Material(
      key: kLauncherTopToastKey,
      color: cs.inverseSurface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onDismiss,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Text(
            message,
            style: TextStyle(
              color: cs.onInverseSurface,
              fontSize: 13.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomOffset,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: child,
          ),
        ),
        child: isTablet
            ? Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: SizedBox(width: double.infinity, child: card),
                ),
              )
            : SizedBox(width: double.infinity, child: card),
      ),
    );
  }
}
