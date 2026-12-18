part of '../screen_key_page.dart';

class _StardewHudBackdrop extends StatelessWidget {
  final bool large;
  final bool enabled;

  const _StardewHudBackdrop({required this.large, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final fs = (h * (large ? 0.034 : 0.05)).clamp(7.0, 15.0);
        const parchment = Color(0xFFE8C98D);
        const parchmentDark = Color(0xFF8A5A2B);
        final hudAlpha = large ? 0.78 : 0.7;

        Widget parchmentBox({required Widget child, double radius = 6}) => Container(
              decoration: BoxDecoration(
                color: parchment.withValues(alpha: hudAlpha),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: parchmentDark.withValues(alpha: 0.9), width: 1.4),
              ),
              child: child,
            );

        return Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [Color(0xFF22382C), Color(0xFF1A2A21)]
                      : const [Color(0xFF3E6B4B), Color(0xFF2F5238)],
                ),
              ),
            ),
            CustomPaint(painter: _GridPainter(Colors.white.withValues(alpha: 0.05))),
            Center(
              child: Text(
                enabled ? context.l10n.placeKeysInTheEmptyArea : context.l10n.onScreenKeysOff,
                style: TextStyle(fontSize: fs, color: Colors.white.withValues(alpha: 0.28)),
              ),
            ),
            // Inventory toolbar (left)
            Positioned(
              left: w * 0.012,
              top: h * 0.06,
              bottom: h * 0.06,
              width: w * 0.07,
              child: parchmentBox(
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
                        child: Column(
                          children: [
                            for (var i = 0; i < 6; i++)
                              Expanded(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: parchmentDark.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        context.l10n.inventory,
                        style: TextStyle(
                          fontSize: fs * 0.82,
                          fontWeight: FontWeight.w700,
                          color: parchmentDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Clock / date / gold box (top-right)
            Positioned(
              right: w * 0.015,
              top: h * 0.04,
              width: w * (large ? 0.2 : 0.22),
              height: h * (large ? 0.21 : 0.22),
              child: parchmentBox(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: large ? 8 : 5, vertical: large ? 4 : 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: large
                        ? [
                            Text(context.l10n.timeDateGold,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                    fontSize: fs * 0.82,
                                    fontWeight: FontWeight.w700,
                                    color: parchmentDark)),
                            Text(context.l10n.hudTimeExample,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(fontSize: fs * 0.84, color: parchmentDark)),
                            Text('715 G',
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w800, color: parchmentDark)),
                          ]
                        : [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(context.l10n.timeDate,
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: fs * 0.82,
                                      fontWeight: FontWeight.w700,
                                      color: parchmentDark)),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('715 G',
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: fs * 0.88,
                                      fontWeight: FontWeight.w800,
                                      color: parchmentDark)),
                            ),
                          ],
                  ),
                ),
              ),
            ),
            // Quest / menu buttons under the clock
            Positioned(
              right: w * 0.015,
              top: h * (large ? 0.28 : 0.30),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final label in [context.l10n.quests, context.l10n.menu])
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: SizedBox(
                        width: h * (large ? 0.13 : 0.125),
                        height: h * (large ? 0.13 : 0.125),
                        child: parchmentBox(
                          radius: 5,
                          child: Center(
                            child: Text(label,
                                style: TextStyle(
                                    fontSize: fs * 0.72,
                                    fontWeight: FontWeight.w700,
                                    color: parchmentDark)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Stamina bar (bottom-right)
            Positioned(
              right: w * 0.02,
              bottom: h * 0.05,
              width: w * 0.034,
              height: h * 0.36,
              child: parchmentBox(
                radius: 5,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Text('E',
                            style: TextStyle(
                                fontSize: fs * 0.8,
                                fontWeight: FontWeight.w800,
                                color: parchmentDark)),
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF8FD16A), Color(0xFF3F9E3D)],
                            ),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: w * 0.058,
              bottom: h * 0.05,
              child: Text(context.l10n.energy,
                  style: TextStyle(fontSize: fs * 0.8, color: Colors.white.withValues(alpha: 0.5))),
            ),
          ],
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 1; i < 10; i++) {
      final x = size.width * i / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var i = 1; i < 6; i++) {
      final y = size.height * i / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.color != color;
}

// ---------------------------------------------------------------------------
// Button visuals
// ---------------------------------------------------------------------------

class _KeyChip extends StatelessWidget {
  final Map<String, dynamic> data;
  final double size;
  final double opacity;
  final bool circle;
  final bool selected;

  const _KeyChip({
    required this.data,
    required this.size,
    required this.opacity,
    required this.circle,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = data['Enabled'] != false;
    final bg = _parseHex(data['ColorHex']?.toString(), const Color(0xFF335C81));
    return Opacity(
      opacity: enabled ? opacity : 0.3,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(size * 0.22),
          border: Border.all(
            color: selected ? Colors.amberAccent : Colors.white70,
            width: selected ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              (data['Label'] ?? '?').toString(),
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Button editor sheet
// ---------------------------------------------------------------------------

