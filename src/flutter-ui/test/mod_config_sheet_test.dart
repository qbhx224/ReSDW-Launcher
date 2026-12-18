import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/mods_page.dart';

const _rawConfig = '''
{
  // A SMAPI config comment.
  "Enabled": true,
  "Nested": {"Limit": 2,},
}
''';

const _fields = [
  {'key': 'Enabled', 'type': 'bool', 'value': true},
  {'key': 'Nested', 'type': 'json', 'value': '{"Limit":2}'},
];

Future<void> _openEditor(
  WidgetTester tester, {
  required List<String> saved,
  required List<String> errors,
  String Function(String)? parse,
}) async {
  const rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(rpc, (call) async {
    final args = call.arguments as Map;
    final request = jsonDecode(args['payload'] as String) as Map;
    switch (args['method']) {
      case 'readModConfigStructured':
        return jsonEncode({
          'ok': true,
          'content': _rawConfig,
          'fields': _fields,
        });
      case 'parseModConfigText':
        return parse!(request['content'] as String);
      case 'writeModConfig':
        saved.add(request['content'] as String);
        return '{"ok":true}';
      default:
        return 'null';
    }
  });
  addTearDown(() => messenger.setMockMethodCallHandler(rpc, null));
  await tester.pumpWidget(
    MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
        body: ModsPage(
          mods: [
            ModItem.fromJson({
              'name': 'Editor test mod',
              'folderPath': '/mods/editor',
              'enabled': true,
              'hasConfig': true,
            }),
          ],
          initialFilter: 'all',
          onRefresh: () async {},
          onModsChanged: () async {},
          onToast: errors.add,
        ),
      ),
    ),
  );
  await tester.tap(find.text('Editor test mod'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('编辑配置'));
  await tester.tap(find.text('编辑配置'));
  await tester.pumpAndSettle();
}

Finder get _rawEditor => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.byType(TextField),
);

void main() {
  testWidgets('Raw save preserves comments and trailing commas', (
    tester,
  ) async {
    final saved = <String>[];
    final messages = <String>[];
    await _openEditor(tester, saved: saved, errors: messages);
    await tester.tap(find.text('代码视图'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_rawEditor).controller!.text, _rawConfig);
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(saved, [_rawConfig]);
  });

  testWidgets(
    'Invalid raw JSON stays in code view and shows the backend error',
    (tester) async {
      final saved = <String>[];
      final errors = <String>[];
      const invalid = '{"Enabled": }';
      await _openEditor(
        tester,
        saved: saved,
        errors: errors,
        parse: (content) {
          expect(content, invalid);
          throw PlatformException(
            code: 'INVALID_FORMAT',
            message: '配置 JSON 格式有误，行 1',
          );
        },
      );
      await tester.tap(find.text('代码视图'));
      await tester.pumpAndSettle();
      await tester.enterText(_rawEditor, invalid);
      await tester.tap(find.text('常规视图'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_rawEditor).controller!.text, invalid);
      expect(errors, ['配置 JSON 格式有误，行 1']);
      expect(saved, isEmpty);
    },
  );

  testWidgets('Form changes update the raw draft and saved content', (
    tester,
  ) async {
    final saved = <String>[];
    await _openEditor(tester, saved: saved, errors: []);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('代码视图'));
    await tester.pumpAndSettle();
    final raw = tester.widget<TextField>(_rawEditor).controller!.text;
    expect(jsonDecode(raw), {
      'Enabled': false,
      'Nested': {'Limit': 2},
    });
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(saved, [raw]);
  });

  testWidgets('Re-entering form view rebuilds fields from the raw draft', (
    tester,
  ) async {
    const draft = '{"Enabled": false,}';
    await _openEditor(
      tester,
      saved: [],
      errors: [],
      parse: (content) {
        expect(content, draft);
        return jsonEncode({
          'ok': true,
          'normalized': '{"Enabled":false}',
          'fields': [
            {'key': 'Enabled', 'type': 'bool', 'value': false},
          ],
        });
      },
    );
    await tester.tap(find.text('代码视图'));
    await tester.pumpAndSettle();
    await tester.enterText(_rawEditor, draft);
    await tester.tap(find.text('常规视图'));
    await tester.pumpAndSettle();
    expect(find.text('Nested'), findsNothing);
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
  });

  testWidgets('A nested JSON error blocks saving until the field is fixed', (
    tester,
  ) async {
    final saved = <String>[];
    final errors = <String>[];
    await _openEditor(
      tester,
      saved: saved,
      errors: errors,
      parse: (content) {
        if (content == '{"Limit": }') {
          throw PlatformException(code: 'INVALID_FORMAT', message: '缺少字段值');
        }
        expect(content, '{"Limit":3,}');
        return jsonEncode({
          'ok': true,
          'normalized': '{"Limit":3}',
          'fields': [],
        });
      },
    );

    final nested = find.byType(TextFormField);
    await tester.enterText(nested, '{"Limit": }');
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(errors, ['保存失败：「Nested」缺少字段值']);
    await tester.enterText(nested, '{"Limit":3,}');
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(jsonDecode(saved.single), {
      'Enabled': true,
      'Nested': {'Limit': 3},
    });
  });
}
