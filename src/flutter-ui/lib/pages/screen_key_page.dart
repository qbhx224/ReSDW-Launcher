import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api/launcher_api.dart';
import '../widgets/md3_components.dart';

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

part 'screen_key/hud_backdrop_widgets.dart';
part 'screen_key/key_button_editor_sheet.dart';
part 'screen_key/landscape_key_editor_page.dart';

const List<String> _colorPalette = [
  '#335C81',
  '#4F6D7A',
  '#2E6F5E',
  '#5B5EA6',
  '#7A4932',
  '#8B3A62',
  '#4A586E',
  '#2E3440',
];

const List<String> _commonKeys = [
  'P', 'I', 'F1', 'F2', 'F5', 'Tab', 'U', 'O', 'K', 'L',
  'R', 'E', 'Q', 'Space', 'Back', 'LeftShift', 'LeftControl',
];

Color _parseHex(String? hex, Color fallback) {
  final s = (hex ?? '').replaceFirst('#', '').trim();
  if (s.length == 6) {
    final v = int.tryParse(s, radix: 16);
    if (v != null) return Color(0xFF000000 | v);
  }
  return fallback;
}

/// Reference height of the real game screen (px) used to scale SizePx onto the preview canvas.
const double _kReferenceScreenHeightPx = 1440.0;

/// Result returned by the button editor sheet.
class _EditResult {
  final Map<String, dynamic>? button;
  final bool delete;
  const _EditResult.save(this.button) : delete = false;
  const _EditResult.remove()
      : button = null,
        delete = true;
}

// ---------------------------------------------------------------------------
// Stardew-style HUD reference backdrop (inventory bar, clock/gold box, stamina bar)
// ---------------------------------------------------------------------------


class ScreenKeyPage extends StatefulWidget {
  final void Function(String msg) onToast;

  const ScreenKeyPage({super.key, required this.onToast});

  @override
  State<ScreenKeyPage> createState() => _ScreenKeyPageState();
}

class _ScreenKeyPageState extends State<ScreenKeyPage> {
  bool _loading = true;
  Map<String, dynamic> _config = {};
  List<Map<String, dynamic>> _presets = [];
  List<Map<String, dynamic>> _discovered = [];
  String _shareCodePrefix = 'SDWKEY1:';
  Map<String, dynamic> _constraints = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final raw = await LauncherApi.instance.screenKey.getState();
      if (raw != null && mounted) {
        setState(() {
          _config = raw['config'] is Map ? Map<String, dynamic>.from(raw['config'] as Map) : {};
          _presets = (raw['presets'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _discovered = (raw['discoveredModHotkeys'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (raw['shareCodePrefix'] != null) {
            _shareCodePrefix = raw['shareCodePrefix'].toString();
          }
          if (raw['constraints'] is Map) {
            _constraints = Map<String, dynamic>.from(raw['constraints'] as Map);
          }
        });
      }
    } catch (e) {
      if (!silent) widget.onToast('读取按键设置失败：${formatRpcError(e)}');
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _activePreset {
    if (_presets.isEmpty) return null;
    final activeId = (_config['ActivePresetId'] ?? 'profile-default').toString();
    for (final p in _presets) {
      if ((p['Id'] ?? '').toString() == activeId) return p;
    }
    return _presets.first;
  }

  List<Map<String, dynamic>> get _activeButtons {
    final preset = _activePreset;
    if (preset == null) return [];
    final raw = preset['Buttons'];
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _persistConfig(Map<String, dynamic> next) async {
    setState(() => _config = next);
    try {
      final saved = await LauncherApi.instance.screenKey.saveConfig(next);
      if (saved != null && mounted) {
        setState(() => _config = saved);
      }
    } catch (e) {
      widget.onToast('保存按键设置失败：${formatRpcError(e)}');
    }
  }

  Future<bool> _persistActivePreset(List<Map<String, dynamic>> nextButtons) async {
    final preset = _activePreset;
    if (preset == null) return false;
    final updated = Map<String, dynamic>.from(preset)..['Buttons'] = nextButtons;
    setState(() {
      final idx = _presets.indexWhere((p) => p['Id'] == preset['Id']);
      if (idx >= 0) _presets[idx] = updated;
    });
    try {
      await LauncherApi.instance.screenKey.savePreset(updated);
      return true;
    } catch (e) {
      if (mounted) {
        final idx = _presets.indexOf(updated);
        if (idx >= 0) setState(() => _presets[idx] = preset);
        widget.onToast('保存预设失败：${formatRpcError(e)}');
      }
      return false;
    }
  }

  Future<void> _openLandscapeEditor() async {
    LauncherApi.instance.haptic('confirm');
    final result = await Navigator.of(context).push<({Map<String, dynamic> config, Map<String, dynamic>? preset})>(
      PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 160),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => _LandscapeKeyEditorPage(
          initialConfig: Map<String, dynamic>.from(_config),
          initialPreset: _activePreset == null ? null : Map<String, dynamic>.from(_activePreset!),
          onToast: widget.onToast,
        ),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _config = result.config;
        if (result.preset != null) {
          final idx = _presets.indexWhere((p) => p['Id'] == result.preset!['Id']);
          if (idx >= 0) _presets[idx] = result.preset!;
        }
      });
    }
    _load(silent: true);
  }

  Future<void> _exportShareCode() async {
    final preset = _activePreset;
    if (preset == null) return;
    LauncherApi.instance.haptic('confirm');
    try {
      final code = await LauncherApi.instance.screenKey.encodeShareCode(preset);
      if (code.isNotEmpty) {
        widget.onToast('已复制按键分享码，发给好友即可导入');
      }
    } catch (e) {
      widget.onToast('生成分享码失败：${formatRpcError(e)}');
    }
  }

  Future<void> _importShareCode() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入按键分享码'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: '粘贴好友分享的按键代码（以 $_shareCodePrefix 开头）',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;

    LauncherApi.instance.haptic('confirm');
    try {
      final saved = await LauncherApi.instance.screenKey.importShareCode(code);
      if (saved != null) {
        await _load(silent: true);
        widget.onToast('已导入并切换至「${saved['Name'] ?? saved['Id']}」');
      }
    } catch (e) {
      widget.onToast('分享码无效，请检查是否复制完整');
    }
  }

  Future<void> _createNewPreset() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建按键方案'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '给方案起个名字，例如：我的日常键位',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('创建'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      await LauncherApi.instance.screenKey.createPreset(
        name,
        copyFromPresetId: _activePreset?['Id']?.toString(),
      );
      await _load(silent: true);
      widget.onToast('已创建方案「$name」');
    } catch (e) {
      widget.onToast('创建失败：${formatRpcError(e)}');
    }
  }

  Future<void> _deleteActivePreset() async {
    final preset = _activePreset;
    if (preset == null) return;
    final id = (preset['Id'] ?? '').toString();
    if (preset['canDelete'] == false) {
      widget.onToast('当前默认方案受保护，不能删除');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除当前方案'),
        content: Text('确定删除方案「${preset['Name'] ?? id}」吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await LauncherApi.instance.screenKey.deletePreset(id);
      await _load();
      widget.onToast('已删除方案');
    } catch (e) {
      widget.onToast('删除失败：${formatRpcError(e)}');
    }
  }

  bool _matchesHotkey(Map<String, dynamic> button, Map<String, dynamic> item) {
    final modId = (item['modId'] ?? '').toString().toLowerCase();
    final bindingKey = (item['bindingKey'] ?? '').toString().toLowerCase();
    final buttonMod = (button['ModId'] ?? '').toString().toLowerCase();
    if (buttonMod != modId) return false;
    final buttonBinding = (button['BindingKey'] ?? '').toString().toLowerCase();
    if (bindingKey.isNotEmpty && buttonBinding.isNotEmpty) {
      return buttonBinding == bindingKey;
    }
    final keys = ((item['keys'] as List?) ?? []).join('+').toLowerCase();
    final buttonKeys = ((button['Keys'] as List?) ?? []).join('+').toLowerCase();
    return buttonKeys == keys;
  }

  bool _isHotkeyInPreset(List<Map<String, dynamic>> buttons, Map<String, dynamic> item) =>
      buttons.any((button) => _matchesHotkey(button, item));

  Map<String, dynamic> _buildButtonFromDiscovered(Map<String, dynamic> item, int index) {
    final modId = (item['modId'] ?? '').toString();
    final bindingKey = (item['bindingKey'] ?? '').toString();
    final keys = (item['keys'] as List? ?? ['P']).map((e) => e.toString()).toList();
    final binding = bindingKey.isNotEmpty ? bindingKey : keys.join('-');
    final slug = '$modId-$binding'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final col = index ~/ 5;
    final row = index % 5;
    return {
      'Id': 'mod-$slug',
      'Label': (item['label'] ?? '键').toString(),
      'Keys': keys,
      'Mode': 'Tap',
      'ModId': modId,
      'ModName': (item['modName'] ?? '').toString(),
      if (bindingKey.isNotEmpty) 'BindingKey': bindingKey,
      'OnlyWhenModLoaded': true,
      'XRatio': (0.11 + col * 0.09).clamp(0.05, 0.88),
      'YRatio': (0.28 + row * 0.13).clamp(0.12, 0.86),
      'SizePx': 64,
      'ColorHex': (item['colorHex'] ?? '#335C81').toString(),
      'Enabled': true,
    };
  }

  Future<void> _toggleButtonFromMod(Map<String, dynamic> item) async {
    final buttons = _activeButtons;
    final removing = _isHotkeyInPreset(buttons, item);
    if (removing) {
      buttons.removeWhere((button) => _matchesHotkey(button, item));
    } else {
      buttons.add(_buildButtonFromDiscovered(item, buttons.length));
    }
    LauncherApi.instance.haptic('confirm');
    if (await _persistActivePreset(buttons) && mounted) {
      final name = (item['displayName'] ?? item['label'] ?? '按键').toString();
      widget.onToast(
        removing ? '已从当前方案移除「$name」' : '已添加「$name」，可进入横屏微调位置',
      );
    }
  }

  Future<void> _toggleAllButtonsForMod(String modName, List<Map<String, dynamic>> items) async {
    final buttons = _activeButtons;
    final removing = items.every((item) => _isHotkeyInPreset(buttons, item));
    final previousCount = buttons.length;
    if (removing) {
      buttons.removeWhere((button) => items.any((item) => _matchesHotkey(button, item)));
    } else {
      for (final item in items) {
        if (!_isHotkeyInPreset(buttons, item)) {
          buttons.add(_buildButtonFromDiscovered(item, buttons.length));
        }
      }
    }
    LauncherApi.instance.haptic('confirm');
    if (await _persistActivePreset(buttons) && mounted) {
      widget.onToast(
        removing
            ? '已从当前方案移除「$modName」的全部扫描快捷键'
            : '已为「$modName」添加 ${buttons.length - previousCount} 个快捷键',
      );
    }
  }

  Map<String, List<Map<String, dynamic>>> _groupDiscoveredByMod() {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in _discovered) {
      final modId = (item['modId'] ?? '').toString();
      grouped.putIfAbsent(modId, () => []).add(item);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = _config['Enabled'] != false;
    final opMin = (_constraints['opacityMin'] as num?)?.toDouble() ?? 0.25;
    final opMax = (_constraints['opacityMax'] as num?)?.toDouble() ?? 1.0;
    final scMin = (_constraints['scaleMin'] as num?)?.toDouble() ?? 0.6;
    final scMax = (_constraints['scaleMax'] as num?)?.toDouble() ?? 1.6;
    final opacity = ((_config['Opacity'] as num?)?.toDouble() ?? 0.78).clamp(opMin, opMax);
    final scale = ((_config['GlobalScale'] as num?)?.toDouble() ?? 1.0).clamp(scMin, scMax);
    final shape = (_config['ButtonShape'] ?? 'rounded').toString();
    final activePreset = _activePreset;
    final buttons = _activeButtons;

    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('屏幕快捷键', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              onPressed: _importShareCode,
              icon: const Icon(Icons.download_rounded),
              tooltip: '导入分享码',
            ),
            IconButton(
              onPressed: _exportShareCode,
              icon: const Icon(Icons.share_outlined),
              tooltip: '复制分享码',
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  // Tap-to-open landscape editor preview
                  GlassSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('按键位置', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            FilledButton.tonalIcon(
                              onPressed: _openLandscapeEditor,
                              icon: const Icon(Icons.screen_rotation_rounded, size: 17),
                              label: const Text('横屏调整'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: _openLandscapeEditor,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: AspectRatio(
                              aspectRatio: 20 / 9,
                              child: LayoutBuilder(
                                builder: (ctx, box) {
                                  final w = box.maxWidth;
                                  final h = box.maxHeight;
                                  final pillX = ((_config['TogglePillXRatio'] as num?)?.toDouble() ?? 0.11).clamp(0.01, 0.95);
                                  final pillY = ((_config['TogglePillYRatio'] as num?)?.toDouble() ?? 0.14).clamp(0.01, 0.95);
                                  return Stack(
                                    children: [
                                      _StardewHudBackdrop(large: false, enabled: enabled),
                                      Positioned(
                                        left: pillX * w,
                                        top: pillY * h,
                                        child: Opacity(
                                          opacity: enabled ? opacity : 0.35,
                                          child: Container(
                                            width: 18,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.65),
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.white54, width: 1),
                                            ),
                                            child: const Icon(Icons.keyboard_rounded, size: 11, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                      for (final b in buttons)
                                        Positioned(
                                          left: (((b['XRatio'] as num?)?.toDouble() ?? 0.12).clamp(0.0, 0.97)) * w,
                                          top: (((b['YRatio'] as num?)?.toDouble() ?? 0.3).clamp(0.0, 0.95)) * h,
                                          child: _KeyChip(
                                            data: b,
                                            size: (((b['SizePx'] as num?)?.toDouble() ?? 64) *
                                                    scale *
                                                    (h / _kReferenceScreenHeightPx))
                                                .clamp(14.0, 30.0),
                                            opacity: enabled ? opacity : 0.0,
                                            circle: shape == 'circle',
                                            selected: false,
                                          ),
                                        ),
                                      // Tap hint overlay
                                      Positioned.fill(
                                        child: Container(
                                          color: Colors.black.withValues(alpha: 0.18),
                                          alignment: Alignment.bottomCenter,
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.6),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.screen_rotation_rounded, size: 14, color: Colors.white),
                                                SizedBox(width: 5),
                                                Text(
                                                  '点击进入横屏，精确调整位置',
                                                  style: TextStyle(color: Colors.white, fontSize: 11.5),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 15, color: cs.primary),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '修改会自动保存，回到游戏立即生效，不用重启',
                                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Presets
                  GlassSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('按键方案', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: _createNewPreset,
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('新建'),
                            ),
                            if (activePreset != null && activePreset['Id'] != 'profile-default')
                              IconButton(
                                onPressed: _deleteActivePreset,
                                icon: Icon(Icons.delete_outline_rounded, size: 19, color: cs.error),
                                tooltip: '删除当前方案',
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final p in _presets)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text((p['Name'] ?? p['Id'] ?? '').toString()),
                                    selected: p['Id'] == activePreset?['Id'],
                                    onSelected: (_) {
                                      LauncherApi.instance.haptic();
                                      _persistConfig(
                                        Map<String, dynamic>.from(_config)..['ActivePresetId'] = p['Id'],
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if ((activePreset?['Description'] ?? '').toString().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            activePreset!['Description'].toString(),
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  Builder(
                    builder: (context) {
                      final grouped = _groupDiscoveredByMod();
                      return GlassSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text('模组快捷键扫描', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    LauncherApi.instance.haptic();
                                    _load(silent: true);
                                    widget.onToast('已重新扫描模组快捷键');
                                  },
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: const Text('重新扫描'),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              grouped.isEmpty
                                  ? '未扫到模组快捷键：请先启动一次游戏让模组生成配置（装了 GMCM 会自动同步中文名称与改键）'
                                  : '已从 GMCM 与模组配置扫描出 ${_discovered.length} 个快捷键，点选可加入或移除',
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                            if (grouped.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              for (final entry in grouped.entries) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              (entry.value.first['modName'] ?? entry.key).toString(),
                                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: cs.secondaryContainer.withValues(alpha: 0.7),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              entry.value.any((e) => e['source'] == 'gmcm') ? 'GMCM' : '配置',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: cs.onSecondaryContainer),
                                            ),
                                          ),
                                          if (entry.value.length > 1) ...[
                                            const SizedBox(width: 6),
                                            TextButton(
                                              onPressed: () => _toggleAllButtonsForMod(
                                                (entry.value.first['modName'] ?? entry.key).toString(),
                                                entry.value,
                                              ),
                                              style: TextButton.styleFrom(
                                                visualDensity: VisualDensity.compact,
                                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              ),
                                              child: Text(
                                                entry.value.every((m) => _isHotkeyInPreset(buttons, m))
                                                    ? '全部移除' : '全部添加',
                                                style: const TextStyle(fontSize: 11.5),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final m in entry.value)
                                            Builder(
                                              builder: (_) {
                                                final added = _isHotkeyInPreset(buttons, m);
                                                final keysText = ((m['keys'] as List?) ?? []).join('+');
                                                final title = (m['displayName'] ?? m['label'] ?? keysText).toString();
                                                return FilterChip(
                                                  selected: added,
                                                  selectedColor: cs.secondaryContainer,
                                                  avatar: added ? null : const Icon(Icons.add_circle_outline_rounded, size: 16),
                                                  tooltip: added ? '点击从当前方案移除' : '点击加入当前方案',
                                                  label: Text(
                                                    '$title ($keysText)',
                                                    style: const TextStyle(fontSize: 11.5),
                                                  ),
                                                  onSelected: (_) => _toggleButtonFromMod(m),
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  GlassSurfaceCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('开启屏幕快捷键', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('在游戏画面上显示快捷按键，方便打开模组菜单'),
                          value: enabled,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['Enabled'] = v),
                        ),
                        const Divider(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Text('按键透明度', style: TextStyle(fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  Text('${(opacity * 100).round()}%'),
                                ],
                              ),
                              Slider(
                                value: opacity,
                                min: opMin,
                                max: opMax,
                                divisions: 15,
                                onChanged: (v) => setState(() => _config['Opacity'] = v),
                                onChangeEnd: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['Opacity'] = v),
                              ),
                              Row(
                                children: [
                                  const Text('整体按键大小', style: TextStyle(fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  Text('${(scale * 100).round()}%'),
                                ],
                              ),
                              Slider(
                                value: scale,
                                min: scMin,
                                max: scMax,
                                divisions: 20,
                                onChanged: (v) => setState(() => _config['GlobalScale'] = v),
                                onChangeEnd: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['GlobalScale'] = v),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Text('按键形状', style: TextStyle(fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  SegmentedButton<String>(
                                    showSelectedIcon: false,
                                    segments: const [
                                      ButtonSegment(value: 'rounded', label: Text('圆角方块')),
                                      ButtonSegment(value: 'circle', label: Text('圆形')),
                                    ],
                                    selected: {shape == 'circle' ? 'circle' : 'rounded'},
                                    onSelectionChanged: (s) => _persistConfig(
                                      Map<String, dynamic>.from(_config)..['ButtonShape'] = s.first,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('允许在游戏里长按拖动调位'),
                          subtitle: const Text('游玩时长按按键即可直接调整位置并自动保存'),
                          value: _config['AllowInGameDrag'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['AllowInGameDrag'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('进游戏默认隐藏'),
                          subtitle: const Text('只显示小键盘图标，点击后再展开所有按键'),
                          value: _config['StartCollapsed'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['StartCollapsed'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('按下快捷键后自动收起'),
                          subtitle: const Text('单击快捷键松手后，只显示小键盘图标'),
                          value: _config['AutoCollapseAfterPress'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['AutoCollapseAfterPress'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('打开背包和选项时自动隐藏'),
                          subtitle: const Text('避免按键挡住游戏原本的菜单按钮'),
                          value: _config['HideInGameMenu'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideInGameMenu'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('播放剧情时自动隐藏'),
                          value: _config['HideInCutscenes'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideInCutscenes'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: const Text('标题界面自动隐藏'),
                          value: _config['HideOnTitleScreen'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideOnTitleScreen'] = v),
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

// ---------------------------------------------------------------------------
// Full-screen landscape editor
// ---------------------------------------------------------------------------

