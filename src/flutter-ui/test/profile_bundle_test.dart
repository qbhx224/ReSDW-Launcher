import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/mod_profiles_api.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/widgets/mod_profiles_sheet.dart';

void main() {
  test('import summary keeps conflicts and plugin counts distinct', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      profileExtrasSummary(l10n, {
        'importedSaveCount': 1,
        'skippedSaveCount': 2,
        'mergedPluginCount': 3,
        'importedScreenKeyPreset': true,
      }),
      'Saves imported: 1. Name conflicts skipped: 2. Plugin settings merged: 3. New on-screen key preset linked.',
    );
  });

  testWidgets('bundle extras opt in, multi-select and update size', (
    tester,
  ) async {
    final info = ProfileBundleInfo({
      'modCount': 1,
      'totalBytes': 1024,
      'presetBytes': 1024,
      'pluginBytes': 1024,
      'pluginCount': 1,
      'saves': [
        {'folderName': 'Farm_A', 'bytes': 2048},
        {'folderName': 'Farm_B', 'bytes': 3072},
      ],
    });
    Map? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<Map>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ProfileBundleSheet(info: info),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    for (final label in [
      'Open',
      'Linked saves (0/2)',
      'Farm_A',
      'Farm_B',
      'On-screen key preset',
      'Plugin settings (1)',
      'Export bundle',
    ]) {
      final item = find.text(label);
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      if (label == 'Farm_A') {
        expect(find.textContaining('1.0 KB'), findsOneWidget);
      }
      if (label == 'Export bundle') {
        expect(find.textContaining('8.0 KB'), findsOneWidget);
      }
      await tester.tap(item);
      await tester.pumpAndSettle();
    }
    expect(result, {
      'saveFolders': ['Farm_A', 'Farm_B'],
      'includeScreenKeyPreset': true,
      'includePluginConfigs': true,
    });
  });
}
