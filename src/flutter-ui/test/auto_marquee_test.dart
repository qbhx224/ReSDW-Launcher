import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/widgets/md3_components.dart';

void main() {
  testWidgets('AutoMarqueeText stays static when text fits', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: AutoMarqueeText('Short', style: TextStyle(fontSize: 14)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.text('Short'), findsOneWidget);
  });

  testWidgets('AutoMarqueeText auto-scrolls when text overflows', (tester) async {
    const longText = 'Very Long Stardew Valley Mod Name That Definitely Overflows Narrow Width';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 140,
            child: AutoMarqueeText(longText, style: TextStyle(fontSize: 14)),
          ),
        ),
      ),
    );
    // Frame 1 measures maxWidth and schedules post-frame rebuild; frame 2 mounts SingleChildScrollView.
    await tester.pump();
    await tester.pump();

    final scrollViewFinder = find.byType(SingleChildScrollView);
    expect(scrollViewFinder, findsOneWidget);
    final controller = tester.widget<SingleChildScrollView>(scrollViewFinder).controller!;
    expect(controller.offset, 0);

    // Wait past initial 1400ms pause and part of the scroll animation.
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.offset, greaterThan(0));
  });

  testWidgets('AutoMarqueeText works inside SegmentedButton without intrinsic error', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 240,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: AutoMarqueeText('Installed Plugins (20)')),
                ButtonSegment(value: 1, label: AutoMarqueeText('Online Download Center')),
              ],
              selected: const {0},
              onSelectionChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Installed Plugins (20)'), findsOneWidget);
    expect(find.text('Online Download Center'), findsOneWidget);
  });
}
