import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/mods_api.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('org.qbhx.resdwlauncher/rpc');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('ModCompatInfo, ModScanResult and LaunchCompatCheckResult parse JSON', () {
    final scan = ModScanResult.fromJson({
      'compatVersion': '2026.12.04.1',
      'compatIncompatibleCount': 1,
      'compatNeedsAttentionCount': 2,
      'mods': [
        {
          'uniqueId': 'spacechase0.SpaceCore',
          'name': 'SpaceCore',
          'folderPath': '/mods/SpaceCore',
          'enabled': true,
          'compat': {
            'status': 'needs_patch',
            'severity': 'warn',
            'hasIssue': true,
            'title': '需要配套兼容性补丁',
            'reason': '原版 SpaceCore 需要 SpaceCoreFix',
            'suggestion': '一键安装 SpaceCoreFix',
            'minSmapiVersion': '4.5.2.5',
            'smapiTooOld': true,
            'plugins': [
              {'pluginId': 'SpaceCoreFix', 'installed': false, 'enabled': false},
              {'pluginId': '', 'installed': false, 'enabled': false},
            ],
          },
        },
      ],
    });

    expect(scan.compatVersion, '2026.12.04.1');
    expect(scan.compatIncompatibleCount, 1);
    expect(scan.compatNeedsAttentionCount, 2);
    expect(scan.mods, hasLength(1));
    final mod = scan.mods.first;
    expect(mod.hasCompatIssue, isTrue);
    expect(mod.hasIssue, isTrue);
    expect(mod.compat?.status, 'needs_patch');
    expect(mod.compat?.smapiTooOld, isTrue);
    expect(mod.compat?.plugins.map((p) => p.pluginId), ['SpaceCoreFix']);

    final launch = LaunchCompatCheckResult.fromJson({
      'hasCritical': true,
      'mods': [
        {
          'uniqueId': 'spacechase0.BiggerBackpack',
          'name': 'Bigger Backpack',
          'folderPath': '/mods/BiggerBackpack',
          'title': '存在强退风险',
          'reason': '打开背包会导致强退',
          'suggestion': '请禁用此模组',
        },
      ],
    });
    expect(launch.hasCritical, isTrue);
    expect(launch.mods.single.uniqueId, 'spacechase0.BiggerBackpack');
    expect(launch.mods.single.title, '存在强退风险');
  });

  test('ModsApi checkLaunchCompat, enableCompatPlugin and installCompatPlugin invoke RPC', () async {
    final calls = <(String, Map<String, dynamic>)>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final method = args['method'] as String;
      final rawPayload = args['payload'];
      final payload = rawPayload is String && rawPayload.isNotEmpty
          ? Map<String, dynamic>.from(jsonDecode(rawPayload) as Map)
          : (rawPayload is Map ? Map<String, dynamic>.from(rawPayload) : <String, dynamic>{});
      calls.add((method, payload));
      return switch (method) {
        'checkLaunchCompat' => jsonEncode({
          'hasCritical': true,
          'mods': [
            {
              'uniqueId': 'spacechase0.BiggerBackpack',
              'name': 'Bigger Backpack',
              'folderPath': '/mods/BiggerBackpack',
              'title': '存在强退风险',
              'reason': '打开背包强退',
              'suggestion': '请禁用',
            },
          ],
        }),
        'enableCompatPlugin' => jsonEncode({'ok': true}),
        'installCompatPlugin' => jsonEncode({'ok': true, 'name': 'SpaceCoreFix'}),
        _ => jsonEncode({'ok': true}),
      };
    });

    const api = ModsApi();
    final check = await api.checkLaunchCompat(profileId: 'p1', saveFolderName: 'Farm_123');
    expect(check.hasCritical, isTrue);
    expect(check.mods.single.name, 'Bigger Backpack');

    await api.enableCompatPlugin('SveFix');
    await api.installCompatPlugin('SpaceCoreFix');

    expect(calls[0].$1, 'checkLaunchCompat');
    expect(calls[0].$2['profileId'], 'p1');
    expect(calls[0].$2['saveFolderName'], 'Farm_123');
    expect(calls[1].$1, 'enableCompatPlugin');
    expect(calls[1].$2['pluginId'], 'SveFix');
    expect(calls[2].$1, 'installCompatPlugin');
    expect(calls[2].$2['pluginId'], 'SpaceCoreFix');
  });

  testWidgets('ModsPage renders compat banner, badges, filter and one-tap actions', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final rpcCalls = <(String, Map<String, dynamic>)>[];
    var refreshCount = 0;
    final toasts = <String>[];

    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final method = args['method'] as String;
      final rawPayload = args['payload'];
      final payload = rawPayload is String && rawPayload.isNotEmpty
          ? Map<String, dynamic>.from(jsonDecode(rawPayload) as Map)
          : (rawPayload is Map ? Map<String, dynamic>.from(rawPayload) : <String, dynamic>{});
      rpcCalls.add((method, payload));
      return switch (method) {
        'toggleMod' => jsonEncode({'ok': true}),
        'installCompatPlugin' => jsonEncode({'ok': true, 'name': 'SpaceCoreFix'}),
        'enableCompatPlugin' => jsonEncode({'ok': true}),
        _ => jsonEncode({'ok': true}),
      };
    });

    final mods = [
      ModItem.fromJson({
        'uniqueId': 'spacechase0.BiggerBackpack',
        'name': 'Bigger Backpack',
        'author': 'spacechase0',
        'version': '7.3',
        'folderPath': '/mods/BiggerBackpack',
        'enabled': true,
        'compat': {
          'status': 'incompatible',
          'severity': 'critical',
          'hasIssue': true,
          'title': '存在强退风险',
          'reason': '在手机端打开背包会导致强退。',
          'suggestion': '请禁用此模组。',
        },
      }),
      ModItem.fromJson({
        'uniqueId': 'spacechase0.SpaceCore',
        'name': 'SpaceCore',
        'author': 'spacechase0',
        'version': '1.28.4',
        'folderPath': '/mods/SpaceCore',
        'enabled': true,
        'compat': {
          'status': 'needs_patch',
          'severity': 'warn',
          'hasIssue': true,
          'title': '需要配套兼容性补丁',
          'reason': '需配合 SpaceCoreFix 使用。',
          'suggestion': '安装并启用 SpaceCoreFix。',
          'minSmapiVersion': '4.5.2.5',
          'smapiTooOld': false,
          'plugins': [
            {'pluginId': 'SpaceCoreFix', 'pluginName': '太空核心修复（SpaceCore）', 'installed': false, 'enabled': false},
          ],
        },
      }),
      ModItem.fromJson({
        'uniqueId': 'FlashShifter.SVECode',
        'name': 'SVE Code',
        'author': 'FlashShifter',
        'version': '1.15.11',
        'folderPath': '/mods/SVE',
        'enabled': true,
        'compat': {
          'status': 'needs_patch',
          'severity': 'warn',
          'hasIssue': true,
          'title': '补丁未开启',
          'reason': '请开启 SveFix。',
          'plugins': [
            {'pluginId': 'SveFix', 'pluginName': '星露谷扩展修复（SVE）', 'installed': true, 'enabled': false},
          ],
        },
      }),
      ModItem.fromJson({
        'uniqueId': 'Pathoschild.ContentPatcher',
        'name': 'Content Patcher',
        'author': 'Pathoschild',
        'version': '2.9.1',
        'folderPath': '/mods/ContentPatcher',
        'enabled': true,
        'compat': {
          'status': 'verified',
          'severity': 'info',
          'hasIssue': false,
          'reason': '已实测兼容。',
        },
      }),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ModsPage(
            mods: mods,
            initialFilter: 'all',
            onRefresh: () async {},
            onModsChanged: () async => refreshCount++,
            onToast: toasts.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Banner and list badges (verified mod has no badge on list card)
    expect(find.textContaining('发现 1 个不兼容模组、2 个模组需配兼容性补丁'), findsOneWidget);
    expect(find.text('高危不兼容'), findsOneWidget);
    expect(find.text('缺补丁'), findsOneWidget);
    expect(find.text('补丁未开'), findsOneWidget);
    expect(find.text('已实测兼容'), findsNothing);

    // Filter to compat issues only hides Content Patcher
    await tester.tap(find.text('只看兼容问题'));
    await tester.pumpAndSettle();
    expect(find.text('Content Patcher'), findsNothing);
    expect(find.text('Bigger Backpack'), findsOneWidget);

    // Expand Bigger Backpack -> tap Disable -> collapse
    await tester.tap(find.text('Bigger Backpack'));
    await tester.pumpAndSettle();
    expect(find.text('禁用此模组'), findsOneWidget);
    await tester.tap(find.text('禁用此模组'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bigger Backpack'));
    await tester.pumpAndSettle();

    // Expand SpaceCore -> tap Install SpaceCoreFix -> collapse
    await tester.tap(find.text('SpaceCore'));
    await tester.pumpAndSettle();
    final installBtn = find.text('一键安装：太空核心修复（SpaceCore）');
    expect(installBtn, findsOneWidget);
    await tester.ensureVisible(installBtn);
    await tester.pumpAndSettle();
    await tester.tap(installBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SpaceCore'));
    await tester.pumpAndSettle();

    // Expand SVE Code -> tap Enable SveFix
    await tester.tap(find.text('SVE Code'));
    await tester.pumpAndSettle();
    final enableBtn = find.text('一键开启：星露谷扩展修复（SVE）');
    expect(enableBtn, findsOneWidget);
    await tester.ensureVisible(enableBtn);
    await tester.pumpAndSettle();
    await tester.tap(enableBtn);
    await tester.pumpAndSettle();

    expect(rpcCalls.map((c) => c.$1), ['toggleMod', 'installCompatPlugin', 'enableCompatPlugin']);
    expect(rpcCalls[0].$2['enable'], false);
    expect(rpcCalls[1].$2['pluginId'], 'SpaceCoreFix');
    expect(rpcCalls[2].$2['pluginId'], 'SveFix');
    expect(refreshCount, 3);
    expect(toasts, hasLength(3));
  });
}
