import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/l10n/l10n.dart';
import 'package:resdw_flutter_ui/main.dart';
import 'package:resdw_flutter_ui/models/models.dart';
import 'package:resdw_flutter_ui/pages/onboarding_page.dart';
import 'package:resdw_flutter_ui/pages/settings_page.dart';
import 'package:resdw_flutter_ui/pages/start_page.dart';
import 'package:resdw_flutter_ui/widgets/launcher_toast.dart';
import 'package:resdw_flutter_ui/widgets/launcher_update_dialog.dart';
import 'package:resdw_flutter_ui/widgets/md3_components.dart';

void main() {
  final zh = lookupAppLocalizations(const Locale('zh'));
  testWidgets('Onboarding shows the new copy and three equal theme cards', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final savedModes = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: OnboardingPage(
          status: GameStatus.fromJson({'minSupportedGameVersion': '1.6.15.3'}),
          settings: const LauncherSettings(),
          onRefreshStatus: () async {},
          onSaveSettings: (edit) async {
            final saved = edit(const LauncherSettings());
            savedModes.add(saved.darkMode);
            return saved;
          },
          onComplete: (_) async {},
        ),
      ),
    );

    expect(find.text('星露谷物语安卓模组启动器'), findsOneWidget);
    expect(find.text('模组与方案管理'), findsOneWidget);
    expect(find.text('SMAPI 与兼容性补丁'), findsOneWidget);
    expect(find.text('存档与备份管理'), findsOneWidget);
    _expectCleanCopy();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(find.text('游戏本体说明'), findsOneWidget);
    expect(
      find.textContaining('保存在本机私有空间，不会自动上传至服务器'),
      findsOneWidget,
    );
    _expectCleanCopy();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('同意并继续'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final titleDuringTransition = tester.getTopLeft(find.text('环境检查与外观'));
    await tester.pumpAndSettle();
    final titleAfterTransition = tester.getTopLeft(find.text('环境检查与外观'));
    expect(titleDuringTransition.dy, closeTo(titleAfterTransition.dy, 0.5));

    expect(find.text('以下是当前设备的运行环境检查结果：'), findsOneWidget);
    expect(find.text('《星露谷物语》本体'), findsOneWidget);
    expect(find.text('本地数据目录'), findsOneWidget);
    _expectCleanCopy();

    const labels = ['跟随系统', '浅色', '深色'];
    final segFinder = find.byType(SegmentedButton<String>);
    expect(segFinder, findsOneWidget);
    final segRect = tester.getRect(segFinder);
    final dataDirectory = tester.getRect(_cardWithLabel('本地数据目录'));
    expect(segRect.left, closeTo(dataDirectory.left, 0.01));
    expect(segRect.right, closeTo(dataDirectory.right, 0.01));
    expect(find.byIcon(Icons.brightness_auto_rounded), findsOneWidget);
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
    expect(tester.widget<SegmentedButton<String>>(segFinder).selected, {'system'});

    const modes = ['system', 'light', 'dark'];
    for (final selected in [1, 2, 0]) {
      await tester.tap(find.descendant(of: segFinder, matching: find.text(labels[selected])));
      await tester.pumpAndSettle();
      expect(tester.widget<SegmentedButton<String>>(segFinder).selected, {modes[selected]});
    }
    expect(savedModes, ['light', 'dark', 'system']);

    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('推荐兼容性补丁'), findsOneWidget);
    expect(find.text('安装并开始 (6)'), findsOneWidget);
    _expectCleanCopy();
  });

  for (final width in [360.0, 800.0]) {
    testWidgets('Start environment actions work at $width dp', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final destinations = <int>[];
      var refreshes = 0;
      await tester.pumpWidget(
        _startApp(
          GameStatus.fromJson({
            'gameInstalled': true,
            'gameVersion': '1.6.15.3',
            'gameSupported': true,
            'cloneReady': true,
            'smapiInstalled': true,
            'smapiVersion': '4.5.2.2',
            'modFixEnabledCount': 2,
            'modFixTotalCount': 3,
          }),
          onRefresh: () async => refreshes++,
          onNavigate: (index, {modFilter}) => destinations.add(index),
        ),
      );

      final card = _cardWithLabel('运行环境');
      for (final label in [
        '已就绪',
        '原版游戏',
        'v1.6.15.3',
        'SMAPI 核心',
        'v4.5.2.2',
        '兼容性补丁',
        '2 / 3 已开启',
      ]) {
        expect(
          find.descendant(of: card, matching: find.text(label)),
          findsOneWidget,
        );
      }
      _expectCleanCopy();

      for (final label in ['原版游戏', 'SMAPI 核心', '兼容性补丁']) {
        final title = find.text(label);
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pump();
      }
      expect(refreshes, 1);
      expect(destinations, [3, 3]);
    });
  }

  testWidgets('Start reports checking, missing and unsupported game states', (
    tester,
  ) async {
    for (final (status, label) in [
      (null, '检测中'),
      (GameStatus.fromJson({'minSupportedGameVersion': '1.6.15.3'}), '未安装'),
      (
        GameStatus.fromJson({
          'gameInstalled': true,
          'gameVersion': '1.6.14.0',
          'gameUnsupportedReason': 'version_too_old',
          'minSupportedGameVersion': '1.6.15.3',
          'smapiInstalled': true,
        }),
        'v1.6.14.0 · 需更新',
      ),
      (
        GameStatus.fromJson({
          'gameInstalled': true,
          'gameVersion': '1.6.15.3',
          'gameUnsupportedReason': 'missing_arm64_32bit',
          'minSupportedGameVersion': '1.6.15.3',
          'smapiInstalled': true,
        }),
        'v1.6.15.3 · 仅 32 位',
      ),
      (
        GameStatus.fromJson({
          'gameInstalled': true,
          'gameVersion': '1.6.15.3',
          'gameUnsupportedReason': 'missing_arm64',
          'minSupportedGameVersion': '1.6.15.3',
          'smapiInstalled': true,
        }),
        'v1.6.15.3 · 缺 64 位分包',
      ),
      (
        GameStatus.fromJson({
          'gameInstalled': true,
          'gameVersion': '1.6.15.3',
          'gameUnsupportedReason': 'missing_content',
          'minSupportedGameVersion': '1.6.15.3',
          'smapiInstalled': true,
        }),
        'v1.6.15.3 · 缺资源分包',
      ),
    ]) {
      await tester.pumpWidget(_startApp(status));
      final gameRow = find.ancestor(
        of: find.text('原版游戏'),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: gameRow, matching: find.text(label)),
        findsOneWidget,
      );
      if (status != null && status.gameInstalled && !status.gameSupported) {
        expect(find.text(status.unsupportedTitle(zh)), findsOneWidget);
        expect(
          find.text(status.unsupportedDetail(zh, '1.6.15.3')),
          findsOneWidget,
        );
      }
      expect(find.text('待配置'), findsOneWidget);
      _expectCleanCopy();
    }
  });

  testWidgets('About shows supported game without permission copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SettingsPage(
            status: GameStatus.fromJson({
              'minSupportedGameVersion': '1.6.15.3',
            }),
            settings: const LauncherSettings(),
            storage: null,
            backups: null,
            onBackupsChanged: (_) {},
            onDataRestored: () async {},
            systemTheme: null,
            onSaveSettings: (edit) async => edit(const LauncherSettings()),
            onRefresh: () async {},
            onToast: (_) {},
          ),
        ),
      ),
    );

    final about = find.text('关于软件');
    await tester.ensureVisible(about);
    await tester.pumpAndSettle();
    await tester.tap(about);
    await tester.pumpAndSettle();

    expect(find.text('支持游戏'), findsOneWidget);
    expect(find.text('《星露谷物语》1.6.15.3+'), findsOneWidget);
    expect(find.text('重新查看新手引导'), findsNothing);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('更新日志'), findsOneWidget);
    expect(find.text('作者：千杯寒雪'), findsOneWidget);
    expect(find.text('QQ 交流群'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('支持开发'), findsOneWidget);
    _expectCleanCopy();

    await tester.tap(find.text('更新日志'));
    await tester.pumpAndSettle();
    expect(find.text('当前版本更新日志'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('v1.0.2')),
      findsOneWidget,
    );
    expect(find.textContaining('后台 Mod 下载管理、3 层原生栈与沉浸式双语翻译'), findsOneWidget);
    expect(find.text('测试须知'), findsNothing);
    expect(find.textContaining('双进程架构与自适应界面'), findsNothing);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('一键导出诊断包'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('一键导出诊断包'), findsOneWidget);
  });

  testWidgets('About links, diagnostic export and update check invoke native RPCs', (
    tester,
  ) async {
    const channel = MethodChannel('org.qbhx.resdwlauncher/rpc');
    final calls = <(String, Map<String, dynamic>)>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final envelope = call.arguments is Map
          ? Map<String, dynamic>.from(call.arguments as Map)
          : <String, dynamic>{};
      final method = (envelope['method'] ?? '').toString();
      final rawPayload = (envelope['payload'] ?? '{}').toString();
      final decoded = jsonDecode(rawPayload);
      final args = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
      calls.add((method, args));
      if (method == 'fetchOnlineRegistry') {
        return jsonEncode({
          'updatedAt': '2026-12-02T00:00:00Z',
          'activeMirrorId': 'r2',
          'activeMirrorName': '官方加速 (R2)',
          'launcher': {
            'version': '0.9.0-beta.2',
            'versionCode': 101,
            'publishedAt': '2026-12-02',
            'changelog': '• 修复若干内测反馈问题',
            'path': 'launcher/resdw-launcher-0.9.0-beta.2.apk',
            'downloadUrl': 'https://resdw.qbhx123.top/launcher/resdw-launcher-0.9.0-beta.2.apk',
            'sizeBytes': 40000000,
            'sha256': 'abc123',
            'installedVersion': '0.9.0-beta.1',
            'installedVersionCode': 100,
            'status': 'update_available',
          },
          'plugins': const [],
        });
      }
      if (method == 'exportDiagnosticBundle') {
        return jsonEncode({'ok': true, 'fileName': 'resdw-diagnostics-test.zip'});
      }
      if (method == 'openAlipayDonate') {
        return jsonEncode({'ok': true, 'openedApp': true});
      }
      if (method == 'saveDonateImage') {
        return jsonEncode({'ok': true, 'saved': true, 'openedApp': true});
      }
      return jsonEncode({'ok': true});
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SettingsPage(
            status: GameStatus.fromJson({
              'minSupportedGameVersion': '1.6.15.3',
              'launcherVersion': '0.9.0-beta.1',
              'launcherVersionCode': 100,
            }),
            settings: const LauncherSettings(),
            storage: null,
            backups: null,
            onBackupsChanged: (_) {},
            onDataRestored: () async {},
            systemTheme: null,
            onSaveSettings: (edit) async => edit(const LauncherSettings()),
            onRefresh: () async {},
            onToast: (_) {},
          ),
        ),
      ),
    );

    final about = find.text('关于软件');
    await tester.ensureVisible(about);
    await tester.pumpAndSettle();
    await tester.tap(about);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('QQ 交流群'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('QQ 交流群'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('GitHub'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('GitHub'));
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('支持开发'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('支持开发'));
    await tester.pumpAndSettle();
    expect(find.text('打开支付宝打赏'), findsOneWidget);
    await tester.tap(find.text('打开支付宝打赏'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信赞赏'));
    await tester.pumpAndSettle();
    expect(find.text('保存并打开微信扫一扫'), findsOneWidget);
    await tester.tap(find.text('保存并打开微信扫一扫'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('保存并打开微信扫一扫'))).pop();
    await tester.pumpAndSettle();

    final diagBtn = find.text('一键导出诊断包');
    await tester.scrollUntilVisible(
      diagBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(diagBtn);
    await tester.pumpAndSettle();

    final checkBtn = find.text('检查更新');
    await tester.scrollUntilVisible(
      checkBtn,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(checkBtn);
    await tester.pumpAndSettle();

    expect(find.text('发现启动器新版本'), findsOneWidget);
    expect(find.text('v0.9.0-beta.1 → v0.9.0-beta.2'), findsOneWidget);
    expect(find.text('• 修复若干内测反馈问题'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
    expect(find.text('浏览器下载'), findsOneWidget);

    expect(
      calls.any((c) => c.$1 == 'openUrl' && c.$2['url'] == 'https://qm.qq.com/q/gxDHxZ8mE8'),
      isTrue,
    );
    expect(
      calls.any((c) => c.$1 == 'openUrl' && c.$2['url'] == 'https://github.com/qbhx224/ReSDW-Launcher'),
      isTrue,
    );
    expect(
      calls.any((c) => c.$1 == 'openAlipayDonate' && c.$2['qrUrl'] == kAlipayDonateQrUrl),
      isTrue,
    );
    expect(
      calls.any((c) => c.$1 == 'saveDonateImage' && c.$2['openWeChatScan'] == true),
      isTrue,
    );
    expect(calls.any((c) => c.$1 == 'exportDiagnosticBundle'), isTrue);
  });

  testWidgets('Floating toast sits directly above capsule bar on phone tabs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        scaffoldMessengerKey: messengerKey,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 24),
            viewPadding: EdgeInsets.only(bottom: 24),
          ),
          child: LauncherShell(
            tabIndex: 0,
            issueCount: 0,
            hasSmapiUpdates: false,
            onTabSelected: (_) {},
            pages: const [
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
            ],
          ),
        ),
      ),
    );

    messengerKey.currentState!.showSnackBar(
      buildLauncherSnackBar('备份完成', isTablet: false),
    );
    await tester.pumpAndSettle();

    final navBarRect = tester.getRect(
      find.ancestor(of: find.text('Mod'), matching: find.byType(Container)).first,
    );
    final snackSurface = tester.getRect(
      find.ancestor(of: find.text('备份完成'), matching: find.byType(Material)).first,
    );
    expect(navBarRect.top - snackSurface.bottom, closeTo(12.0, 0.5));
    expect(snackSurface.left, closeTo(16.0, 0.5));
    expect(390.0 - snackSurface.right, closeTo(16.0, 0.5));
  });

  test('resolveReleaseChangelog matches active version, prefers localized notes, and falls back to online notes', () {
    final beta2 = resolveReleaseChangelog(l10n: zh, activeVersion: '0.9.0-beta.2');
    expect(beta2.version, '0.9.0-beta.2');
    expect(beta2.date, '2026-12-02');
    expect(beta2.isFallback, isFalse);
    expect(beta2.items.any((e) => e.detail.contains('SkiaSharp.dll')), isTrue);

    final beta1 = resolveReleaseChangelog(l10n: zh, activeVersion: '0.9.0-beta.1');
    expect(beta1.version, '0.9.0-beta.1');
    expect(beta1.date, '2026-12-01');
    expect(beta1.items.any((e) => e.title == '双进程架构与自适应界面'), isTrue);

    // Localized bundled notes take precedence over raw single-language online notes for known versions.
    final sameOnline = OnlineLauncherInfo.fromJson({
      'version': '0.9.0-beta.2',
      'versionCode': 101,
      'publishedAt': '2026-12-03',
      'changelog': '• 在线第一条说明\n- 在线第二条说明',
    });
    final preferLocal = resolveReleaseChangelog(
      l10n: zh,
      activeVersion: '0.9.0-beta.2',
      activeVersionCode: 101,
      onlineInfo: sameOnline,
    );
    expect(preferLocal.date, '2026-12-02');
    expect(preferLocal.items.any((e) => e.detail.contains('SkiaSharp.dll')), isTrue);

    // Unknown local version falls back to matching online changelog notes.
    final unknownOnline = OnlineLauncherInfo.fromJson({
      'version': '1.0.9-beta.1',
      'versionCode': 199,
      'publishedAt': '2026-12-30',
      'changelog': '• 在线第一条说明\n- 在线第二条说明',
    });
    final fromOnline = resolveReleaseChangelog(
      l10n: zh,
      activeVersion: '1.0.9-beta.1',
      activeVersionCode: 199,
      onlineInfo: unknownOnline,
    );
    expect(fromOnline.date, '2026-12-30');
    expect(fromOnline.items.map((e) => e.detail).toList(), [
      '在线第一条说明',
      '在线第二条说明',
    ]);

    // A newer release available online must not overwrite the currently installed changelog.
    final newerOnline = OnlineLauncherInfo.fromJson({
      'version': '0.9.0-beta.3',
      'versionCode': 102,
      'publishedAt': '2026-12-05',
      'changelog': '• beta.3 新功能',
    });
    final stayBeta2 = resolveReleaseChangelog(
      l10n: zh,
      activeVersion: '0.9.0-beta.2',
      activeVersionCode: 101,
      onlineInfo: newerOnline,
    );
    expect(stayBeta2.version, '0.9.0-beta.2');
    expect(stayBeta2.items.any((e) => e.detail.contains('beta.3 新功能')), isFalse);

    final unknown = resolveReleaseChangelog(l10n: zh, activeVersion: '0.9.9-beta.1');
    expect(unknown.version, '0.9.9-beta.1');
    expect(unknown.isFallback, isTrue);
    expect(unknown.date, isEmpty);
  });

  test('resolveLauncherToastBottomOffset handles tabs, modals, tablets, and keyboard', () {
    expect(
      resolveLauncherToastBottomOffset(
        keyboardInset: 0,
        sysBottomInset: 24,
        isTablet: false,
        hasOverlayRoute: false,
        adaptiveBottomMargin: adaptiveNavBottomMargin,
      ),
      adaptiveNavBottomMargin(24) + kLauncherCapsuleBarHeight + 12,
    );
    expect(
      resolveLauncherToastBottomOffset(
        keyboardInset: 0,
        sysBottomInset: 24,
        isTablet: false,
        hasOverlayRoute: true,
        adaptiveBottomMargin: adaptiveNavBottomMargin,
      ),
      36.0,
    );
    expect(
      resolveLauncherToastBottomOffset(
        keyboardInset: 0,
        sysBottomInset: 24,
        isTablet: true,
        hasOverlayRoute: false,
        adaptiveBottomMargin: adaptiveNavBottomMargin,
      ),
      36.0,
    );
    expect(
      resolveLauncherToastBottomOffset(
        keyboardInset: 280,
        sysBottomInset: 24,
        isTablet: false,
        hasOverlayRoute: true,
        adaptiveBottomMargin: adaptiveNavBottomMargin,
      ),
      292.0,
    );
  });

  testWidgets('Root overlay toast sits above capsule bar, dialogs, and modal bottom sheets', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final navKey = GlobalKey<NavigatorState>();
    final toastController = LauncherToastController();
    addTearDown(toastController.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          padding: EdgeInsets.only(bottom: 24),
          viewPadding: EdgeInsets.only(bottom: 24),
        ),
        child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        navigatorKey: navKey,
          home: LauncherShell(
            tabIndex: 0,
            issueCount: 0,
            hasSmapiUpdates: false,
            onTabSelected: (_) {},
            pages: const [
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
              SizedBox.expand(),
            ],
          ),
        ),
      ),
    );

    // 1. On phone root tab: toast sits 12dp above the floating capsule nav bar.
    expect(
      toastController.show(
        navigatorState: navKey.currentState,
        message: '首页提示',
        adaptiveBottomMargin: adaptiveNavBottomMargin,
      ),
      isTrue,
    );
    await tester.pumpAndSettle();

    final navBarRect = tester.getRect(
      find.ancestor(of: find.text('Mod'), matching: find.byType(Container)).first,
    );
    final rootToastRect = tester.getRect(find.byKey(kLauncherTopToastKey));
    expect(navBarRect.top - rootToastRect.bottom, closeTo(12.0, 0.5));
    expect(rootToastRect.left, closeTo(16.0, 0.5));
    expect(390.0 - rootToastRect.right, closeTo(16.0, 0.5));

    // 2. While a Dialog (e.g. update permission dialog) is open: toast renders on top and is hittable.
    showDialog<void>(
      context: navKey.currentContext!,
      builder: (ctx) => const AlertDialog(title: Text('更新权限弹窗')),
    );
    await tester.pumpAndSettle();

    toastController.show(
      navigatorState: navKey.currentState,
      message: '请先授予安装未知应用权限',
      adaptiveBottomMargin: adaptiveNavBottomMargin,
    );
    await tester.pumpAndSettle();

    expect(find.text('请先授予安装未知应用权限').hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(kLauncherTopToastKey));
    await tester.pumpAndSettle();
    expect(find.byKey(kLauncherTopToastKey), findsNothing);

    navKey.currentState!.pop();
    await tester.pumpAndSettle();

    // 3. While a ModalBottomSheet (e.g. code-view mod config sheet) is open: toast renders on top.
    showModalBottomSheet<void>(
      context: navKey.currentContext!,
      builder: (ctx) => const SizedBox(height: 360, child: Center(child: Text('代码视图编辑'))),
    );
    await tester.pumpAndSettle();

    toastController.show(
      navigatorState: navKey.currentState,
      message: 'JSON 语法错误',
      adaptiveBottomMargin: adaptiveNavBottomMargin,
    );
    await tester.pumpAndSettle();

    expect(find.text('JSON 语法错误').hitTestable(), findsOneWidget);
    toastController.dismiss();
    await tester.pump();
  });

  testWidgets('GlobalTaskProgressOverlay shows import, backup, export, restore progress and hides when done', (tester) async {
    Widget buildWith(ImportProgress progress) => MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: GlobalTaskProgressOverlay(
        progress: progress,
        child: LauncherShell(
          tabIndex: 0,
          issueCount: 0,
          hasSmapiUpdates: false,
          onTabSelected: (_) {},
          pages: const [SizedBox(), SizedBox(), SizedBox(), SizedBox(), SizedBox()],
        ),
      ),
    );

    await tester.pumpWidget(
      buildWith(
        const ImportProgress(
          stage: 'extract',
          message: '正在解压模组文件（120 / 300）…',
          percent: 54,
          fileIndex: 1,
          totalFiles: 2,
          fileName: 'SVE_zh.rar',
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('import-progress-banner')), findsOneWidget);
    expect(find.textContaining('SVE_zh.rar'), findsOneWidget);
    expect(find.text('正在解压模组文件（120 / 300）…'), findsOneWidget);
    expect(find.text('54%'), findsOneWidget);
    expect(find.textContaining('耐心等待'), findsOneWidget);

    await tester.pumpWidget(
      buildWith(
        const ImportProgress(
          stage: 'backup',
          message: '正在打包「SVE」（40 / 100）…',
          percent: 40,
          fileIndex: 2,
          totalFiles: 5,
          fileName: 'SVE',
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('正在备份'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);

    await tester.pumpWidget(
      buildWith(
        const ImportProgress(
          stage: 'export',
          message: '正在打包「RSV」（80 / 100）…',
          percent: 80,
          fileIndex: 3,
          totalFiles: 4,
          fileName: 'RSV',
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('正在导出'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);

    await tester.pumpWidget(
      buildWith(
        const ImportProgress(
          stage: 'done',
          message: '',
          percent: 100,
          done: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('import-progress-banner')), findsNothing);
  });
}

Widget _startApp(
  GameStatus? status, {
  Future<void> Function()? onRefresh,
  void Function(int tabIndex, {String? modFilter})? onNavigate,
}) {
  return MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
      body: StartPage(
        status: status,
        mods: const [],
        launching: false,
        progress: null,
        onLaunch: () {},
        onRefresh: onRefresh ?? () async {},
        onNavigate: onNavigate ?? (_, {modFilter}) {},
      ),
    ),
  );
}

Finder _cardWithLabel(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(GlassSurfaceCard),
);

void _expectCleanCopy() {
  expect(
    find.textContaining(RegExp(r'正版|免\s*Root|使用权限|Shizuku|所有文件访问')),
    findsNothing,
  );
}
