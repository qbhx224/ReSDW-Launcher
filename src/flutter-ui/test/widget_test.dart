import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/main.dart';
import 'package:resdw_flutter_ui/pages/start_page.dart';
import 'package:resdw_flutter_ui/theme/palettes.dart';

void main() {
  test('MD3 palettes resolve light and dark themes cleanly', () {
    final light = resolveColorScheme(theme: 'md3', brightness: Brightness.light);
    final dark = resolveColorScheme(theme: 'bay', brightness: Brightness.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
  });

  for (final slowSnapshot in [false, true]) {
    testWidgets(
      slowSnapshot
          ? 'Slow startup shows a loader until the original snapshot arrives'
          : 'Startup renders the dashboard with the first complete snapshot',
      (tester) async {
        final snapshot = Completer<String>();
        final requests = <String>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          const MethodChannel('org.qbhx.resdwlauncher/events'),
          (_) async => null,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('org.qbhx.resdwlauncher/rpc'),
          (call) async {
            final method = (call.arguments as Map)['method'] as String;
            requests.add(method);
            switch (method) {
              case 'getLauncherSnapshot':
                return snapshot.future;
              case 'getSettings':
                return '{"onboardingCompleted":true,"language":"zh_Hans"}';
              case 'listBackups':
                return '[]';
              default:
                return 'null';
            }
          },
        );

        await tester.pumpWidget(const ReSdwApp());
        await tester.pump(Duration(milliseconds: slowSnapshot ? 650 : 100));
        await tester.pump();

        expect(find.byType(LauncherShell),
            slowSnapshot ? findsOneWidget : findsNothing);
        expect(find.byType(StartPage), findsNothing);
        expect(find.text('未安装'), findsNothing);
        if (!slowSnapshot) expect(requests, isNot(contains('listBackups')));

        snapshot.complete(jsonEncode({
          'status': {
            'gameInstalled': true,
            'gameSupported': true,
            'gameVersion': '1.6.15.3',
            'smapiInstalled': true,
            'smapiVersion': '4.5.2.1',
            'cloneReady': true,
            'totalModCount': 8,
            'enabledModCount': 7,
            'saveCount': 2,
          },
        }));
        await tester.pumpAndSettle();

        final home = tester.widget<StartPage>(find.byType(StartPage));
        expect(home.status!.gameVersion, '1.6.15.3');
        expect(home.status!.smapiVersion, '4.5.2.1');
        expect(home.status!.enabledModCount, 7);
        expect(home.status!.saveCount, 2);
        final launchButton = find.ancestor(
          of: find.text('开始游戏'),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        );
        expect(tester.widget<FilledButton>(launchButton).onPressed, isNotNull);
        expect(
            requests.where((method) => method == 'getLauncherSnapshot'), hasLength(1));
        expect(requests, containsAll(['listBackups', 'getDiagnostics']));
        final loc = MaterialLocalizations.of(tester.element(find.byType(StartPage)));
        expect(loc.copyButtonLabel, '复制');
        expect(loc.cutButtonLabel, '剪切');
        expect(loc.pasteButtonLabel, '粘贴');
        expect(loc.selectAllButtonLabel, '全选');
      },
    );
  }
}
