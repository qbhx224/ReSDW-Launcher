import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/main.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';

const _nexus = 'https://www.nexusmods.com/stardewvalley/mods/44436';
const _files = '$_nexus?tab=files';
const _rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');

void main() {
  test('Manifest links open Nexus Files and preserve other download pages', () {
    for (final url in [_nexus, '$_nexus/', '$_nexus?tab=description', _files]) {
      expect(ModItem.fromJson({'url': url}).downloadPageUrl, _files);
    }
    const github = 'https://github.com/example/mod/releases';
    expect(ModItem.fromJson({'url': github}).downloadPageUrl, github);
    expect(ModItem.fromJson({}).downloadPageUrl, '');
  });

  for (final width in [360.0, 960.0]) {
    testWidgets('Cached updates can be filtered and opened at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final calls = <Map>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_rpc, (call) async {
        final args = call.arguments as Map;
        calls.add(args);
        return '{"ok":true}';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_rpc, null));

      final other = ModItem.fromJson({
        'name': '普通模组',
        'folderPath': '/mods/other',
        'enabled': true,
      });
      await tester.pumpWidget(_page([_mod('2.5.0'), other]));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      final titleStyle = tester.widget<Text>(find.text('Mod 管理')).style!;
      expect(titleStyle.fontSize, 25);
      expect(titleStyle.fontWeight, FontWeight.w700);
      expect(titleStyle.letterSpacing, -0.4);
      expect(find.text('查更新'), findsNothing);
      expect(find.text('默认方案'), findsOneWidget);
      expect(find.text('发现 1 个模组有新版本'), findsOneWidget);
      expect(find.text('新版 v2.9.1 可用 · Nexus Files'), findsOneWidget);
      expect(find.text('↗ v2.9.1'), findsOneWidget);
      expect(find.text('可更新 1'), findsOneWidget);
      expect(find.text(other.name), findsOneWidget);

      await tester.tap(find.text('可更新 1'));
      await tester.pumpAndSettle();
      expect(find.text(other.name), findsNothing);
      expect(find.text('忽略'), findsNWidgets(2));

      await tester.tap(find.text('前往下载'));
      await tester.pumpAndSettle();
      final opened = calls.singleWhere((call) => call['method'] == 'openModBrowser');
      final openedPayload = jsonDecode(opened['payload'] as String) as Map<String, dynamic>;
      expect(openedPayload['url'], _files);

      await tester.tap(find.text('测试模组'));
      await tester.pumpAndSettle();
      expect(find.text('前往下载'), findsOneWidget);
      expect(find.text('发现新版 v2.9.1 · Nexus Files'), findsOneWidget);
      expect(find.text('新版 v2.9.1 可用 · Nexus Files'), findsNothing);

      await tester.pumpWidget(_page([_mod('2.10.0'), other]));
      await tester.pumpAndSettle();
      expect(find.text('发现 1 个模组有新版本'), findsNothing);
      expect(find.text('前往下载'), findsNothing);
      expect(find.text('下载页'), findsNothing);
      expect(find.text(other.name), findsOneWidget);
    });
  }

  testWidgets('The update strip advises a backup above the tested version', (
    tester,
  ) async {
    final result = ModUpdateCheckResult.fromJson({
      ..._updateResult,
      'updates': {
        'example.mod': {
          'uniqueId': 'Example.Mod',
          'latestVersion': '2.9.1',
          'url': _files,
          'source': 'nexus',
          'testedMaxVersion': '2.8.0',
          'untestedUpdate': true,
        },
      },
    });
    const warning = '新版尚未实测适配（已测至 v2.8.0），更新前建议先备份';
    await tester.pumpWidget(_page([_mod('2.5.0')], modUpdates: result));
    expect(find.text(warning), findsOneWidget);
    expect(find.text('忽略'), findsNWidgets(2));
    expect(find.text('前往下载'), findsOneWidget);

    await tester.tap(find.text('测试模组'));
    await tester.pumpAndSettle();
    expect(find.text(warning), findsOneWidget);
    expect(find.text('发现新版 v2.9.1 · Nexus Files'), findsOneWidget);
  });

  testWidgets(
    'Startup checks once, shares updates, and supports both ignore modes',
    (tester) async {
      final check = Completer<String>();
      final updateRequests = <String>[];
      final ignorePayloads = <Map>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      const events = MethodChannel('org.qbhx.resdwlauncher/events');
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(_rpc, (call) async {
        final args = call.arguments as Map;
        switch (args['method']) {
          case 'getSettings':
            return '{"onboardingCompleted":true,"language":"zh_Hans"}';
          case 'getLauncherSnapshot':
            return _snapshot();
          case 'getCachedModUpdates':
            updateRequests.add('cache');
            return 'null';
          case 'checkModUpdates':
            updateRequests.add('check');
            return check.future;
          case 'ignoreModUpdate':
            final payload = jsonDecode(args['payload'] as String) as Map;
            ignorePayloads.add(payload);
            return jsonEncode({
              ..._updateResult,
              'updates': {},
              'ignored': {
                'Example.Mod': {
                  'mode': payload['mode'],
                  'version': payload['version'] ?? '',
                },
              },
            });
          case 'ignoreModUpdatesBatch':
            final payload = jsonDecode(args['payload'] as String) as Map;
            ignorePayloads.add(payload);
            return jsonEncode({
              ..._updateResult,
              'updates': {},
              'ignored': {
                'Example.Mod': {
                  'mode': payload['mode'],
                  'version': payload['mode'] == 'version' ? '2.9.1' : '',
                },
              },
            });
          case 'unignoreModUpdate':
            ignorePayloads.add(jsonDecode(args['payload'] as String) as Map);
            return jsonEncode(_updateResult);
          default:
            return 'null';
        }
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(_rpc, null);
        messenger.setMockMethodCallHandler(events, null);
      });
      await tester.pumpWidget(const ReSdwApp());
      await tester.pumpAndSettle();
      expect(updateRequests, ['cache', 'check']);
      expect(find.text('Mod 更新'), findsNothing);

      check.complete(jsonEncode(_updateResult));
      await tester.pumpAndSettle();
      expect(find.text('Mod 更新'), findsNothing);
      expect(find.text('发现 1 个模组有新版本'), findsOneWidget);
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      expect(find.text('可更新 1'), findsOneWidget);
      expect(find.text('普通模组'), findsNothing);

      // Test banner batch ignore ("忽略这次更新")
      await tester.tap(find.text('忽略').first);
      await tester.pumpAndSettle();
      expect(find.text('忽略这次更新'), findsOneWidget);
      expect(find.text('永不提醒这些模组'), findsOneWidget);
      await tester.tap(find.text('忽略这次更新'));
      await tester.pumpAndSettle();
      expect(ignorePayloads.single, {
        'mode': 'version',
        'items': [
          {'uniqueId': 'Example.Mod', 'version': '2.9.1'},
        ],
      });
      expect(find.text('发现 1 个模组有新版本'), findsNothing);
      expect(find.text('普通模组'), findsOneWidget);

      await tester.tap(find.text('启动'));
      await tester.pumpAndSettle();
      expect(find.text('发现 1 个模组有新版本'), findsNothing);
      expect(find.text('Mod 更新'), findsNothing);
      await tester.tap(find.text('Mod'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('测试模组'));
      await tester.pumpAndSettle();
      expect(find.text('已跳过 v2.9.1 更新'), findsOneWidget);
      await tester.tap(find.text('恢复提醒'));
      await tester.pumpAndSettle();
      expect(ignorePayloads[1], {'uniqueId': 'Example.Mod'});
      expect(find.text('前往下载'), findsOneWidget);

      await tester.tap(find.text('忽略').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('忽略更新'));
      await tester.pumpAndSettle();
      expect(ignorePayloads[2], {'uniqueId': 'Example.Mod', 'mode': 'all'});
      expect(find.text('已忽略此模组更新'), findsOneWidget);
      expect(find.text('恢复提醒'), findsOneWidget);
      expect(updateRequests, ['cache', 'check']);
    },
  );

  testWidgets('A late startup result cannot bring back an ignored update', (
    tester,
  ) async {
    final check = Completer<String>();
    var cacheReads = 0;
    var ignored = false;
    final ignoredResult = jsonEncode({
      ..._updateResult,
      'updates': {},
      'ignored': {
        'example.mod': {'mode': 'all', 'version': ''},
      },
    });
    final messenger = tester.binding.defaultBinaryMessenger;
    const events = MethodChannel('org.qbhx.resdwlauncher/events');
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(_rpc, (call) async {
      switch ((call.arguments as Map)['method']) {
        case 'getSettings':
          return '{"onboardingCompleted":true,"language":"zh_Hans"}';
        case 'getLauncherSnapshot':
          return _snapshot();
        case 'getCachedModUpdates':
          cacheReads++;
          return ignored ? ignoredResult : jsonEncode(_updateResult);
        case 'checkModUpdates':
          return check.future;
        case 'ignoreModUpdate':
          ignored = true;
          return ignoredResult;
        default:
          return 'null';
      }
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_rpc, null);
      messenger.setMockMethodCallHandler(events, null);
    });

    await tester.pumpWidget(const ReSdwApp());
    await tester.pumpAndSettle();
    expect(find.text('发现 1 个模组有新版本'), findsOneWidget);
    await tester.tap(find.text('查看'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('忽略').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('忽略更新'));
    await tester.pumpAndSettle();
    expect(find.text('前往下载'), findsNothing);

    check.complete(jsonEncode(_updateResult));
    await tester.pumpAndSettle();
    expect(cacheReads, 2);
    expect(find.text('前往下载'), findsNothing);
    await tester.tap(find.text('启动'));
    await tester.pumpAndSettle();
    expect(find.text('发现 1 个模组有新版本'), findsNothing);
  });
}

const _modJson = {
  'name': '测试模组',
  'folderPath': '/mods/example',
  'uniqueId': 'Example.Mod',
  'enabled': true,
  'version': '2.5.0',
  'url': _nexus,
};

ModItem _mod(String version) =>
    ModItem.fromJson({..._modJson, 'version': version});

String _snapshot() => jsonEncode({
  'status': {'gameInstalled': true, 'gameSupported': true},
  'mods': [
    _modJson,
    {'name': '普通模组', 'folderPath': '/mods/other'},
  ],
});

final _updateResult = {
  'ok': true,
  'checkedAtMs': DateTime.now().millisecondsSinceEpoch,
  'checkedCount': 2,
  'updateCount': 1,
  'updates': {
    'example.mod': {
      'uniqueId': 'Example.Mod',
      'installedVersion': '2.5.0',
      'latestVersion': '2.9.1',
      'url': _files,
      'source': 'nexus',
    },
  },
};

Widget _page(List<ModItem> mods, {ModUpdateCheckResult? modUpdates}) => MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
    body: ModsPage(
      mods: mods,
      initialFilter: 'all',
      modUpdates: modUpdates ?? ModUpdateCheckResult.fromJson(_updateResult),
      onRefresh: () async {},
      onModsChanged: () async {},
      onToast: (_) {},
    ),
  ),
);
