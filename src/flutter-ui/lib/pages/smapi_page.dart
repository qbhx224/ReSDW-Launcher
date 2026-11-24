import 'dart:async';
import 'package:flutter/material.dart';
import '../bridge/native_bridge.dart';
import '../models/models.dart';
import '../widgets/md3_components.dart';
import 'screen_key_page.dart';

class SmapiPage extends StatelessWidget {
  final GameStatus? status;
  final List<ModFixPlugin> modFixes;
  final LauncherSettings settings;
  final DiagnosticsSnapshot? diag;
  final bool smapiUpdateAvailable;
  final String latestSmapiVersion;
  final int pluginUpdateCount;
  final Future<void> Function() onRefresh;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final void Function(String msg) onToast;

  const SmapiPage({
    super.key,
    required this.status,
    required this.modFixes,
    required this.settings,
    required this.diag,
    this.smapiUpdateAvailable = false,
    this.latestSmapiVersion = '',
    this.pluginUpdateCount = 0,
    required this.onRefresh,
    required this.onSaveSettings,
    required this.onToast,
  });

  Future<void> _resetClone(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重新准备游戏文件'),
        content: const Text(
          '将重新提取游戏本体与 SMAPI 文件，适合解决更新游戏后进不去或文件损坏的情况。你的模组和存档完全不会丢失。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认修复')),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('resetCloneState');
      onToast('已重置完成，下次启动游戏时会自动重新准备');
      await onRefresh();
    } catch (e) {
      onToast('操作失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabledFixes = modFixes.where((f) => f.enabled).length;
    ModFixPlugin? screenKeyPlugin;
    for (final f in modFixes) {
      if (f.configEditor == 'screen_key_overlay') {
        screenKeyPlugin = f;
        break;
      }
    }
    final errCount = diag?.errorCount ?? 0;
    final warnCount = diag?.warnCount ?? 0;
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const headerContentHeight = 82.0;

    return Stack(
      children: [
        ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(20, topPad + headerContentHeight + 6, 20, bottomPad + 44),
          children: [
            // Core status hero glass card with online download & local ZIP import
            _SmapiCoreHeroCard(
              status: status,
              enabledFixes: enabledFixes,
              totalFixes: modFixes.length,
              smapiUpdateAvailable: smapiUpdateAvailable,
              latestSmapiVersion: latestSmapiVersion,
              onResetClone: () => _resetClone(context),
              onRefresh: onRefresh,
              onToast: onToast,
            ),
          const SizedBox(height: 14),

          if (screenKeyPlugin != null) ...[
            _HubTile(
              icon: Icons.keyboard_alt_outlined,
              iconBg: cs.primaryContainer,
              iconFg: cs.onPrimaryContainer,
              title: screenKeyPlugin.name.isNotEmpty ? screenKeyPlugin.name : '屏幕快捷键',
              subtitle: screenKeyPlugin.enabled
                  ? '自定义游戏内悬浮按键与预设方案'
                  : '插件当前已关闭，开启后在游戏内生效',
              onTap: () {
                NativeBridge.instance.haptic();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ScreenKeyPage(onToast: onToast),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          _HubTile(
            icon: Icons.build_circle_outlined,
            iconBg: cs.secondaryContainer,
            iconFg: cs.onSecondaryContainer,
            title: '模组兼容补丁',
            subtitle: modFixes.isEmpty
                ? '前往下载中心挑选或导入手机端适配补丁'
                : '已开启 $enabledFixes / ${modFixes.length} 个 · 支持在线下载',
            showBadge: pluginUpdateCount > 0,
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _ModFixesSubPage(
                    initialFixes: modFixes,
                    initialPluginUpdateCount: pluginUpdateCount,
                    onRefresh: onRefresh,
                    onToast: onToast,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _HubTile(
            icon: Icons.tune_rounded,
            iconBg: cs.secondaryContainer,
            iconFg: cs.onSecondaryContainer,
            title: '流畅度与兼容设置',
            subtitle: '防卡顿优化、启动检查与机型适配',
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _RuntimePatchesSubPage(
                    initialSettings: settings,
                    onSaveSettings: onSaveSettings,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _HubTile(
            icon: Icons.article_outlined,
            iconBg: errCount > 0 ? cs.errorContainer : cs.tertiaryContainer,
            iconFg: errCount > 0 ? cs.onErrorContainer : cs.onTertiaryContainer,
            title: '运行日志与排错',
            subtitle: errCount > 0 || warnCount > 0
                ? '发现 $errCount 条错误 · $warnCount 条提醒'
                : '查看运行记录，闪退时可一键求助',
            onTap: () {
              NativeBridge.instance.haptic();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _LogsSubPage(
                    initialDiag: diag,
                    onToast: onToast,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: PinnedBlurHeader(
          child: const ScreenHeader(
            title: 'SMAPI',
            subtitle: '兼容补丁、运行选项与问题排查',
          ),
        ),
      ),
    ],
  );
  }
}

class _SmapiCoreHeroCard extends StatefulWidget {
  final GameStatus? status;
  final int enabledFixes;
  final int totalFixes;
  final bool smapiUpdateAvailable;
  final String latestSmapiVersion;
  final VoidCallback onResetClone;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _SmapiCoreHeroCard({
    required this.status,
    required this.enabledFixes,
    required this.totalFixes,
    this.smapiUpdateAvailable = false,
    this.latestSmapiVersion = '',
    required this.onResetClone,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_SmapiCoreHeroCard> createState() => _SmapiCoreHeroCardState();
}

class _SmapiCoreHeroCardState extends State<_SmapiCoreHeroCard> {
  bool _checking = false;
  bool _downloading = false;
  int _progress = 0;
  String _progressMsg = '';
  StreamSubscription<NativeEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = NativeBridge.instance.events.listen((ev) {
      if (ev.name == 'downloadProgress' && ev.payload['targetId'] == 'smapi' && mounted) {
        setState(() {
          _progress = (ev.payload['percent'] as num?)?.toInt() ?? _progress;
          _progressMsg = (ev.payload['message'] ?? '').toString();
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _checkAndUpdateSmapi() async {
    if (_checking || _downloading) return;
    NativeBridge.instance.haptic();
    final smapiInstalled = widget.status?.smapiInstalled == true;

    setState(() {
      _checking = true;
      _progressMsg = '正在检查云端版本...';
    });

    OnlineSmapiInfo? remoteSmapi;
    try {
      final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': true});
      if (raw is Map) {
        final reg = OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
        remoteSmapi = reg.smapi;
      }
    } catch (e) {
      widget.onToast('检查更新失败：$e');
      if (mounted) {
        setState(() {
          _checking = false;
          _progressMsg = '';
        });
      }
      return;
    } finally {
      if (mounted) setState(() => _checking = false);
    }

    if (!mounted) return;
    if (remoteSmapi == null || remoteSmapi.version.isEmpty) {
      widget.onToast('未能获取云端 SMAPI 版本信息');
      return;
    }

    final sizeStr = _fmtSize(remoteSmapi.sizeBytes);
    final sizeLabel = sizeStr.isNotEmpty ? '（$sizeStr）' : '';

    // Not installed yet -> confirm cloud version and download
    if (!smapiInstalled || remoteSmapi.status == 'not_installed') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('下载 SMAPI 核心'),
          content: Text(
            '即将从云端下载最新 SMAPI v${remoteSmapi!.version}$sizeLabel 并自动安装。'
            '${remoteSmapi.changelog.isNotEmpty ? '\n\n更新说明：${remoteSmapi.changelog}' : ''}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('立即下载')),
          ],
        ),
      );
      if (ok == true) await _downloadLatestSmapi();
      return;
    }

    // Already up to date -> inform user, do NOT download automatically
    if (remoteSmapi.status == 'up_to_date') {
      final reinstall = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('已是最新版本'),
          content: Text(
            '当前 SMAPI 核心 v${remoteSmapi!.installedVersion.isNotEmpty ? remoteSmapi.installedVersion : remoteSmapi.version} 已是云端最新版本（v${remoteSmapi.version}），无需更新。',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('重新下载')),
            FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('知道了')),
          ],
        ),
      );
      if (reinstall == true) await _downloadLatestSmapi();
      return;
    }

    // Newer cloud version available -> show version diff and let user confirm
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('发现新版 SMAPI'),
        content: Text(
          '当前版本：v${remoteSmapi!.installedVersion}\n'
          '云端最新：v${remoteSmapi.version}$sizeLabel'
          '${remoteSmapi.changelog.isNotEmpty ? '\n\n更新说明：\n${remoteSmapi.changelog}' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('暂不更新')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('立即更新')),
        ],
      ),
    );
    if (confirm == true) await _downloadLatestSmapi();
  }

  Future<void> _downloadLatestSmapi() async {
    if (_downloading) return;
    NativeBridge.instance.haptic('confirm');
    setState(() {
      _downloading = true;
      _progress = 5;
      _progressMsg = '正在连接下载线路...';
    });
    try {
      final res = await NativeBridge.instance.call('installOnlineSmapi');
      final ver = res is Map ? (res['version'] ?? '').toString() : '';
      widget.onToast(ver.isNotEmpty ? '已安装最新 SMAPI v$ver' : 'SMAPI 下载安装完成');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('下载失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _progress = 0;
          _progressMsg = '';
        });
      }
    }
  }

  Future<void> _importLocalSmapi() async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('pickAndImportSmapi');
    } catch (e) {
      widget.onToast('无法打开文件选择器：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = widget.status;
    final smapiInstalled = status?.smapiInstalled == true;
    final badgeText = !smapiInstalled
        ? '未安装'
        : (status?.cloneReady == true ? '已就绪' : '已安装');
    final badgeBg = !smapiInstalled
        ? cs.errorContainer
        : (status?.cloneReady == true ? cs.primaryContainer : cs.secondaryContainer);
    final badgeFg = !smapiInstalled
        ? cs.onErrorContainer
        : (status?.cloneReady == true ? cs.onPrimaryContainer : cs.onSecondaryContainer);

    return GlassSurfaceCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.memory_rounded, color: cs.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (status?.smapiVersion ?? '').isNotEmpty
                          ? 'SMAPI v${status!.smapiVersion}'
                          : 'SMAPI 模组核心',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      smapiInstalled ? '支持在线升级或导入本地压缩包' : '请先在线下载最新版或导入 ZIP',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: badgeFg),
                ),
              ),
            ],
          ),
          if (_downloading) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _progressMsg.isNotEmpty ? _progressMsg : '正在下载最新 SMAPI...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: cs.primary),
                  ),
                ),
                Text(
                  '$_progress%',
                  style: TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: cs.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (_progress.clamp(3, 100)) / 100.0, minHeight: 6),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          InfoLine(
            label: '游戏版本',
            value: status?.gameInstalled == true ? status!.gameVersion : '未检测到',
          ),
          InfoLine(
            label: '手机适配补丁',
            value: '${widget.enabledFixes} / ${widget.totalFixes} 已开启',
          ),
          InfoLine(
            label: '系统版本接口',
            value: status != null ? 'Android (API ${status.androidApi})' : '-',
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SmapiActionTile(
                  icon: smapiInstalled
                      ? Icons.system_update_alt_rounded
                      : Icons.cloud_download_outlined,
                  label: _checking
                      ? '检查中...'
                      : !smapiInstalled
                          ? '下载核心'
                          : (widget.smapiUpdateAvailable ? '有新版本' : '检查更新'),
                  emphasized: true,
                  prominent: !smapiInstalled,
                  showBadge: smapiInstalled && widget.smapiUpdateAvailable,
                  disabled: _checking || _downloading,
                  onTap: _checkAndUpdateSmapi,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SmapiActionTile(
                  icon: Icons.folder_zip_outlined,
                  label: '导入 ZIP',
                  disabled: _checking || _downloading,
                  onTap: _importLocalSmapi,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SmapiActionTile(
                  icon: Icons.build_outlined,
                  label: '修复文件',
                  disabled: _checking || _downloading,
                  onTap: widget.onResetClone,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmapiActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool emphasized;
  final bool prominent;
  final bool showBadge;
  final bool disabled;
  final VoidCallback onTap;

  const _SmapiActionTile({
    required this.icon,
    required this.label,
    this.emphasized = false,
    this.prominent = false,
    this.showBadge = false,
    this.disabled = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLiquid = LiquidStyleScope.of(context);

    final Color bg;
    final Color fg;
    if (prominent) {
      bg = isLiquid ? cs.primary.withValues(alpha: isDark ? 0.88 : 0.92) : cs.primary;
      fg = cs.onPrimary;
    } else if (emphasized) {
      bg = isLiquid
          ? cs.primaryContainer.withValues(alpha: isDark ? 0.50 : 0.68)
          : cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else {
      bg = isLiquid
          ? (isDark
              ? cs.surfaceContainerHighest.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.62))
          : cs.surfaceContainerHigh;
      fg = cs.onSurface;
    }

    final inner = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              showBadge
                  ? Badge(
                      smallSize: 7,
                      child: Icon(icon, size: 20, color: fg),
                    )
                  : Icon(icon, size: 20, color: fg),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!isLiquid) {
      return Opacity(
        opacity: disabled ? 0.45 : 1.0,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: inner,
        ),
      );
    }

    final sheenTop = prominent
        ? Colors.white.withValues(alpha: 0.16)
        : (isDark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.44));
    final sheenBottom = Colors.white.withValues(alpha: 0.02);
    final rim = prominent
        ? Colors.white.withValues(alpha: 0.28)
        : emphasized
            ? (isDark
                ? cs.primary.withValues(alpha: 0.32)
                : Colors.white.withValues(alpha: 0.88))
            : (isDark
                ? Colors.white.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.90));

    return Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(sheenTop, bg),
              Color.alphaBlend(sheenBottom, bg),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: rim, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: inner,
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final bool showBadge;
  final VoidCallback onTap;

  const _HubTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.showBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconFg, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (showBadge) ...[
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: cs.error,
                shape: BoxShape.circle,
              ),
            ),
          ],
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _ModFixesSubPage extends StatefulWidget {
  final List<ModFixPlugin> initialFixes;
  final int initialPluginUpdateCount;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _ModFixesSubPage({
    required this.initialFixes,
    this.initialPluginUpdateCount = 0,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_ModFixesSubPage> createState() => _ModFixesSubPageState();
}

class _ModFixesSubPageState extends State<_ModFixesSubPage> {
  late List<ModFixPlugin> _fixes;
  StreamSubscription<NativeEvent>? _eventSub;

  int _tab = 0; // 0 = 已安装, 1 = 在线下载中心
  OnlineRegistryData? _registry;
  bool _loadingOnline = false;
  bool _checkingUpdates = false;
  String? _onlineError;
  final Map<String, int> _downloadingPct = {};
  bool _batchInstalling = false;

  @override
  void initState() {
    super.initState();
    _fixes = List.of(widget.initialFixes);
    _eventSub = NativeBridge.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'refresh') {
        _reload(syncParent: false);
      } else if (ev.name == 'downloadProgress') {
        final targetId = (ev.payload['targetId'] ?? '').toString();
        final pct = (ev.payload['percent'] as num?)?.toInt() ?? 0;
        final done = ev.payload['done'] == true;
        if (targetId.isNotEmpty && targetId != 'smapi') {
          setState(() {
            if (done) {
              _downloadingPct.remove(targetId);
            } else {
              _downloadingPct[targetId] = pct;
            }
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _reload({bool syncParent = true}) async {
    final raw = await NativeBridge.instance.call('getModFixes');
    if (raw is List && mounted) {
      setState(() {
        _fixes = raw
            .whereType<Map>()
            .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });
    }
    if (_registry != null) {
      _loadOnlineRegistry(force: false);
    }
    if (syncParent) await widget.onRefresh();
  }

  Future<void> _loadOnlineRegistry({bool force = false, bool refreshLocal = false}) async {
    setState(() {
      _loadingOnline = true;
      _onlineError = null;
    });
    try {
      final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': force});
      if (raw is Map && mounted) {
        setState(() {
          _registry = OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
        });
      }
      if (refreshLocal) {
        final localRaw = await NativeBridge.instance.call('getModFixes');
        if (localRaw is List && mounted) {
          setState(() {
            _fixes = localRaw
                .whereType<Map>()
                .map((e) => ModFixPlugin.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _onlineError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingOnline = false);
    }
  }

  Future<void> _installOnlinePlugin(OnlinePluginItem item) async {
    if (_downloadingPct.containsKey(item.id)) return;
    NativeBridge.instance.haptic('confirm');

    // If plugin is already installed, verify latest cloud version before downloading
    if (item.installed) {
      try {
        final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': true});
        if (raw is Map && mounted) {
          final reg = OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
          setState(() => _registry = reg);
          final latest = reg.plugins.where((p) => p.id.toLowerCase() == item.id.toLowerCase()).firstOrNull;
          if (latest != null && latest.status == 'up_to_date') {
            widget.onToast('「${item.name}」已是最新版 (v${latest.version})');
            return;
          }
        }
      } catch (_) {}
    }

    setState(() => _downloadingPct[item.id] = 5);
    try {
      await NativeBridge.instance.call('installOnlineModFix', {'pluginId': item.id});
      widget.onToast(item.status == 'update_available' ? '已更新「${item.name}」' : '已安装「${item.name}」');
      await _reload();
      await _loadOnlineRegistry(force: false);
    } catch (e) {
      widget.onToast('下载「${item.name}」失败：$e');
    } finally {
      if (mounted) setState(() => _downloadingPct.remove(item.id));
    }
  }

  Future<void> _checkPluginUpdates() async {
    if (_checkingUpdates || _batchInstalling) return;
    NativeBridge.instance.haptic();
    setState(() => _checkingUpdates = true);
    OnlineRegistryData? reg;
    try {
      final raw = await NativeBridge.instance.call('fetchOnlineRegistry', {'forceRefresh': true});
      if (raw is Map && mounted) {
        reg = OnlineRegistryData.fromJson(Map<String, dynamic>.from(raw));
        setState(() => _registry = reg);
      }
    } catch (e) {
      widget.onToast('检查更新失败：$e');
      if (mounted) setState(() => _checkingUpdates = false);
      return;
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }

    if (!mounted || reg == null) return;
    final updatable = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    if (updatable.isEmpty) {
      widget.onToast('已安装的 ${_fixes.length} 个补丁均已是最新版本');
      return;
    }

    final lines = updatable
        .map((p) => '· ${p.name.isNotEmpty ? p.name : p.id}：v${p.installedVersion} → v${p.version}')
        .join('\n');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('发现 ${updatable.length} 个补丁可更新'),
        content: SingleChildScrollView(child: Text(lines)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('暂不更新')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('立即更新 (${updatable.length})'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _installBatch(updatable, isUpdateOnly: true);
    }
  }

  Future<void> _installBatch(List<OnlinePluginItem> targets, {bool isUpdateOnly = false}) async {
    if (targets.isEmpty || _batchInstalling) return;
    NativeBridge.instance.haptic('confirm');
    setState(() => _batchInstalling = true);
    int okCount = 0;
    try {
      for (final item in targets) {
        if (!mounted) break;
        setState(() => _downloadingPct[item.id] = 5);
        try {
          await NativeBridge.instance.call('installOnlineModFix', {'pluginId': item.id});
          okCount++;
        } catch (e) {
          widget.onToast('「${item.name}」${isUpdateOnly ? '更新' : '安装'}失败：$e');
        } finally {
          if (mounted) setState(() => _downloadingPct.remove(item.id));
        }
      }
      widget.onToast('已完成 $okCount / ${targets.length} 个兼容补丁${isUpdateOnly ? '更新' : '安装'}');
      await _reload();
      await _loadOnlineRegistry(force: false);
    } finally {
      if (mounted) setState(() => _batchInstalling = false);
    }
  }

  static String _fmtSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _toggle(ModFixPlugin item, bool val) async {
    NativeBridge.instance.haptic();
    setState(() {
      _fixes = _fixes
          .map((f) => f.id == item.id
              ? ModFixPlugin(
                  id: f.id,
                  name: f.name,
                  description: f.description,
                  targetModId: f.targetModId,
                  version: f.version,
                  enabled: val,
                  configurable: f.configurable,
                  configEditor: f.configEditor,
                  hotReload: f.hotReload,
                )
              : f)
          .toList();
    });
    try {
      await NativeBridge.instance.call('toggleModFix', {'id': item.id, 'enable': val});
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('切换插件失败：$e');
      await _reload();
    }
  }

  Future<void> _openPluginSettings(ModFixPlugin item) async {
    NativeBridge.instance.haptic();
    if (item.configEditor == 'screen_key_overlay') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ScreenKeyPage(onToast: widget.onToast)),
      );
      return;
    }

    try {
      final raw = await NativeBridge.instance.call('getPluginConfig', {'pluginId': item.id});
      if (!mounted || raw is! Map) return;
      final payload = Map<String, dynamic>.from(raw);
      final cfg = payload['config'] is Map
          ? Map<String, dynamic>.from(payload['config'] as Map)
          : <String, dynamic>{};
      final schema = (payload['schema'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final hotReload = payload['hotReload'] == true || item.hotReload;
      if (schema.isEmpty) {
        widget.onToast('此插件暂无可调整的配置项');
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => _PluginConfigSheet(
          plugin: item,
          hotReload: hotReload,
          schema: schema,
          initialConfig: cfg,
          onSaved: () => widget.onToast('已保存「${item.name}」设置'),
          onError: widget.onToast,
        ),
      );
    } catch (e) {
      widget.onToast('读取补丁设置失败：$e');
    }
  }

  Future<void> _deletePlugin(ModFixPlugin item) async {
    final displayName = item.name.isNotEmpty ? item.name : item.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('卸载兼容补丁'),
        content: Text('确定卸载「$displayName」吗？该插件的配置及关联数据（如快存备份或快捷键预设）也会一并清理，不会影响你的模组与主存档。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('卸载'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('deleteModFix', {'id': item.id});
      widget.onToast('已卸载「$displayName」');
      await _reload();
    } catch (e) {
      widget.onToast('卸载失败：$e');
    }
  }

  Future<void> _importPlugin() async {
    NativeBridge.instance.haptic('confirm');
    try {
      await NativeBridge.instance.call('pickAndImportModFix');
    } catch (e) {
      widget.onToast('无法打开文件选择器：$e');
    }
  }

  void _switchTab(int next) {
    NativeBridge.instance.haptic();
    setState(() => _tab = next);
    if (next == 1 && !_loadingOnline) {
      _loadOnlineRegistry(force: true, refreshLocal: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('模组兼容补丁', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            if (_tab == 0 && _fixes.isNotEmpty) ...[
              HeaderActionButton(
                icon: Icons.system_update_alt_rounded,
                tooltip: '检查已安装补丁更新',
                showBadge: (_registry != null
                        ? _registry!.plugins.where((p) => p.installed && p.status == 'update_available').length
                        : widget.initialPluginUpdateCount) >
                    0,
                onPressed: (_checkingUpdates || _batchInstalling) ? null : _checkPluginUpdates,
              ),
              const SizedBox(width: 8),
            ],
            if (_tab == 1) ...[
              HeaderActionButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新在线列表',
                onPressed: _loadingOnline ? null : () => _loadOnlineRegistry(force: true, refreshLocal: true),
              ),
              const SizedBox(width: 8),
            ],
            HeaderActionButton(
              icon: Icons.add_rounded,
              tooltip: '本地导入补丁 ZIP',
              onPressed: _importPlugin,
            ),
            const SizedBox(width: 14),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      icon: const Icon(Icons.inventory_2_outlined, size: 17),
                      label: Text('已安装 (${_fixes.length})'),
                    ),
                    const ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.cloud_download_outlined, size: 17),
                      label: Text('在线下载中心'),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => _switchTab(s.first),
                ),
              ),
            ),
            Expanded(
              child: _tab == 0 ? _buildInstalledTab(cs) : _buildOnlineTab(cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstalledTab(ColorScheme cs) {
    if (_fixes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EmptyStateCard(
              icon: Icons.build_circle_outlined,
              title: '暂未安装兼容补丁',
              subtitle: '前往「在线下载中心」自由挑选需要的补丁，或点击右上角 + 号导入本地压缩包。',
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _switchTab(1),
              icon: const Icon(Icons.cloud_download_outlined, size: 18),
              label: const Text('前往在线下载中心'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        itemCount: _fixes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final f = _fixes[i];
          final displayName = f.name.isNotEmpty ? f.name : f.id;
          return GlassSurfaceCard(
            lightweight: true,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LetterAvatar(letter: displayName, active: f.enabled),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                      if (f.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          f.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                if (f.configurable)
                  IconButton(
                    onPressed: () => _openPluginSettings(f),
                    icon: Icon(Icons.tune_rounded, size: 19, color: cs.primary),
                    tooltip: '配置此补丁',
                    visualDensity: VisualDensity.compact,
                  ),
                IconButton(
                  onPressed: () => _deletePlugin(f),
                  icon: Icon(Icons.delete_outline_rounded, size: 19, color: cs.onSurfaceVariant),
                  tooltip: '卸载此补丁',
                  visualDensity: VisualDensity.compact,
                ),
                Transform.scale(
                  scale: 0.84,
                  child: Switch(
                    value: f.enabled,
                    onChanged: (v) => _toggle(f, v),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildOnlineTab(ColorScheme cs) {
    if (_loadingOnline && _registry == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('正在获取在线补丁清单...'),
          ],
        ),
      );
    }

    if (_onlineError != null && _registry == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyStateCard(
              icon: Icons.cloud_off_rounded,
              title: '无法连接补丁仓库',
              subtitle: _onlineError!,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _loadOnlineRegistry(force: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('重试连接'),
            ),
          ],
        ),
      );
    }

    final reg = _registry;
    if (reg == null || reg.plugins.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: EmptyStateCard(
          icon: Icons.cloud_queue_rounded,
          title: '在线清单暂无可用补丁',
          subtitle: '请稍后下拉刷新重试。',
        ),
      );
    }

    final updatableList = reg.plugins.where((p) => p.installed && p.status == 'update_available').toList();
    final missingList = reg.plugins.where((p) => !p.installed).toList();

    return RefreshIndicator(
      onRefresh: () => _loadOnlineRegistry(force: true, refreshLocal: true),
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 15, color: cs.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '线路：${reg.activeMirrorName.isNotEmpty ? reg.activeMirrorName : '自动'} · ${reg.plugins.length} 个',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
              if (updatableList.isNotEmpty)
                TextButton.icon(
                  onPressed: _batchInstalling ? null : () => _installBatch(updatableList, isUpdateOnly: true),
                  icon: _batchInstalling
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.system_update_alt_rounded, size: 16),
                  label: Text(_batchInstalling ? '更新中...' : '一键更新 (${updatableList.length})'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                )
              else if (missingList.isNotEmpty)
                TextButton.icon(
                  onPressed: _batchInstalling ? null : () => _installBatch(missingList),
                  icon: _batchInstalling
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_for_offline_outlined, size: 16),
                  label: Text(_batchInstalling ? '安装中...' : '全部安装 (${missingList.length})'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in reg.plugins) ...[
            _buildOnlinePluginCard(cs, item),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildOnlinePluginCard(ColorScheme cs, OnlinePluginItem item) {
    final pct = _downloadingPct[item.id];
    final isDownloading = pct != null;
    final sizeText = _fmtSize(item.sizeBytes);
    final metaLine = item.status == 'update_available' && item.installedVersion.isNotEmpty
        ? 'v${item.installedVersion} → v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}'
        : 'v${item.version}${sizeText.isNotEmpty ? ' · $sizeText' : ''}';

    return GlassSurfaceCard(
      lightweight: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LetterAvatar(letter: item.name.isNotEmpty ? item.name : item.id, active: item.installed),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name.isNotEmpty ? item.name : item.id,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaLine,
                      style: TextStyle(fontSize: 11, color: cs.primary, fontWeight: FontWeight.w600),
                    ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.4),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isDownloading)
                SizedBox(
                  width: 58,
                  child: Center(
                    child: Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                      ),
                    ),
                  ),
                )
              else if (item.status == 'up_to_date')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded, size: 14, color: cs.onSurfaceVariant),
                      const SizedBox(width: 3),
                      Text(
                        '已安装',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                )
              else if (item.status == 'update_available')
                FilledButton(
                  onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('更新', style: TextStyle(fontSize: 12.5)),
                )
              else
                FilledButton.tonal(
                  onPressed: _batchInstalling ? null : () => _installOnlinePlugin(item),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('下载', style: TextStyle(fontSize: 12.5)),
                ),
            ],
          ),
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (pct.clamp(5, 100)) / 100.0, minHeight: 5),
            ),
          ],
        ],
      ),
    );
  }
}

class _RuntimePatchesSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;

  const _RuntimePatchesSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
  });

  @override
  State<_RuntimePatchesSubPage> createState() => _RuntimePatchesSubPageState();
}

class _RuntimePatchesSubPageState extends State<_RuntimePatchesSubPage> {
  late LauncherSettings _s;

  @override
  void initState() {
    super.initState();
    _s = widget.initialSettings;
  }

  Future<void> _update(LauncherSettings next) async {
    NativeBridge.instance.haptic();
    setState(() => _s = next);
    await widget.onSaveSettings(next);
  }

  @override
  Widget build(BuildContext context) {
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('流畅度与兼容设置', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('加载防卡顿优化', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('分散大型模组加载压力，减少切图和游玩时的掉帧'),
                    value: _s.enable8msBudgetPatch,
                    onChanged: (v) => _update(_s.copyWith(enable8msBudgetPatch: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('减少后台日志开销', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('过滤多余调试记录，降低手机发热与卡顿'),
                    value: _s.enableAdbLogThrottle,
                    onChanged: (v) => _update(_s.copyWith(enableAdbLogThrottle: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('启动前检查模组问题', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('进游戏前自动排查缺少前置或重复安装的模组'),
                    value: _s.enableLaunchPreflight,
                    onChanged: (v) => _update(_s.copyWith(enableLaunchPreflight: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('横屏显示防卡死', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('避免部分新系统手机在旋转屏幕时画面卡住'),
                    value: _s.enableGameThreadOrientation,
                    onChanged: (v) => _update(_s.copyWith(enableGameThreadOrientation: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('游戏内显示帧率与内存', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('在游戏画面右上角显示实时帧率（FPS）与内存占用'),
                    value: _s.enableMemoryOverlay,
                    onChanged: (v) => _update(_s.copyWith(enableMemoryOverlay: v)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogsSubPage extends StatefulWidget {
  final DiagnosticsSnapshot? initialDiag;
  final void Function(String msg) onToast;

  const _LogsSubPage({
    required this.initialDiag,
    required this.onToast,
  });

  @override
  State<_LogsSubPage> createState() => _LogsSubPageState();
}

class _LogsSubPageState extends State<_LogsSubPage> {
  final _searchCtrl = TextEditingController();
  DiagnosticsSnapshot? _diag;
  String _level = 'all';
  List<LogLine> _lines = const [];
  int _errorCount = 0;
  int _warnCount = 0;
  int _matchedLines = 0;
  int _totalLines = 0;
  bool _loading = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _diag = widget.initialDiag;
    _lines = const [LogLine(text: '正在读取 SMAPI 日志...', level: 'info')];
    _errorCount = widget.initialDiag?.errorCount ?? 0;
    _warnCount = widget.initialDiag?.warnCount ?? 0;
    _refreshLogs();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshLogs() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        NativeBridge.instance.call('getDiagnostics'),
        NativeBridge.instance.call('analyzeLog', {
          'keyword': _searchCtrl.text.trim(),
          'levelFilter': _level,
        }),
      ]);
      if (!mounted) return;
      final diagRaw = results[0];
      final logRaw = results[1];
      setState(() {
        if (diagRaw is Map) {
          _diag = DiagnosticsSnapshot.fromJson(Map<String, dynamic>.from(diagRaw));
        }
        if (logRaw is Map) {
          final rawLines = logRaw['lines'];
          if (rawLines is List && rawLines.isNotEmpty) {
            _lines = rawLines
                .whereType<Map>()
                .map((e) => LogLine.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          } else {
            final text = (logRaw['filteredText'] ?? '').toString();
            _lines = text.isEmpty
                ? const [LogLine(text: '(无匹配日志行)', level: 'info')]
                : text.split('\n').map((t) => LogLine(text: t, level: 'info')).toList();
          }
          _errorCount = (logRaw['errorCount'] as num?)?.toInt() ?? _diag?.errorCount ?? 0;
          _warnCount = (logRaw['warnCount'] as num?)?.toInt() ?? _diag?.warnCount ?? 0;
          _matchedLines = (logRaw['matchedLines'] as num?)?.toInt() ?? _lines.length;
          _totalLines = (logRaw['totalLines'] as num?)?.toInt() ?? _lines.length;
        }
      });
    } catch (e) {
      widget.onToast('读取日志失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyReport() async {
    NativeBridge.instance.haptic('confirm');
    final report = _diag?.redactedReport ?? _lines.map((l) => l.text).join('\n');
    try {
      await NativeBridge.instance.call('copyText', {'text': report});
      widget.onToast('已复制排错信息，可直接发给他人求助');
    } catch (e) {
      widget.onToast('复制失败：$e');
    }
  }

  Future<void> _copyLine(String line) async {
    NativeBridge.instance.haptic();
    try {
      await NativeBridge.instance.call('copyText', {'text': line});
      widget.onToast('已复制该行记录');
    } catch (_) {}
  }

  Future<void> _uploadSmapiIo() async {
    setState(() => _uploading = true);
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('uploadLog');
      final url = res is Map ? res['url']?.toString() : null;
      widget.onToast(url != null ? '已生成并复制链接：$url' : '上传完成');
    } catch (e) {
      widget.onToast('生成日志链接失败：$e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  static ({Color fg, Color? bg, FontWeight weight}) _styleForLevel(
    String level,
    ColorScheme cs,
    bool isDark,
  ) {
    switch (level) {
      case 'error':
        return (
          fg: cs.error,
          bg: cs.errorContainer.withValues(alpha: isDark ? 0.34 : 0.48),
          weight: FontWeight.w600,
        );
      case 'warn':
        final amber = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
        return (
          fg: amber,
          bg: amber.withValues(alpha: isDark ? 0.14 : 0.12),
          weight: FontWeight.w600,
        );
      case 'trace':
        return (
          fg: cs.onSurfaceVariant.withValues(alpha: 0.72),
          bg: null,
          weight: FontWeight.w400,
        );
      default:
        return (
          fg: cs.onSurface,
          bg: null,
          weight: FontWeight.w500,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLiquid = LiquidStyleScope.of(context);
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('运行日志与排错', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              onPressed: _loading ? null : _refreshLogs,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新记录',
            ),
          ],
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Row(
              children: [
                _Pill(
                  label: '错误 $_errorCount',
                  bg: _errorCount > 0 ? cs.errorContainer : cs.surfaceContainerHighest,
                  fg: _errorCount > 0 ? cs.onErrorContainer : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                _Pill(
                  label: '提醒 $_warnCount',
                  bg: _warnCount > 0
                      ? (isDark ? const Color(0xFF4D3800) : const Color(0xFFFFEDC2))
                      : cs.surfaceContainerHighest,
                  fg: _warnCount > 0
                      ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E))
                      : cs.onSurfaceVariant,
                ),
                const Spacer(),
                if (_totalLines > 0)
                  Text(
                    '$_matchedLines / $_totalLines 行',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _copyReport,
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('复制排错信息'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _uploading ? null : _uploadSmapiIo,
                    icon: _uploading
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 17),
                    label: Text(_uploading ? '生成中...' : '生成分享链接'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            GlassSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _refreshLogs(),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: '搜索模组名或报错关键词...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      _refreshLogs();
                    },
                    icon: const Icon(Icons.clear_rounded, size: 19),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    ('all', '全部'),
                    ('problems', '错误与提醒'),
                    ('error', '仅错误'),
                    ('warn', '仅提醒'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(entry.$2),
                        selected: _level == entry.$1,
                        onSelected: (_) {
                          NativeBridge.instance.haptic();
                          setState(() => _level = entry.$1);
                          _refreshLogs();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Virtualized color-coded monospace log viewer (120Hz silky even at 120KB)
            GlassSurfaceCard(
              padding: const EdgeInsets.all(10),
              borderRadius: 20,
              tintColor: isLiquid
                  ? (isDark
                      ? cs.surfaceContainerLowest.withValues(alpha: 0.72)
                      : Colors.white.withValues(alpha: 0.78))
                  : cs.surfaceContainerLowest,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
                    child: Row(
                      children: [
                        Text(
                          '最新运行日志',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '长按任意行可复制',
                          style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 360,
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            itemCount: _lines.length,
                            itemBuilder: (context, idx) {
                              final line = _lines[idx];
                              final style = _styleForLevel(line.level, cs, isDark);
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onLongPress: () => _copyLine(line.text),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                  decoration: style.bg != null
                                      ? BoxDecoration(
                                          color: style.bg,
                                          borderRadius: BorderRadius.circular(5),
                                        )
                                      : null,
                                  child: Text(
                                    line.text,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.2,
                                      height: 1.42,
                                      fontWeight: style.weight,
                                      color: style.fg,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_diag != null) ...[
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('最近异常记录', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    SelectableText(
                      _diag!.crashSummary,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('上次闪退原因',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    SelectableText(
                      _diag!.exitReasons.isEmpty ? '暂无记录' : _diag!.exitReasons,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PluginConfigSheet extends StatefulWidget {
  final ModFixPlugin plugin;
  final bool hotReload;
  final List<Map<String, dynamic>> schema;
  final Map<String, dynamic> initialConfig;
  final VoidCallback onSaved;
  final void Function(String msg) onError;

  const _PluginConfigSheet({
    required this.plugin,
    required this.hotReload,
    required this.schema,
    required this.initialConfig,
    required this.onSaved,
    required this.onError,
  });

  @override
  State<_PluginConfigSheet> createState() => _PluginConfigSheetState();
}

class _PluginConfigSheetState extends State<_PluginConfigSheet> {
  late Map<String, dynamic> _cfg;
  final Map<String, TextEditingController> _textCtrls = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cfg = Map<String, dynamic>.from(widget.initialConfig);
    for (final field in widget.schema) {
      final key = (field['key'] ?? '').toString();
      final type = (field['type'] ?? '').toString().toLowerCase();
      if (key.isEmpty) continue;
      if (type == 'string' || ((type == 'int' || type == 'double' || type == 'number') && (field['min'] == null || field['max'] == null))) {
        _textCtrls[key] = TextEditingController(text: (_cfg[key] ?? field['default'] ?? '').toString());
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      for (final field in widget.schema) {
        final key = (field['key'] ?? '').toString();
        final ctrl = _textCtrls[key];
        if (ctrl == null) continue;
        final type = (field['type'] ?? '').toString().toLowerCase();
        if (type == 'int') {
          final parsed = int.tryParse(ctrl.text.trim());
          if (parsed != null) _cfg[key] = parsed;
        } else if (type == 'double' || type == 'number') {
          final parsed = double.tryParse(ctrl.text.trim());
          if (parsed != null) _cfg[key] = parsed;
        } else {
          _cfg[key] = ctrl.text;
        }
      }
      await NativeBridge.instance.call('savePluginConfig', {
        'pluginId': widget.plugin.id,
        'config': _cfg,
      });
      NativeBridge.instance.haptic('confirm');
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onError('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildField(Map<String, dynamic> field, ColorScheme cs) {
    final key = (field['key'] ?? '').toString();
    final type = (field['type'] ?? 'string').toString().toLowerCase();
    final title = (field['title'] ?? key).toString();
    final subtitle = (field['subtitle'] ?? '').toString();

    if (type == 'bool') {
      final fallback = field['default'] == true;
      final val = _cfg[key] is bool ? _cfg[key] as bool : fallback;
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
        value: val,
        onChanged: (v) => setState(() => _cfg[key] = v),
      );
    }

    if (type == 'int' || type == 'double' || type == 'number') {
      final minNum = (field['min'] as num?)?.toDouble();
      final maxNum = (field['max'] as num?)?.toDouble();
      if (minNum != null && maxNum != null && maxNum > minNum) {
        final step = (field['step'] as num?)?.toDouble();
        final divisions = (step != null && step > 0) ? ((maxNum - minNum) / step).round().clamp(1, 100) : null;
        final fallback = (field['default'] as num?)?.toDouble() ?? minNum;
        final cur = ((_cfg[key] as num?)?.toDouble() ?? fallback).clamp(minNum, maxNum);
        final display = (field['display'] ?? '').toString().toLowerCase();
        final unit = (field['unit'] ?? '').toString();

        String formatted;
        if (display == 'percent') {
          formatted = '${(cur * 100).round()}%';
        } else if (type == 'int') {
          formatted = '${cur.round()}${unit.isNotEmpty ? ' $unit' : ''}';
        } else {
          formatted = '${cur.toStringAsFixed(2)}${unit.isNotEmpty ? ' $unit' : ''}';
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w500))),
                Text(formatted, style: TextStyle(fontSize: 13, color: cs.primary, fontWeight: FontWeight.w600)),
              ],
            ),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            Slider(
              value: cur,
              min: minNum,
              max: maxNum,
              divisions: divisions,
              onChanged: (v) => setState(() {
                _cfg[key] = type == 'int' ? v.round() : double.parse(v.toStringAsFixed(2));
              }),
            ),
          ],
        );
      }

      // Unbounded number -> TextField
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: TextField(
          controller: _textCtrls[key],
          keyboardType: TextInputType.numberWithOptions(decimal: type != 'int'),
          decoration: InputDecoration(
            labelText: title,
            helperText: subtitle.isNotEmpty ? subtitle : null,
            border: const OutlineInputBorder(),
          ),
        ),
      );
    }

    if ((type == 'enum' || type == 'select') && field['options'] is List) {
      final opts = (field['options'] as List).map((e) {
        if (e is Map) {
          return (value: (e['value'] ?? '').toString(), label: (e['label'] ?? e['value'] ?? '').toString());
        }
        return (value: e.toString(), label: e.toString());
      }).toList();
      if (opts.isEmpty) return const SizedBox.shrink();
      final cur = (_cfg[key] ?? field['default'] ?? opts.first.value).toString();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in opts)
                  ChoiceChip(
                    label: Text(o.label),
                    selected: cur == o.value,
                    onSelected: (_) => setState(() => _cfg[key] = o.value),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    // Default: string TextField
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: _textCtrls[key],
        decoration: InputDecoration(
          labelText: title,
          helperText: subtitle.isNotEmpty ? subtitle : null,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final displayName = widget.plugin.name.isNotEmpty ? widget.plugin.name : widget.plugin.id;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              widget.hotReload ? '保存后切回游戏即生效' : '保存后下次启动游戏生效',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final field in widget.schema) _buildField(field, cs),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '保存中...' : '保存设置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _Pill({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
