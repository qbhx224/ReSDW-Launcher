import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';

void main() {
  test('Compatibility scan parses status, patch actions and optional fields', () {
    final scan = ModScanResult.fromJson({
      'compatVersion': '2026.12.04.1',
      'compatIncompatibleCount': 1,
      'compatNeedsAttentionCount': 2,
      'mods': [
        {
          'compat': {
            'status': 'needs_patch',
            'severity': 'warn',
            'hasIssue': true,
            'minSmapiVersion': '4.5.2.5',
            'smapiTooOld': true,
            'testedMaxVersion': '1.28.4',
            'untestedVersion': true,
            'plugins': [
              {'pluginId': 'SpaceCoreFix', 'installed': true, 'enabled': false},
            ],
          },
        },
        <String, dynamic>{},
      ],
    });
    expect(scan.compatVersion, '2026.12.04.1');
    expect(scan.compatIncompatibleCount, 1);
    expect(scan.compatNeedsAttentionCount, 2);
    final mod = scan.mods.first;
    final compat = mod.compat!;
    expect(mod.hasCompatIssue, isTrue);
    expect(mod.hasIssue, isTrue);
    expect(compat.status, 'needs_patch');
    expect(compat.severity, 'warn');
    expect(compat.minSmapiVersion, '4.5.2.5');
    expect(compat.smapiTooOld, isTrue);
    expect(compat.testedMaxVersion, '1.28.4');
    expect(compat.untestedVersion, isTrue);
    expect(compat.plugins.single.pluginId, 'SpaceCoreFix');
    expect(compat.plugins.single.installed, isTrue);
    expect(compat.plugins.single.enabled, isFalse);
    expect(scan.mods.last.compat, isNull);
  });

  testWidgets('Only active compatibility issues show a badge and can be filtered', (tester) async {
    await tester.pumpWidget(_page([
      _mod('Bigger Backpack', status: 'incompatible', severity: 'critical', issue: true),
      _mod('Disabled Mod', status: 'incompatible', enabled: false),
      _mod('Content Patcher', status: 'verified'),
    ]));

    expect(find.text('发现 1 个不兼容模组'), findsOneWidget);
    expect(find.text('高危不兼容'), findsOneWidget);
    expect(find.text('不兼容'), findsNothing);
    expect(find.text('已实测兼容'), findsNothing);
    await tester.tap(find.text('只看兼容问题'));
    await tester.pumpAndSettle();
    expect(find.text('Bigger Backpack'), findsOneWidget);
    expect(find.text('Disabled Mod'), findsNothing);
    expect(find.text('Content Patcher'), findsNothing);

    await tester.tap(find.text('显示全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Content Patcher'));
    await tester.pumpAndSettle();
    expect(find.text('手机端兼容状态'), findsOneWidget);
    expect(find.text('已实测兼容'), findsOneWidget);
  });

  testWidgets('An untested version is shown outside the issues filter', (tester) async {
    const reason = '已实测版本上限为 v1.28.4，当前安装的是 v1.29.0。';
    const suggestion = '如遇界面异常或闪退，建议先回退至已验证版本，或等待兼容性补丁更新。';
    final newer = ModItem.fromJson({
      'name': 'SpaceCore',
      'folderPath': '/mods/spacecore',
      'enabled': true,
      'version': '1.29.0',
      'compat': {
        'status': 'untested_version',
        'testedMaxVersion': '1.28.4',
        'untestedVersion': true,
        'reason': reason,
        'suggestion': suggestion,
      },
    });
    final critical = _mod('Bigger Backpack', status: 'incompatible', severity: 'critical', issue: true);
    await tester.pumpWidget(_page([newer, critical], initialFilter: 'issues'));
    expect(find.text('异常 1'), findsOneWidget);
    expect(find.text(newer.name), findsNothing);

    await tester.tap(find.text('全部 2'));
    await tester.pumpAndSettle();
    expect(find.text('新版未实测'), findsOneWidget);
    await tester.tap(find.text(newer.name));
    await tester.pumpAndSettle();
    expect(find.text('新版本尚未实测适配'), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
    expect(find.text(suggestion), findsOneWidget);
    expect(find.text('已实测兼容'), findsNothing);
  });

  for (final installed in [false, true]) {
    testWidgets('Compatibility detail can ${installed ? 'enable' : 'install'} a patch', (tester) async {
      const channel = MethodChannel('org.qbhx.resdwlauncher/rpc');
      final reply = Completer<String>();
      final calls = <Map>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if ((call.arguments as Map)['method'] == 'getCachedModUpdates') return 'null';
        calls.add(call.arguments as Map);
        return reply.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      var refreshes = 0;
      final messages = <String>[];
      final mod = _mod('Example', status: 'needs_patch', issue: true, testedMaxVersion: '1.28.4', plugins: [
        {'pluginId': 'ExampleFix', 'installed': installed, 'enabled': false},
      ]);
      await tester.pumpWidget(_page([mod],
        onModsChanged: () async { refreshes++; }, onToast: messages.add));
      await tester.tap(find.text('Example'));
      await tester.pumpAndSettle();
      expect(find.text('当前版本高于已实测版本（v1.28.4），升级后如遇异常建议先回退。'), findsOneWidget);
      final action = find.text('一键${installed ? '开启' : '安装'}：ExampleFix');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(calls.single['method'], installed ? 'enableCompatPlugin' : 'installCompatPlugin');
      expect(jsonDecode(calls.single['payload'] as String), {'pluginId': 'ExampleFix'});

      reply.complete('{"ok":true}');
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(refreshes, 1);
      expect(messages.single, contains('兼容性补丁「ExampleFix」'));
    });
  }
}

ModItem _mod(String name, {
  required String status,
  String severity = 'info',
  bool issue = false,
  bool enabled = true,
  String? testedMaxVersion,
  List<Map<String, dynamic>> plugins = const [],
}) => ModItem.fromJson({
  'name': name,
  'folderPath': '/mods/$name',
  'enabled': enabled,
  'compat': {
    'status': status,
    'severity': severity,
    'hasIssue': issue,
    'testedMaxVersion': ?testedMaxVersion,
    'untestedVersion': testedMaxVersion != null,
    'plugins': plugins,
  },
});

Widget _page(List<ModItem> mods, {
  String initialFilter = 'all',
  Future<void> Function()? onModsChanged,
  void Function(String)? onToast,
}) => MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: ModsPage(
  mods: mods,
  initialFilter: initialFilter,
  onRefresh: () async {},
  onModsChanged: onModsChanged ?? () async {},
  onToast: onToast ?? (_) {},
)));
