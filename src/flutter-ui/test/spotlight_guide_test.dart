import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/onboarding_page.dart';
import 'package:resdw_flutter_ui/widgets/launcher_spotlight_guide.dart';

void main() {
  Widget wrapApp(Widget child, {double textScale = 1.0}) {
    return MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: launcherLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: w ?? const SizedBox.shrink(),
      ),
      home: child,
    );
  }

  testWidgets('LauncherSpotlightOverlay walks all 6 steps, switches tabs, and supports back/finish', (tester) async {
    final targets = LauncherGuideTargets();
    final guideKey = GlobalKey<LauncherSpotlightOverlayState>();
    final switchedTabs = <int>[];
    var preparedMods = false;
    var finished = false;
    var currentTab = 2;

    await tester.pumpWidget(
      wrapApp(
        StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  IndexedStack(
                    index: currentTab,
                    children: [
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 40, right: 16),
                          child: SizedBox(key: targets.modsActionsKey, width: 120, height: 42),
                        ),
                      ),
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 40, right: 16),
                          child: SizedBox(key: targets.savesImportKey, width: 42, height: 42),
                        ),
                      ),
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 100),
                          child: SizedBox(key: targets.startHeroKey, width: 320, height: 180),
                        ),
                      ),
                      Column(
                        children: [
                          const SizedBox(height: 80),
                          SizedBox(key: targets.smapiCoreKey, width: 320, height: 140),
                          const SizedBox(height: 20),
                          SizedBox(key: targets.smapiHubKey, width: 320, height: 180),
                        ],
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 120),
                          child: SizedBox(key: targets.settingsGuideKey, width: 320, height: 72),
                        ),
                      ),
                    ],
                  ),
                  LauncherSpotlightOverlay(
                    key: guideKey,
                    targets: targets,
                    onSwitchTab: (idx) {
                      switchedTabs.add(idx);
                      setState(() => currentTab = idx);
                    },
                    onPrepareModsTab: () => preparedMods = true,
                    onFinish: () => finished = true,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 / 6'), findsOneWidget);
    expect(find.text('一键启动与方案切换'), findsOneWidget);
    expect(switchedTabs.last, 2);

    // Step 1 -> Step 2 (SMAPI core)
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 6'), findsOneWidget);
    expect(switchedTabs.last, 3);

    // Back button steps back to Step 1
    expect(guideKey.currentState!.handleBack(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('1 / 6'), findsOneWidget);
    expect(switchedTabs.last, 2);

    // Walk forward through all remaining steps
    for (final expected in ['2 / 6', '3 / 6', '4 / 6', '5 / 6', '6 / 6']) {
      await tester.tap(find.text('下一步'));
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
    }

    expect(preparedMods, isTrue);
    expect(switchedTabs.last, 4);

    // Finish on step 6
    await tester.tap(find.text('开始体验'));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LauncherSpotlightOverlay has no overflow at 2.0x text scale', (tester) async {
    final targets = LauncherGuideTargets();
    await tester.pumpWidget(
      wrapApp(
        Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 100),
                  child: SizedBox(key: targets.startHeroKey, width: 320, height: 220),
                ),
              ),
              LauncherSpotlightOverlay(
                targets: targets,
                onSwitchTab: (_) {},
                onPrepareModsTab: () {},
                onFinish: () {},
              ),
            ],
          ),
        ),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 / 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OnboardingPage preselects 6 recommended plugins and supports optional add-ons', (tester) async {
    List<String>? selected;
    await tester.pumpWidget(
      wrapApp(
        OnboardingPage(
          status: null,
          settings: const LauncherSettings(),
          onRefreshStatus: () async {},
          onSaveSettings: (edit) async => edit(const LauncherSettings()),
          onComplete: (ids) async => selected = ids,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Page 1 -> Page 2 (Privacy)
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    // Agree privacy -> Page 3 (Env & Appearance)
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('同意并继续'));
    await tester.pumpAndSettle();

    // Page 3 -> Page 4 (Recommended Plugins)
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('推荐兼容性补丁'), findsOneWidget);
    expect(find.text('安装并开始 (6)'), findsOneWidget);

    // Toggle an optional add-on (MobileCoopEnhancer)
    await tester.scrollUntilVisible(find.text('多人联机增强'), 120);
    await tester.tap(find.text('多人联机增强'));
    await tester.pumpAndSettle();
    expect(find.text('安装并开始 (7)'), findsOneWidget);

    await tester.tap(find.text('安装并开始 (7)'));
    await tester.pumpAndSettle();
    expect(selected, [
      'ScreenKeyOverlay',
      'MenuAutoFit',
      'MobileModUiFix',
      'TitleExitButton',
      'SmartSaveBackup',
      'HeavyModPerfFix',
      'MobileCoopEnhancer',
    ]);
    expect(tester.takeException(), isNull);
  });
}
