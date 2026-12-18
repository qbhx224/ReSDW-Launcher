import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/system_api.dart';
import 'package:resdw_flutter_ui/main.dart';

void main() {
  testWidgets('Diagnostic card opens the installed mod on the Mods tab', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const path = '/mods/diagnostic-target';
    const rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
    const events = MethodChannel('org.qbhx.resdwlauncher/events');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(rpc, (call) async {
      if ((call.arguments as Map)['method'] == 'modDirectoryExists') {
        return '{"ok":true,"exists":true}';
      }
      if ((call.arguments as Map)['method'] == 'analyzeLog') {
        return jsonEncode({
          'issues': [
            {
              'title': '一个模组问题',
              'explanation': '从诊断卡片定位该安装。',
              'folderPath': path,
              'severity': 'error',
            },
          ],
        });
      }
      return 'null';
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(rpc, null);
      messenger.setMockMethodCallHandler(events, null);
    });

    await tester.pumpWidget(
      ReSdwApp(
        initialBootstrap: BootstrapState.fromJson({
          'settings': {'onboardingCompleted': true, 'language': 'zh_Hans'},
          'snapshot': {
            'status': {
              'gameInstalled': true,
              'gameSupported': true,
              'smapiInstalled': true,
            },
            'mods': [
              {
                'name': 'Diagnostic target',
                'folderPath': path,
                'enabled': true,
              },
            ],
          },
          'isLive': true,
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Launch tab layout');
    await tester.tap(find.text('SMAPI'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'SMAPI tab layout');
    await tester.ensureVisible(find.text('运行日志与排错'));
    await tester.tap(find.text('运行日志与排错'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Log page layout');

    await tester.tap(find.text('查看模组'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Return to Mods tab');
    expect(find.text('查看模组'), findsNothing);
    expect(find.byKey(const ValueKey(path)).hitTestable(), findsOneWidget);
  });
}
