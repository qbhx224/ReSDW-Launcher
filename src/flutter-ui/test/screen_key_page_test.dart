import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/pages/screen_key_page.dart';

const _rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');

void main() {
  testWidgets('English key layouts fit a narrow phone', (tester) async {
    final rpc = _ScreenKeyRpc(buttons: [_button('manual', 0.25, 0.4)]);
    await _openScreenKeys(tester, rpc, [], const Size(360, 800), locale: const Locale('en'));
    expect(find.text('On-Screen Keys'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Key shape'), 280, scrollable: _pageScroll);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });


  testWidgets('Scanned hotkeys can be added and removed individually and as a group', (tester) async {
    final rpc = _ScreenKeyRpc(buttons: [_button('manual', 0.25, 0.4)]);
    final toasts = <String>[];
    await _openScreenKeys(tester, rpc, toasts, const Size(800, 950));

    final first = find.widgetWithText(FilterChip, '打开菜单 (K)');
    await _tapInList(tester, first);
    expect(tester.widget<FilterChip>(first).selected, isTrue);
    expect(toasts.last, '已添加「打开菜单」，可进入横屏微调位置');
    expect(rpc.buttons.map((button) => button['ModId']), contains('Example.Mod'));

    await _tapInList(tester, first);
    expect(tester.widget<FilterChip>(first).selected, isFalse);
    expect(toasts.last, '已从当前方案移除「打开菜单」');
    expect(rpc.buttons.map((button) => button['Id']), ['manual']);

    await _tapInList(tester, find.text('全部添加'));
    expect(rpc.buttons, hasLength(3));
    await _tapInList(tester, find.text('全部移除'));
    expect(rpc.buttons.map((button) => button['Id']), ['manual']);

    final startCollapsed = find.widgetWithText(SwitchListTile, '进游戏默认隐藏');
    final autoCollapse = find.widgetWithText(SwitchListTile, '按下快捷键后自动收起');
    await tester.scrollUntilVisible(startCollapsed, 280, scrollable: _pageScroll);
    expect(tester.widget<SwitchListTile>(startCollapsed).value, isTrue);
    await tester.scrollUntilVisible(autoCollapse, 280, scrollable: _pageScroll);
    expect(tester.widget<SwitchListTile>(autoCollapse).value, isTrue);
    await tester.tap(autoCollapse);
    await tester.pumpAndSettle();
    expect(rpc.config['AutoCollapseAfterPress'], isFalse);
  });

  testWidgets('Dragging the toggle pill moves and saves the whole group at the boundary', (tester) async {
    final rpc = _ScreenKeyRpc(
      buttons: [_button('one', 0.45, 0.40), _button('two', 0.65, 0.55)],
      config: {'TogglePillXRatio': 0.20, 'TogglePillYRatio': 0.20},
    );
    await _openScreenKeys(tester, rpc, [], const Size(1000, 620));

    await tester.tap(find.text('横屏调整'));
    await tester.pumpAndSettle();
    final pill = find.byKey(const ValueKey('screen-key-toggle-pill'));
    final gesture = await tester.startGesture(tester.getCenter(pill));
    await gesture.moveBy(const Offset(30, 30));
    await tester.pump();
    await gesture.moveBy(const Offset(650, 440));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(rpc.configWrites, 1);
    expect(rpc.presetWrites, 1);
    final x = rpc.config['TogglePillXRatio'] as double;
    final y = rpc.config['TogglePillYRatio'] as double;
    final one = rpc.buttons[0];
    final two = rpc.buttons[1];
    expect(two['XRatio'], closeTo(0.94, 1e-8));
    expect(two['YRatio'], closeTo(0.92, 1e-8));
    expect((one['XRatio'] as double) - x, closeTo(0.25, 1e-8));
    expect((one['YRatio'] as double) - y, closeTo(0.20, 1e-8));
    expect((two['XRatio'] as double) - x, closeTo(0.45, 1e-8));
    expect((two['YRatio'] as double) - y, closeTo(0.35, 1e-8));
  });
}

Future<void> _openScreenKeys(WidgetTester tester, _ScreenKeyRpc rpc, List<String> toasts, Size size,
    {Locale locale = const Locale('zh')}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_rpc, rpc.handle);
  addTearDown(() => messenger.setMockMethodCallHandler(_rpc, null));

  await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: ScreenKeyPage(onToast: toasts.add)));
  await tester.pumpAndSettle();
}

Future<void> _tapInList(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 280, scrollable: _pageScroll);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder get _pageScroll => find.descendant(
  of: find.byType(ListView).first,
  matching: find.byType(Scrollable),
).first;

Map<String, dynamic> _button(String id, double x, double y) => {
  'Id': id,
  'Label': id,
  'Keys': ['P'],
  'XRatio': x,
  'YRatio': y,
};

class _ScreenKeyRpc {
  Map<String, dynamic> config;
  Map<String, dynamic> preset;
  int configWrites = 0;
  int presetWrites = 0;

  _ScreenKeyRpc({required List<Map<String, dynamic>> buttons, Map<String, dynamic>? config})
    : config = {'ActivePresetId': 'sample', ...?config},
      preset = {'Id': 'sample', 'Name': '测试方案', 'Buttons': buttons};

  List<Map<String, dynamic>> get buttons =>
      (preset['Buttons'] as List).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  Future<String?> handle(MethodCall call) async {
    final arguments = call.arguments as Map;
    final payload = jsonDecode(arguments['payload'] as String) as Map<String, dynamic>;
    switch (arguments['method']) {
      case 'getScreenKeyState':
        return jsonEncode({
          'config': config,
          'presets': [preset],
          'discoveredModHotkeys': [
            {
              'modId': 'Example.Mod',
              'modName': '测试模组',
              'displayName': '打开菜单',
              'bindingKey': 'open',
              'keys': ['K'],
            },
            {
              'modId': 'Example.Mod',
              'modName': '测试模组',
              'displayName': '切换工具',
              'bindingKey': 'switch',
              'keys': ['L'],
            },
          ],
        });
      case 'saveScreenKeyConfig':
        config = Map<String, dynamic>.from(payload['config'] as Map);
        configWrites++;
        return jsonEncode(config);
      case 'saveScreenKeyPreset':
        preset = Map<String, dynamic>.from(payload['preset'] as Map);
        presetWrites++;
        return jsonEncode(preset);
      default:
        return null;
    }
  }
}
