import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/system_api.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/main.dart';
import 'package:resdw_flutter_ui/models/models.dart';

Map<String, String> _catalog(String locale) {
  final json = jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map;
  expect(json['@@locale'], locale);
  return {
    for (final key in json.keys.cast<String>())
      if (!key.startsWith('@')) key: json[key] as String,
  };
}

// Match ICU arguments, including plural selectors, but not their branch text.
Set<String> _arguments(String message) =>
    RegExp(r'(?<!\bone)(?<!\bother)\{([a-zA-Z_]\w*)\s*[,}]').allMatches(message).map((m) => m[1]!).toSet();

Future<List<Map<String, dynamic>>> _pumpApp(
  WidgetTester tester,
  String language, {
  bool onboarded = true,
  Future<String> Function(String method)? onRpc,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final snapshot = {
    'status': {
      'gameInstalled': true,
      'gameSupported': true,
      'gameVersion': '1.6.15.3',
      'smapiInstalled': true,
      'smapiVersion': '4.5.2.10',
      'cloneReady': true,
    },
    'mods': [
      {'name': 'Content Patcher', 'folderPath': '/mods/cp', 'enabled': true},
    ],
    'saves': [
      {'folderName': 'River_1234', 'farmName': 'River', 'season': 'spring', 'year': 1, 'day': 3},
    ],
  };
  final writes = <Map<String, dynamic>>[];
  const rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
  const events = MethodChannel('org.qbhx.resdwlauncher/events');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(events, (_) async => null);
  messenger.setMockMethodCallHandler(rpc, (call) async {
    final args = call.arguments as Map;
    if (args['method'] == 'saveSettings') {
      writes.add(jsonDecode(args['payload'] as String) as Map<String, dynamic>);
    }
    if (onRpc != null) return onRpc(args['method'] as String);
    if (args['method'] == 'getLauncherSnapshot') return jsonEncode(snapshot);
    return 'null';
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(rpc, null);
    messenger.setMockMethodCallHandler(events, null);
  });
  await tester.pumpWidget(
    ReSdwApp(
      initialBootstrap: BootstrapState.fromJson({
        'settings': {'onboardingCompleted': onboarded, 'language': language, 'theme': 'lava'},
        'snapshot': snapshot,
        'isLive': true,
      }),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return writes;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).hitTestable().last);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: label);
}

void main() {
  const hans = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
  const hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
  const en = Locale('en');

  test('All catalogs have matching messages and ICU arguments', () {
    final template = _catalog('zh');
    expect(template, isNotEmpty);
    for (final locale in ['zh', 'zh_Hant', 'en']) {
      final messages = _catalog(locale);
      expect(messages.keys.toSet(), template.keys.toSet(), reason: locale);
      for (final entry in messages.entries) {
        final key = entry.key;
        expect(entry.value.trim(), isNotEmpty, reason: '$locale $key');
        expect(_arguments(entry.value), _arguments(template[key]!), reason: '$locale $key');
      }
    }
  });

  test('English count forms and built-in labels use the selected locale', () {
    final strings = lookupAppLocalizations(en);
    expect(strings.modUpdateCount(1), '1 mod update');
    expect(strings.modUpdateCount(2), '2 mod updates');
    for (final (locale, patches, smart, vanilla) in [
      (hans, '兼容性补丁', '智能存档', '原版游戏'),
      (hant, '相容性補丁', '智慧存檔', '原版遊戲'),
      (en, 'Compatibility Plugins', 'Smart Save', 'Vanilla Game'),
    ]) {
      final labels = lookupAppLocalizations(locale);
      expect(labels.patchName('SDWModFixes', 'legacy'), patches);
      expect(labels.patchName('SmartSaveBackup', 'legacy'), smart);
      expect(labels.patchName('LookupAnything', 'legacy'), 'LookupAnything');
      expect(labels.vanillaGame, vanilla);
      expect(labels.patchName('thirdParty', 'Author name'), 'Author name');
    }
  });

  test('Missing and invalid language preferences follow the system', () {
    expect(LauncherSettings.fromJson({}).language, 'system');
    for (final raw in [null, 12, false, 'fr', 'zh_TW', '']) {
      expect(LauncherSettings.fromJson({'language': raw}).language, 'system');
    }
    for (final language in ['system', 'en', 'zh_Hans', 'zh_Hant']) {
      final settings = const LauncherSettings().copyWith(language: language);
      expect(LauncherSettings.fromJson(settings.toJson()).copyWith(theme: 'lava').language, language);
      expect(settings.copyWith(language: 'invalid').language, 'system');
    }
  });

  test('Explicit settings override script, region and platform fallback', () {
    final cases = <Locale?, Locale>{
      Locale('zh', 'CN'): hans,
      Locale('zh'): hans,
      Locale('zh', 'SG'): hans,
      Locale('zh', 'TW'): hant,
      Locale('zh', 'HK'): hant,
      Locale('zh', 'MO'): hant,
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'HK'): hans,
      hant: hant,
      hans: hans,
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'CN'): hant,
      Locale('en', 'US'): en,
      Locale('ja', 'JP'): en,
      null: en,
    };
    cases.forEach((platform, expected) {
      expect(resolveLauncherLocale('system', platform), expected);
      expect(resolveLauncherLocale('zh_Hans', platform), hans);
      expect(resolveLauncherLocale('zh_Hant', platform), hant);
      expect(resolveLauncherLocale('en', platform), en);
    });
  });

  for (final (language, tabs, headings, forbiddenTile) in [
    ('zh_Hans', ['Mod', '存档', '启动', 'SMAPI', '设置'], ['Mod 管理', '存档管理', '开始游戏', '兼容性补丁', '外观与主题'], '语言'),
    ('zh_Hant', ['模組', '存檔', '啟動', 'SMAPI', '設定'], ['模組管理', '存檔管理', '開始遊戲', '相容性補丁', '外觀與佈景主題'], '語言'),
    (
      'en',
      ['Mods', 'Saves', 'Play', 'SMAPI', 'Settings'],
      ['Manage Mods', 'Manage Saves', 'Start Game', 'Compatibility Plugins', 'Appearance'],
      'Language',
    ),
  ]) {
    testWidgets('$language renders all five tabs at 360x800', (tester) async {
      await _pumpApp(tester, language);
      for (final index in [2, 0, 1, 3, 4]) {
        await _tap(tester, tabs[index]);
        expect(find.text(headings[index]), findsWidgets);
      }
      expect(find.text(forbiddenTile), findsNothing);
    });
  }

  testWidgets('A failed language save keeps the previous selection and UI', (tester) async {
    await _pumpApp(tester, 'en', onRpc: (method) async {
      if (method == 'saveSettings') throw PlatformException(code: 'IO_ERROR', message: 'Write failed');
      return 'null';
    });
    await _tap(tester, 'Settings');
    await _tap(tester, 'Appearance');
    final dropdown = find.byType(DropdownButton<String>);
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await _tap(tester, '简体中文');
    expect(tester.widget<DropdownButton<String>>(dropdown).value, 'en');
    expect(find.text('Appearance'), findsWidgets);
  });

  testWidgets('A pending language save and the next edit keep both preferences', (tester) async {
    final first = Completer<String>();
    var attempts = 0;
    final writes = await _pumpApp(tester, 'en', onRpc: (method) async {
      if (method == 'saveSettings' && ++attempts == 1) return first.future;
      if (method == 'getLauncherSnapshot') return jsonEncode({'status': {'gameInstalled': true}});
      return 'null';
    });
    await _tap(tester, 'Settings');
    await _tap(tester, 'Appearance');
    final dropdown = find.byType(DropdownButton<String>);
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await _tap(tester, '繁體中文');
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Dark');
    expect(writes, hasLength(1));
    first.complete('null');
    await tester.pumpAndSettle();
    expect(writes, hasLength(2));
    expect(writes.last['language'], 'zh_Hant');
    expect(writes.last['darkMode'], 'dark');
    expect(tester.widget<DropdownButton<String>>(dropdown).value, 'zh_Hant');
  });

  testWidgets('An older language response cannot overwrite the current mod list', (tester) async {
    final pending = <Completer<String>>[];
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'CN')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _pumpApp(tester, 'system', onRpc: (method) async {
      if (method != 'getLauncherSnapshot') return 'null';
      final request = Completer<String>();
      pending.add(request);
      return request.future;
    });
    String snapshot(String name) => jsonEncode({
      'status': {'gameInstalled': true, 'gameSupported': true},
      'mods': [
        {'name': name, 'folderPath': '/mods/x', 'enabled': true, 'uniqueId': 'example'},
      ],
    });
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'TW')];
    await tester.pumpAndSettle();
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    await tester.pumpAndSettle();
    expect(pending, hasLength(2));
    pending.last.complete(snapshot('Latest Name'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mods');
    expect(find.text('Latest Name'), findsWidgets);
    pending.first.complete(snapshot('Old Name'));
    await tester.pumpAndSettle();
    expect(find.text('Latest Name'), findsWidgets);
    expect(find.text('Old Name'), findsNothing);
  });

  testWidgets('Appearance dropdown applies language immediately and follows system changes', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'HK')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final writes = await _pumpApp(tester, 'en');
    await _tap(tester, 'Settings');
    await _tap(tester, 'Appearance');
    await tester.ensureVisible(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await _tap(tester, '简体中文');
    expect(find.text('外观与主题'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await _tap(tester, '跟随系统');
    expect(find.text('外觀與佈景主題'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(DropdownButton<String>), matching: find.text('跟隨系統')),
      findsOneWidget,
    );
    tester.platformDispatcher.localesTestValue = const [Locale('ja', 'JP')];
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(DropdownButton<String>), matching: find.text('System default')),
      findsOneWidget,
    );
    expect(writes.map((j) => j['language']), ['zh_Hans', 'system']);
    expect(writes.last['theme'], 'lava');
    expect(tester.takeException(), isNull);
  });

  testWidgets('English menus, dialogs and expanded rows fit a narrow phone', (tester) async {
    await _pumpApp(tester, 'en');
    await _tap(tester, 'Mods');
    await _tap(tester, 'Content Patcher');
    await tester.longPress(find.text('Content Patcher'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Back up').hitTestable(), findsWidgets);
    await tester.tap(find.byTooltip('Exit selection'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Saves');
    await _tap(tester, 'River Farm');
    await _tap(tester, 'SMAPI');
    for (final name in [
      'Compatibility Plugins',
      'Performance and compatibility',
      'Logs and troubleshooting',
    ]) {
      await tester.ensureVisible(find.text(name).last);
      await tester.pumpAndSettle();
      await _tap(tester, name);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await _tap(tester, 'Settings');
    for (final name in [
      'Appearance',
      'Backups',
      'Download sources',
      'AI log analysis',
      'Storage and cleanup',
      'About',
    ]) {
      await tester.ensureVisible(find.text(name).last);
      await tester.pumpAndSettle();
      await _tap(tester, name);
      if (name == 'AI log analysis') {
        expect(find.text('AI analysis settings'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        continue;
      }
      if (name == 'About') {
        await _tap(tester, 'Release notes');
        await _tap(tester, 'OK');
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Onboarding follows system language and switches via top-right button', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'TW')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final writes = await _pumpApp(tester, 'system', onboarded: false);
    expect(find.text('下一步'), findsOneWidget);
    expect(find.text('跟隨系統'), findsOneWidget);
    final langButton = find.byType(PopupMenuButton<String>);
    expect(langButton, findsOneWidget);
    final buttonRect = tester.getRect(langButton);
    final screenSize = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(buttonRect.top, lessThan(120));
    expect(buttonRect.right, greaterThan(screenSize.width * 0.6));
    for (final (choice, next) in [('简体中文', '下一步'), ('English', 'Next')]) {
      await tester.tap(langButton);
      await tester.pumpAndSettle();
      await _tap(tester, choice);
      expect(find.text(next), findsOneWidget);
    }
    expect(writes.map((j) => j['language']), ['zh_Hans', 'en']);
    expect(writes.last['onboardingCompleted'], isFalse);
    await _tap(tester, 'Next');
    expect(find.text('Privacy and usage'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await _tap(tester, 'Agree and continue');
    expect(find.text('Setup and appearance'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    await _tap(tester, 'Next');
    expect(find.text('Recommended Plugins'), findsOneWidget);
    await _tap(tester, 'Install & start (6)');
    expect(find.text('1 / 6'), findsOneWidget);
    expect(find.text('Launch & Mod Profiles'), findsOneWidget);
  });

  testWidgets('Landscape phone rail fits all five tabs and QA accessibility labels exist', (tester) async {
    await _pumpApp(tester, 'en');
    tester.view.physicalSize = const Size(853, 384);
    await tester.pumpAndSettle();
    for (final tab in ['Mods', 'Saves', 'Play', 'SMAPI', 'Settings']) {
      final finder = find.text(tab);
      expect(finder, findsWidgets);
      final rect = tester.getRect(finder.first);
      expect(rect.top, greaterThanOrEqualTo(0), reason: '$tab top clipped');
      expect(rect.bottom, lessThanOrEqualTo(384), reason: '$tab bottom clipped');
    }

    await _tap(tester, 'Mods');
    final modSwitchSemantics = tester.getSemantics(find.byType(Switch).first);
    expect(modSwitchSemantics.label, contains('Content Patcher'));
    await tester.enterText(find.byType(TextField), 'Content');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear search'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    await _tap(tester, 'Saves');
    await _tap(tester, 'River Farm');
    expect(find.text('Back up'), findsOneWidget);
    final deleteBtn = find.widgetWithIcon(OutlinedButton, Icons.delete_outline_rounded);
    expect(deleteBtn, findsOneWidget);
    expect(tester.getSemantics(deleteBtn).label, contains('Delete'));

    await _tap(tester, 'SMAPI');
    expect(find.text('Check updates'), findsOneWidget);
    await _tap(tester, 'Compatibility Plugins');
    expect(find.text('Plugins'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
