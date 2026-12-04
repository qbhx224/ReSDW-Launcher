part of '../settings_page.dart';

class _MirrorSubPage extends StatefulWidget {
  final LauncherSettings initialSettings;
  final Future<void> Function(LauncherSettings updated) onSaveSettings;
  final void Function(String msg) onToast;

  const _MirrorSubPage({
    required this.initialSettings,
    required this.onSaveSettings,
    required this.onToast,
  });

  @override
  State<_MirrorSubPage> createState() => _MirrorSubPageState();
}

class _MirrorSubPageState extends State<_MirrorSubPage> {
  late String _mirror;
  bool _testing = false;
  Map<String, int> _latencies = {};

  static const _options = [
    ('auto', '自动选择（推荐）', '优先国内 CNB，失败自动切至 R2 或 GitHub'),
    ('cnb', '国内直连 (CNB)', '中国大陆服务器，延迟最低、下载极快'),
    ('r2', '官方加速 (R2)', '自有域名 Cloudflare R2，海内外均稳定'),
    ('github', 'GitHub 官方', '官方原始仓库，适合海外或代理环境'),
  ];

  @override
  void initState() {
    super.initState();
    _mirror = widget.initialSettings.downloadMirror;
  }

  Future<void> _select(String id) async {
    LauncherApi.instance.haptic();
    setState(() => _mirror = id);
    await widget.onSaveSettings(widget.initialSettings.copyWith(downloadMirror: id));
  }

  Future<void> _testAll() async {
    if (_testing) return;
    setState(() => _testing = true);
    LauncherApi.instance.haptic();
    try {
      final raw = await LauncherApi.instance.smapi.testDownloadMirrors();
      if (mounted) {
        final next = <String, int>{};
        for (final item in raw) {
          final id = (item['id'] ?? '').toString();
          final ok = item['ok'] == true;
          final ms = (item['latencyMs'] as num?)?.toInt() ?? -1;
          next[id] = ok ? ms : -1;
        }
        setState(() => _latencies = next);
      }
    } catch (e) {
      widget.onToast('测速失败：${formatRpcError(e)}');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('下载线路与测速', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            TextButton.icon(
              onPressed: _testing ? null : _testAll,
              icon: _testing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.speed_rounded, size: 18),
              label: Text(_testing ? '测速中' : '一键测速'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              for (final opt in _options) ...[
              GlassSurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                borderColor: _mirror == opt.$1 ? cs.primary : null,
                borderWidth: _mirror == opt.$1 ? 2.0 : 1.0,
                onTap: () => _select(opt.$1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(opt.$2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(opt.$3, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    if (_latencies.containsKey(opt.$1)) ...[
                      const SizedBox(width: 8),
                      Text(
                        _latencies[opt.$1]! >= 0 ? '${_latencies[opt.$1]} ms' : '超时',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: _latencies[opt.$1]! >= 0 ? cs.primary : cs.error,
                        ),
                      ),
                    ],
                    if (_mirror == opt.$1) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.check_circle_rounded, color: cs.primary, size: 22),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          ),
        ),
      ),
    );
  }
}

