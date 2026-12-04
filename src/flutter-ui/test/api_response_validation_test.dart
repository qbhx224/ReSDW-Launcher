import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/api/mods_api.dart';
import 'package:resdw_flutter_ui/api/saves_api.dart';
import 'package:resdw_flutter_ui/bridge/native_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('org.qbhx.resdwlauncher/rpc');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const mods = ModsApi();
  const saves = SavesApi();
  const folders = ['/mods/A', '/mods/B', '/mods/C'];
  const archive = 'backup.zip';

  void mockReply(String method, Object? response) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'invoke');
      expect((call.arguments as Map)['method'], method);
      return jsonEncode(response);
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('RPC errors expose messages without platform exception details', () {
    expect(
      formatRpcError(
        PlatformException(
          code: 'GAME_RUNNING',
          message: '游戏仍在后台运行',
          details: 'Native exception details',
          stacktrace: 'Native stack trace',
        ),
      ),
      '游戏仍在后台运行',
    );
    for (final message in [null, '', '   ']) {
      expect(
        formatRpcError(PlatformException(code: 'GAME_RUNNING', message: message)),
        'GAME_RUNNING',
      );
    }
    expect(
      formatRpcError(const FormatException('回包无效', 'raw response', 0)),
      '回包无效',
    );
    final error = StateError('Unexpected error');
    expect(formatRpcError(error), error.toString());
  });

  final commands = <(String, String, Future<int> Function())>[
    ('toggleMods', 'count', () => mods.toggleMods(folders, true)),
    ('deleteMods', 'deleted', () => mods.deleteMods(folders)),
    ('backupMods', 'count', () async => (await mods.backupMods(folders)).count),
    (
      'restoreBackup',
      'restoredCount',
      () => saves.restoreBackup(archive, 'mod'),
    ),
  ];

  for (final (method, countField, invoke) in commands) {
    test(
      '$method returns the reported count, including zero and partial results',
      () async {
        for (final count in <num>[0, 1, 2.0, 3]) {
          mockReply(method, {
            'ok': true,
            countField: count,
            if (method == 'backupMods') 'backupPath': archive,
          });
          expect(await invoke(), count.toInt());
        }
      },
    );

    test('$method rejects failed or malformed responses', () async {
      final fields = {if (method == 'backupMods') 'backupPath': archive};
      for (final response in <Object?>[
        null,
        [],
        {},
        {'ok': false},
        {'ok': false, countField: 1, ...fields},
        {countField: 1, ...fields},
        {'ok': true, ...fields},
        {'ok': true, countField: '1', ...fields},
        {'ok': true, countField: 1.5, ...fields},
        {'ok': true, countField: -1, ...fields},
      ]) {
        mockReply(method, response);
        await expectLater(invoke(), throwsFormatException, reason: '$response');
      }
    });
  }

  test('backupMods validates and returns the backup path', () async {
    mockReply('backupMods', {'ok': true, 'count': 2, 'backupPath': archive});
    expect(await mods.backupMods(folders), (backupPath: archive, count: 2));

    for (final response in [
      {'ok': true, 'count': 1},
      for (final path in [null, '', '  ', 1])
        {'ok': true, 'count': 1, 'backupPath': path},
    ]) {
      mockReply('backupMods', response);
      await expectLater(
        mods.backupMods(folders),
        throwsFormatException,
        reason: '$response',
      );
    }
  });
}
