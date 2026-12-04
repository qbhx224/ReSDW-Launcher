import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';
import 'package:resdw_flutter_ui/widgets/md3_components.dart';

void main() {
  test('extractAvatarGlyph skips tags and preserves full graphemes', () {
    const cases = {
      '[AT] 华丽的铁栅栏': '华',
      '[CP][JA] Stardew Valley Expanded': 'S',
      '【汉化】通用模组配置菜单': '通',
      '（测试） - _hello': 'H',
      '(one)「two」『three』《four》{five} garden': 'G',
      '[AT]': 'A',
      '【测试】': '测',
      '🌸星露谷美化': '🌸',
      '… [CP] -- 👩‍🌾 Farm': '👩‍🌾',
      '[FS] #️⃣ Style': '#️⃣',
      '~?!': '~',
      '   ': '?',
    };
    for (final entry in cases.entries) {
      expect(extractAvatarGlyph(entry.key), entry.value, reason: entry.key);
    }
  });

  test('formatContentPackBadge prefers the framework ID then the name tag', () {
    for (final (framework, name, badge) in <(String?, String, String)>[
      ('PeacefulEnd.AlternativeTextures', '[CP] 华丽的铁栅栏', 'AT 内容包'),
      ('pathoschild.contentpatcher', '通用内容包', 'CP 内容包'),
      (null, '[FS] 服装包', 'FS 内容包'),
      ('Some.Unknown.Framework', '普通包', '内容包'),
      ('spacechase0.CustomNPCExclusions', ' [cNe] 活动包', 'CNE 内容包'),
    ]) {
      final mod = ModItem.fromJson({'name': name, 'contentPackFor': framework});
      expect(formatContentPackBadge(mod), badge, reason: name);
    }
  });

  test('ModItem trims framework IDs and accepts missing or blank IDs', () {
    expect(
      ModItem.fromJson({'contentPackFor': ' PeacefulEnd.FashionSense '})
          .contentPackFor,
      'PeacefulEnd.FashionSense',
    );
    expect(ModItem.fromJson({'contentPackFor': '  '}).contentPackFor, isNull);
    expect(ModItem.fromJson({}).contentPackFor, isNull);
  });

  testWidgets('Content pack cards show the glyph and framework badge', (
    tester,
  ) async {
    const name = '[AT] 华丽的铁栅栏';
    const path = '/mods/railings';
    const ordinaryName = '普通模组';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ModsPage(
            mods: [
              ModItem.fromJson({
                'name': name,
                'folderPath': path,
                'enabled': true,
                'isContentPack': true,
                'contentPackFor': 'PeacefulEnd.AlternativeTextures',
              }),
              ModItem.fromJson({
                'name': ordinaryName,
                'folderPath': '/mods/ordinary',
                'enabled': true,
              }),
            ],
            initialFilter: 'enabled',
            onRefresh: () async {},
            onModsChanged: () async {},
            onToast: (_) {},
          ),
        ),
      ),
    );

    final avatar = find.descendant(
      of: find.byKey(const ValueKey(path)),
      matching: find.byType(LetterAvatar),
    );
    expect(find.descendant(of: avatar, matching: find.text('华')), findsOneWidget);
    expect(find.descendant(of: avatar, matching: find.text('[')), findsNothing);
    expect(find.text(name), findsOneWidget);
    expect(find.text('AT 内容包'), findsOneWidget);
    expect(find.text(ordinaryName), findsOneWidget);

    final filter = find.text('内容包 1');
    expect(filter, findsOneWidget);
    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(find.text(ordinaryName), findsNothing);
  });

  for (final width in [400.0, 960.0]) {
    testWidgets('Lazy mod rows, debounced search and batch toggle at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final mods = List.generate(201, (i) {
        final name = 'Mod ${i.toString().padLeft(3, '0')}';
        return ModItem.fromJson({'name': name, 'folderPath': '/mods/$name', 'enabled': true});
      });
      final calls = <MethodCall>[];
      const channel = MethodChannel('org.qbhx.resdwlauncher/rpc');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return '{"ok":true,"count":2}';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      var lightweightRefreshes = 0;
      var fullRefreshes = 0;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: ModsPage(
        mods: mods,
        initialFilter: 'all',
        onModsChanged: () async { lightweightRefreshes++; },
        onRefresh: () async { fullRefreshes++; },
        onToast: (_) {},
      ))));

      Finder card(int index) => find.byKey(ValueKey(mods[index].folderPath));
      expect(card(200), findsNothing);
      final first = tester.getTopLeft(card(0));
      final second = tester.getTopLeft(card(1));
      expect(second.dy == first.dy, width >= 720);

      await tester.enterText(find.byType(TextField), 'Mod 200');
      await tester.pump(const Duration(milliseconds: 119));
      expect(card(0), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(card(200), findsOneWidget);
      expect(card(0), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(card(0), findsOneWidget);
      expect(card(200), findsNothing);

      await tester.longPress(find.text('Mod 000'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mod 001'));
      await tester.pump();
      await tester.tap(find.text('禁用'));
      await tester.pumpAndSettle();
      final args = calls.single.arguments as Map;
      expect(args['method'], 'toggleMods');
      expect(jsonDecode(args['payload'] as String), {
        'folderPaths': [mods[0].folderPath, mods[1].folderPath],
        'enable': false,
      });
      expect(lightweightRefreshes, 1);
      expect(fullRefreshes, 0);
    });

    testWidgets('Reveal a filtered, offscreen folder and clear its highlight at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final mods = List.generate(201, (i) => ModItem.fromJson({
        'name': 'Mod ${i.toString().padLeft(3, '0')}',
        'folderPath': '/mods/$i',
        'enabled': i != 0,
        'hasConfig': i == 0,
        'isContentPack': i == 0,
      }));
      final key = GlobalKey<ModsPageState>();
      final messages = <String>[];
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: ModsPage(
        key: key,
        mods: mods,
        initialFilter: 'disabled',
        onRefresh: () async {},
        onModsChanged: () async {},
        onToast: messages.add,
      ))));
      await tester.enterText(find.byType(TextField), 'Mod 000');
      await tester.pump(const Duration(milliseconds: 120));
      for (final label in ['可调配置 1', '内容包 1']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }
      final path = mods[199].folderPath;
      final card = find.byKey(ValueKey(path));
      expect(card, findsNothing);

      final reveal = key.currentState!.revealMod(path);
      final highlight = find.byKey(ValueKey('mod-highlight:$path'));
      for (var frame = 0; frame < 36 && highlight.evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(messages, isEmpty);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
      expect(find.text('全部 201'), findsOneWidget);
      expect(find.text('已开 200'), findsOneWidget);
      expect(card.hitTestable(), findsOneWidget);
      expect(highlight, findsOneWidget);
      await reveal;
      await tester.pump(const Duration(milliseconds: 300));
      final decoration = tester.widget<DecoratedBox>(highlight).decoration as BoxDecoration;
      expect(decoration.color!.a, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump();
      expect(highlight, findsNothing);
      expect(card.hitTestable(), findsOneWidget);

      await key.currentState!.revealMod('/mods/deleted');
      expect(messages, ['该模组已不在当前列表中']);
    });
  }

  testWidgets('All status counts match the displayed mods, including broken enabled mods', (tester) async {
    final mods = [
      for (final (name, enabled, broken) in [
        ('Broken enabled', true, true),
        ('Healthy enabled', true, false),
        ('Broken disabled', false, true),
        ('Healthy disabled', false, false),
      ])
        ModItem.fromJson({'name': name, 'folderPath': '/mods/$name', 'enabled': enabled, 'broken': broken}),
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ModsPage(
      mods: mods,
      initialFilter: 'enabled',
      onRefresh: () async {},
      onModsChanged: () async {},
      onToast: (_) {},
    ))));

    Future<void> check(String label, List<int> visible) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      for (var i = 0; i < mods.length; i++) {
        expect(find.byKey(ValueKey(mods[i].folderPath)), visible.contains(i) ? findsOneWidget : findsNothing);
      }
    }

    await check('全部 4', [0, 1, 2, 3]);
    await check('已开 2', [0, 1]);
    await check('已关 2', [2, 3]);
    await check('异常 2', [0, 2]);
    await tester.enterText(find.byType(TextField), 'Broken');
    await tester.pump(const Duration(milliseconds: 120));
    await check('全部 2', [0, 2]);
    await check('已开 1', [0]);
    await check('已关 1', [2]);
    await check('异常 2', [0, 2]);
  });
}
