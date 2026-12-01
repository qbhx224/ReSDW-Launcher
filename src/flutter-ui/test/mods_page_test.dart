import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';

void main() {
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
      const channel = MethodChannel('com.resdw.launcher/rpc');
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
  }
}
