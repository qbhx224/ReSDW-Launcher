part of '../settings_page.dart';

class _StorageSubPage extends StatefulWidget {
  final StorageInfo? initialStorage;
  final Future<void> Function() onRefresh;
  final void Function(String msg) onToast;

  const _StorageSubPage({
    required this.initialStorage,
    required this.onRefresh,
    required this.onToast,
  });

  @override
  State<_StorageSubPage> createState() => _StorageSubPageState();
}

class _StorageSubPageState extends State<_StorageSubPage> {
  StorageInfo? _storage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _storage = widget.initialStorage;
    _reloadStorage();
  }

  Future<void> _reloadStorage() async {
    try {
      final loaded = await LauncherApi.instance.system.getStorageInfo();
      if (loaded != null && mounted) {
        setState(() => _storage = loaded);
      }
    } catch (_) {}
  }

  String _fmtBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _clearCache() async {
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.clearCache();
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast('已清理临时缓存与旧重编译缓存，下次进游戏会自动重建');
    } catch (e) {
      widget.onToast('清理失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetClone() async {
    setState(() => _busy = true);
    LauncherApi.instance.haptic('confirm');
    try {
      await LauncherApi.instance.system.resetCloneState();
      await _reloadStorage();
      await widget.onRefresh();
      widget.onToast('已重置完成，下次启动游戏会自动重新准备文件');
    } catch (e) {
      widget.onToast('操作失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _storage;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('存储与清理', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            GlassSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('应用空间占用', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  InfoLine(label: '游戏运行文件', value: _fmtBytes(s?.assembliesBytes ?? 0)),
                  InfoLine(label: '游戏画面与音效', value: _fmtBytes(s?.assetsBytes ?? 0)),
                  InfoLine(label: '已装模组', value: _fmtBytes(s?.modsBytes ?? 0)),
                  InfoLine(label: '兼容性补丁', value: _fmtBytes(s?.modFixesBytes ?? 0)),
                  InfoLine(label: '游戏存档', value: _fmtBytes(s?.savesBytes ?? 0)),
                  InfoLine(label: '备份文件', value: _fmtBytes(s?.backupsBytes ?? 0)),
                  InfoLine(label: '临时缓存', value: _fmtBytes(s?.cacheBytes ?? 0)),
                  const Divider(height: 18),
                  InfoLine(label: '存放位置', value: s?.activeDataRoot ?? '-', mono: true),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : _clearCache,
                    icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                    label: const Text('清理缓存'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _resetClone,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('修复游戏文件'),
                  ),
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _AboutSubPage extends StatefulWidget {
  final GameStatus? status;
  final OnlineLauncherInfo? initialUpdateInfo;
  final ValueChanged<OnlineLauncherInfo?>? onUpdateChecked;
  final void Function(String msg) onToast;

  const _AboutSubPage({
    required this.status,
    this.initialUpdateInfo,
    this.onUpdateChecked,
    required this.onToast,
  });

  @override
  State<_AboutSubPage> createState() => _AboutSubPageState();
}

class _AboutSubPageState extends State<_AboutSubPage> {
  OnlineLauncherInfo? _updateInfo;
  bool _checkingUpdate = false;
  bool _exportingDiag = false;

  @override
  void initState() {
    super.initState();
    _updateInfo = widget.initialUpdateInfo;
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    LauncherApi.instance.haptic();
    setState(() => _checkingUpdate = true);
    try {
      final reg = await LauncherApi.instance.smapi.fetchOnlineRegistry(forceRefresh: true);
      if (!mounted) return;
      final info = reg?.launcher;
      setState(() => _updateInfo = info);
      widget.onUpdateChecked?.call(info);

      if (info == null) {
        widget.onToast('当前已是最新版本');
        return;
      }
      if (info.hasUpdate) {
        await showLauncherUpdateDialog(
          context,
          info: info,
          allowIgnore: false,
          onToast: widget.onToast,
        );
      } else {
        final ver = widget.status?.launcherVersion.isNotEmpty == true
            ? widget.status!.launcherVersion
            : (info.version.isNotEmpty ? info.version : kCurrentReleaseVersion);
        widget.onToast('当前已是最新版本 (v$ver)');
      }
    } catch (e) {
      if (!mounted) return;
      widget.onToast('检查更新失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _exportDiagnosticBundle() async {
    if (_exportingDiag) return;
    LauncherApi.instance.haptic();
    setState(() => _exportingDiag = true);
    try {
      final fileName = await LauncherApi.instance.system.exportDiagnosticBundle();
      if (!mounted) return;
      widget.onToast(
        fileName.isNotEmpty ? '已生成诊断包 $fileName，请选择分享目标' : '已生成测试诊断包，请选择分享目标',
      );
    } catch (e) {
      if (!mounted) return;
      widget.onToast('导出诊断包失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _exportingDiag = false);
    }
  }

  Future<void> _openExternalUrl(String url, String label) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openUrl(url);
    } catch (e) {
      widget.onToast('打开$label失败：${formatRpcError(e)}');
    }
  }

  Future<void> _copyExternalUrl(String url, String label) async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.copyText(url);
      widget.onToast('已复制$label');
    } catch (e) {
      widget.onToast('复制失败：${formatRpcError(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = widget.status;
    final launcherVer = (status?.launcherVersion ?? '').isNotEmpty
        ? status!.launcherVersion
        : kCurrentReleaseVersion;
    final hasUpdate = _updateInfo?.hasUpdate == true;

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('关于软件', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              GlassSurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: cs.primary.withValues(alpha: 0.16),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/icons/app_icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'ReSDW Launcher',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '星露谷物语安卓模组启动器 · v$launcherVer',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 8),
                    InfoLine(
                      label: '软件版本',
                      value: 'v$launcherVer',
                    ),
                    InfoLine(
                      label: 'SMAPI 版本',
                      value: (status?.smapiVersion ?? '').isNotEmpty
                          ? 'v${status!.smapiVersion}'
                          : (status?.smapiInstalled == true ? '已安装' : '未安装'),
                    ),
                    InfoLine(
                      label: '支持游戏',
                      value: (status?.minSupportedGameVersion ?? '').isNotEmpty
                          ? '《星露谷物语》${status!.minSupportedGameVersion}+'
                          : '《星露谷物语》',
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: hasUpdate
                              ? FilledButton.icon(
                                  onPressed: _checkingUpdate
                                      ? null
                                      : () => showLauncherUpdateDialog(
                                            context,
                                            info: _updateInfo!,
                                            allowIgnore: false,
                                            onToast: widget.onToast,
                                          ),
                                  icon: const Icon(Icons.system_update_rounded, size: 18),
                                  label: Text('更新 v${_updateInfo!.version}'),
                                )
                              : FilledButton.tonalIcon(
                                  onPressed: _checkingUpdate ? null : _checkForUpdates,
                                  icon: _checkingUpdate
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.update_rounded, size: 18),
                                  label: Text(_checkingUpdate ? '检查中...' : '检查更新'),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              LauncherApi.instance.haptic();
                              showCurrentChangelogDialog(
                                context,
                                activeVersion: launcherVer,
                                activeVersionCode: status?.launcherVersionCode,
                                onlineInfo: _updateInfo,
                              );
                            },
                            icon: const Icon(Icons.article_outlined, size: 18),
                            label: const Text('更新日志'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('作者与交流', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    _AboutLinkRow(
                      icon: Icons.person_outline_rounded,
                      iconBg: cs.primaryContainer,
                      iconFg: cs.onPrimaryContainer,
                      title: '作者：$kAuthorName',
                      subtitle: 'ReSDW Launcher 设计与开发维护',
                    ),
                    const Divider(height: 16),
                    _AboutLinkRow(
                      icon: Icons.forum_outlined,
                      iconBg: cs.secondaryContainer,
                      iconFg: cs.onSecondaryContainer,
                      title: 'QQ 测试交流群',
                      subtitle: '点击直达加群 · 获取测试通知与问题反馈',
                      onTap: () => _openExternalUrl(kQqGroupInviteUrl, 'QQ 群链接'),
                      trailing: IconButton(
                        tooltip: '复制加群链接',
                        icon: Icon(Icons.copy_rounded, size: 18, color: cs.onSurfaceVariant),
                        onPressed: () => _copyExternalUrl(kQqGroupInviteUrl, 'QQ 群链接'),
                      ),
                    ),
                    const Divider(height: 16),
                    _AboutLinkRow(
                      icon: Icons.code_rounded,
                      iconBg: cs.tertiaryContainer,
                      iconFg: cs.onTertiaryContainer,
                      title: 'GitHub',
                      subtitle: 'github.com/qbhx224 · 1.0 正式版将开源发布',
                      onTap: () => _openExternalUrl(kAuthorGithubUrl, 'GitHub 主页'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('问题反馈与诊断', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      '测试中遇到闪退、模组异常或启动失败时，可一键打包脱敏后的启动器日志、崩溃记录、SMAPI 日志与环境摘要直接发到测试群。',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: _exportingDiag ? null : _exportDiagnosticBundle,
                        icon: _exportingDiag
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.bug_report_outlined, size: 18),
                        label: Text(_exportingDiag ? '正在打包诊断信息...' : '一键导出测试诊断包'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('鸣谢', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(
                      '• Pathoschild SMAPI 与安卓移植社区\n'
                      '• SMAPI-Android 与兼容性补丁\n'
                      '• Flutter、.NET 与 Rust 开源生态',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutLinkRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _AboutLinkRow({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconFg, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            Icon(Icons.open_in_new_rounded, size: 17, color: cs.onSurfaceVariant),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: row,
    );
  }
}

