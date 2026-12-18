import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/pages/remote_coop_page.dart';

void main() {
  const rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
  const secret = 'RESDW1-test-only';
  const node = {
    'id': 'a',
    'name': 'Node A',
    'source': 'online',
    'uri': 'tcp://one.example:11010',
  };
  late Map<String, dynamic> status;
  late int polls, diagnoses;
  late String strategy;
  String? roomError;
  late Map<String, dynamic> check;
  late String clipboard;
  late List<dynamic> custom;
  setUp(() {
    polls = diagnoses = 0;
    strategy = 'smart';
    roomError = null;
    check = {
      'ready': true,
      'smapiInstalled': true,
      'pluginInstalled': true,
      'pluginEnabled': true,
      'pluginVersionOk': true,
      'pluginVersion': '2.1.0',
      'pluginRemoteCoopEnabled': true,
    };
    clipboard = '';
    custom = [];
    status = {'state': 'Idle'};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return {'text': clipboard};
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'];
      }
      return null;
    });
    messenger.setMockMethodCallHandler(rpc, (call) async {
      final args = jsonDecode(call.arguments['payload']);
      switch (call.arguments['method']) {
        case 'coop.preflight':
          return jsonEncode(check);
        case 'coop.getStrategy':
          return jsonEncode(strategy);
        case 'coop.saveStrategy':
          strategy = args['strategy'];
          return 'true';
        case 'coop.diagnose':
          diagnoses++;
          return jsonEncode({
            ...status,
            'running': status['role'] != null,
            'preflight': check,
            'virtualIp': '10.126.126.2',
            'assigned': true,
            'hasLink': true,
            'farm': diagnoses > 1,
            'report': 'safe report',
          });
        case 'coop.getStatus':
          polls++;
          return jsonEncode(status);
        case 'coop.createRoom':
          if (roomError != null) throw PlatformException(code: roomError!);
          expect(args['hostPort'], 26000);
          status = {
            'state': 'Connecting',
            'sessionId': 'abc',
            'role': 'host',
            'roomDisplayCode': '123456',
          };
          return jsonEncode({'status': status, 'invite': secret});
        case 'coop.disconnect':
          status = {'state': 'Idle'};
          return jsonEncode(status);
        case 'coop.parseInvite':
          expect(args['invite'], secret);
          return jsonEncode({
            'roomDisplayCode': '123456',
            'hostPort': 26000,
            'relays': [node['uri']],
          });
        case 'coop.joinRoom':
          expect(args, {'invite': secret, 'localPort': 24642});
          status = {
            'state': 'WaitingForHost',
            'sessionId': 'xyz',
            'role': 'guest',
            'roomDisplayCode': '123456',
          };
          return jsonEncode({'status': status});
        case 'coop.getRelays':
          return jsonEncode([
            node,
            for (final uri in custom) {'uri': uri, 'name': uri, 'id': uri},
          ]);
        case 'coop.probeRelays':
          return jsonEncode([
            {'relay': node, 'handshakeMs': 17},
          ]);
        case 'coop.saveCustomRelays':
          custom = args['relays'];
          return 'true';
      }
      throw UnsupportedError(call.arguments['method']);
    });
  });

  Future<void> show(
    WidgetTester t, {
    Locale locale = const Locale('en'),
    Widget home = const RemoteCoopPage(),
    bool landscape = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = landscape
        ? const Size(853, 384)
        : const Size(360, 800);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: landscape ? ThemeData.dark() : ThemeData.light(),
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final locale in [
    const Locale('zh'),
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    const Locale('en'),
  ]) {
    testWidgets('Localized room controls $locale', (t) async {
      await show(t, locale: locale, landscape: true);
      final l = lookupAppLocalizations(locale);
      expect(find.text(l.coopTitle), findsOneWidget);
      expect(find.text(l.coopCreate), findsWidgets);
      expect(find.byIcon(Icons.hub_outlined), findsOneWidget);
      await tap(t, find.text(l.coopJoin));
      expect(find.byTooltip(l.coopPaste), findsOneWidget);
      expect(find.byIcon(Icons.hub_outlined), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Host creates, copies privately, returns via live entry and disconnects',
    (t) async {
      await show(t, home: const Scaffold(body: RemoteCoopEntry(visible: true)));
      await tap(t, find.text('Remote Co-op'));
      await tap(t, find.textContaining('Advanced options'));
      await t.enterText(find.byType(TextField).first, '26000');
      await tap(t, find.text('Create Room').last);
      expect(find.textContaining('123456'), findsOneWidget);
      expect(find.textContaining(secret), findsNothing);
      await tap(t, find.text('Copy invite'));
      expect(clipboard, secret);
      status.addAll({
        'state': 'GameReady',
        'transport': 'p2p',
        'rttMs': 28,
        'peerCount': 2,
      });
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('P2P Direct · 28 ms'));
      expect(find.text('Connected peers · 2'), findsOneWidget);
      expect(find.text('Copy invite'), findsOneWidget);
      await tap(t, find.text('Disconnect'));
      expect(find.text('Create Room'), findsWidgets);
      final count = polls;
      await t.pump(const Duration(seconds: 3));
      expect(polls, count);
    },
  );

  testWidgets('Paste, preview, join and poll only in foreground', (t) async {
    await show(t);
    await tap(t, find.text('Join Room'));
    clipboard = secret;
    await tap(t, find.byTooltip('Paste invite'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.textContaining('123456 · Game port 26000'), findsOneWidget);
    await tap(t, find.text('Join Room').last);
    expect(find.text('Waiting for host'), findsOneWidget);
    status.addAll({
      'state': 'PeerConnected',
      'transport': 'relay',
      'rttMs': 62,
      'peerCount': 1,
    });
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.text('Connected to host'), findsOneWidget);
    expect(find.text('Relayed · 62 ms'), findsOneWidget);
    expect(find.textContaining('Wait for the host'), findsOneWidget);
    final count = polls;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 5));
    expect(polls, count);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(polls, greaterThan(count));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Inactive Start tab stops polling and room shortcut launches once',
    (t) async {
      status = {
        'state': 'GameReady',
        'sessionId': 'xyz',
        'role': 'guest',
        'roomDisplayCode': '123456',
        'transport': 'relay',
        'rttMs': 62,
      };
      int launches = 0;
      Widget entry(bool visible) => Scaffold(
        body: RemoteCoopEntry(visible: visible, onLaunch: () => launches++),
      );
      await show(t, home: entry(true));
      final count = polls;
      await show(t, home: entry(false));
      await t.pump(const Duration(seconds: 5));
      expect(polls, count);
      await show(t, home: entry(true));
      await tap(t, find.text('Relayed · 62 ms'));
      final opened = polls;
      await t.pump(const Duration(seconds: 2));
      expect(polls, opened + 1);
      await tap(
        t,
        find.text(lookupAppLocalizations(const Locale('en')).startGame),
      );
      expect(launches, 1);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Warn for an old plugin and clear after checking again', (
    t,
  ) async {
    check.addAll({
      'ready': false,
      'pluginVersionOk': false,
      'pluginVersion': '2.0.2',
    });
    await show(t);
    expect(find.text('Co-op requirements'), findsOneWidget);
    expect(find.textContaining('2.0.2'), findsOneWidget);
    expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
    check.addAll({
      'ready': true,
      'pluginVersionOk': true,
      'pluginVersion': '2.1.0',
    });
    await tap(t, find.text('Check again'));
    expect(find.text('Co-op requirements'), findsNothing);
  });

  for (final code in ['PORT_IN_USE', 'NO_CUSTOM_RELAY']) {
    testWidgets('Explain room error $code', (t) async {
      roomError = code;
      await show(t);
      await tap(t, find.text('Create Room').last);
      expect(
        find.textContaining(
          code == 'PORT_IN_USE'
              ? 'UDP port in use'
              : 'No custom nodes reachable',
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('Save strategy and diagnose while idle', (t) async {
    await show(t);
    await tap(t, find.byIcon(Icons.hub_outlined));
    await tap(t, find.text('Smart'));
    await tap(t, find.text('Custom nodes only').last);
    expect(strategy, 'customOnly');
    await tap(t, find.byTooltip('Co-op diagnostics'));
    expect(find.textContaining('Create or join a room first'), findsOneWidget);
  });

  testWidgets('Guest retries discovery and copies only the redacted report', (
    t,
  ) async {
    status = {
      'state': 'GameReady',
      'role': 'guest',
      'sessionId': 'test',
      'transport': 'relay',
      'peerCount': 1,
    };
    await show(t);
    await tap(t, find.byTooltip('Co-op diagnostics'));
    expect(find.textContaining('no farm detected'), findsOneWidget);
    await tap(t, find.text('Run again'));
    expect(find.text('Host farm detected'), findsOneWidget);
    await tap(t, find.text('Copy diagnostic report'));
    expect(clipboard, 'safe report');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Host waits after the last friend leaves', (t) async {
    status = {'state': 'GameReady', 'role': 'host', 'peerCount': 1};
    await show(t);
    expect(find.text('Friends connected'), findsOneWidget);
    status['peerCount'] = 0;
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('Waiting for friends'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Preflight failure confirms before creating room or opens SMAPI', (
    t,
  ) async {
    check = {
      'smapiInstalled': true,
      'pluginInstalled': false,
      'pluginEnabled': false,
      'pluginVersion': null,
      'pluginMinVersion': '2.1.0',
      'pluginVersionOk': false,
      'pluginRemoteCoopEnabled': true,
      'ready': false,
    };
    int openedSmapi = 0;
    await show(
      t,
      home: RemoteCoopPage(onOpenSmapi: () => openedSmapi++),
    );
    await tap(t, find.textContaining('Advanced options'));
    await t.enterText(find.byType(TextField).first, '26000');
    await tap(t, find.text('Create Room').last);
    expect(find.text('Co-op environment not ready'), findsOneWidget);
    await tap(t, find.text('Continue anyway'));
    expect(find.textContaining('123456'), findsOneWidget);
    await tap(t, find.text('Disconnect'));
    await tap(t, find.text('Open SMAPI & Plugins'));
    expect(openedSmapi, 1);
  });

  testWidgets('Probe and save custom relays', (t) async {
    await show(t);
    await tap(t, find.byIcon(Icons.hub_outlined));
    expect(find.text('Online · Node A'), findsOneWidget);
    await tap(t, find.text('Test latency'));
    expect(find.text('17 ms'), findsOneWidget);
    await t.enterText(
      find.descendant(
        of: find.byType(ExpansionTile).last,
        matching: find.byType(TextField),
      ),
      'tcp://two.example:11010',
    );
    await tap(t, find.text('Save'));
    expect(custom, ['tcp://two.example:11010']);
    await tap(t, find.text('Self-host guide'));
    expect(find.text('Self-host an EasyTier node'), findsOneWidget);
    await tap(t, find.text('Copy Docker command'));
    expect(clipboard, contains('easytier/easytier:v2.6.4'));
  });
}
