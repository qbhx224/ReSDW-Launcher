part of '../smapi_page.dart';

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
    _sub = LauncherApi.instance.events.listen((ev) {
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
    LauncherApi.instance.haptic();
    final smapiInstalled = widget.status?.smapiInstalled == true;

    setState(() {
      _checking = true;
      _progressMsg = '正在检查云端版本...';
    });

    OnlineSmapiInfo? remoteSmapi;
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      remoteSmapi = reg?.smapi;
    } catch (e) {
      widget.onToast('检查更新失败：${formatRpcError(e)}');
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
    LauncherApi.instance.haptic('confirm');
    setState(() {
      _downloading = true;
      _progress = 5;
      _progressMsg = '正在连接下载线路...';
    });
    try {
      final ver = await LauncherApi.instance.smapi.installOnlineSmapi();
      widget.onToast(ver.isNotEmpty ? '已安装最新 SMAPI v$ver' : 'SMAPI 下载安装完成');
      await widget.onRefresh();
    } catch (e) {
      widget.onToast('下载失败：${formatRpcError(e)}');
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
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.smapi.pickAndImportSmapi();
    } catch (e) {
      widget.onToast('无法打开文件选择器：${formatRpcError(e)}');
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
            label: '兼容性补丁',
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

    final Color bg;
    final Color fg;
    if (prominent) {
      bg = cs.primary;
      fg = cs.onPrimary;
    } else if (emphasized) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else {
      bg = cs.surfaceContainerHigh;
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
}

