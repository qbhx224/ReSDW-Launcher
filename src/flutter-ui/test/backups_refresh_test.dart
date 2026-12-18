import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/system_api.dart';
import 'package:resdw_flutter_ui/main.dart';

void main() {
  const rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
  const events = MethodChannel('org.qbhx.resdwlauncher/events');
  const backups = [
    {'fileName': 'farm.zip', 'type': 'save', 'name': '测试农场', 'sizeBytes': 1024},
  ];
  const status = {
    'gameInstalled': true,
    'gameSupported': true,
    'gameVersion': '1.6.15.3',
    'smapiInstalled': true,
    'cloneReady': true,
  };

  for (final restore in [false, true]) {
    testWidgets(
      restore ? 'Restoring a backup refreshes only the primary snapshot' : 'Deleting a backup refreshes only its list and updates the settings cache',
      (tester) async {
        final requests = <String>[];
        final startupBackups = Completer<String>();
        var readingStartupBackups = true;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(events, (_) async => null);
        messenger.setMockMethodCallHandler(rpc, (call) async {
          final method = (call.arguments as Map)['method'] as String;
          requests.add(method);
          switch (method) {
            case 'listBackups':
              if (readingStartupBackups) {
                readingStartupBackups = false;
                return startupBackups.future;
              }
              return '[]';
            case 'deleteBackup':
              return '{"ok":true}';
            case 'restoreBackup':
              return '{"ok":true,"restoredCount":1}';
            case 'getLauncherSnapshot':
              return jsonEncode({'status': status});
            default:
              return 'null';
          }
        });
        addTearDown(() {
          messenger.setMockMethodCallHandler(rpc, null);
          messenger.setMockMethodCallHandler(events, null);
        });

        await tester.pumpWidget(
          ReSdwApp(
            initialBootstrap: BootstrapState.fromJson({
              'settings': {'onboardingCompleted': true, 'language': 'zh_Hans'},
              'snapshot': {'status': status, 'backups': backups},
              'isLive': true,
            }),
          ),
        );
        await tester.pumpAndSettle();
        expect(requests, contains('listBackups'));

        await tester.tap(find.text('设置'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('备份管理'));
        await tester.pumpAndSettle();
        expect(find.text('测试农场'), findsOneWidget);

        requests.clear();
        await tester.tap(
          restore ? find.text('恢复') : find.byIcon(Icons.delete_outline_rounded),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(restore ? '立即恢复' : '永久删除'));
        await tester.pumpAndSettle();

        expect(
          requests,
          restore
              ? ['restoreBackup', 'getLauncherSnapshot']
              : ['deleteBackup', 'listBackups'],
        );
        // An older background response must not restore the deleted row.
        startupBackups.complete(jsonEncode(backups));
        await tester.pumpAndSettle();
        if (!restore) {
          expect(find.text('还没有备份记录'), findsOneWidget);
          requests.clear();
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expect(find.textContaining('暂无备份'), findsOneWidget);
          await tester.tap(find.text('备份管理'));
          await tester.pumpAndSettle();
          expect(find.text('还没有备份记录'), findsOneWidget);
          expect(requests, isEmpty);
        }
      },
    );
  }
}
