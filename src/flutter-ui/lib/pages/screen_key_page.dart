import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../bridge/native_bridge.dart';
import '../widgets/md3_components.dart';

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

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

class _StardewHudBackdrop extends StatelessWidget {
  final bool large;
  final bool enabled;

  const _StardewHudBackdrop({required this.large, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final fs = (h * (large ? 0.034 : 0.05)).clamp(7.0, 15.0);
        const parchment = Color(0xFFE8C98D);
        const parchmentDark = Color(0xFF8A5A2B);
        final hudAlpha = large ? 0.78 : 0.7;

        Widget parchmentBox({required Widget child, double radius = 6}) => Container(
              decoration: BoxDecoration(
                color: parchment.withValues(alpha: hudAlpha),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: parchmentDark.withValues(alpha: 0.9), width: 1.4),
              ),
              child: child,
            );

        return Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [Color(0xFF22382C), Color(0xFF1A2A21)]
                      : const [Color(0xFF3E6B4B), Color(0xFF2F5238)],
                ),
              ),
            ),
            CustomPaint(painter: _GridPainter(Colors.white.withValues(alpha: 0.05))),
            Center(
              child: Text(
                enabled ? '空白处为可自由摆放按键的游戏画面' : '屏幕快捷键已关闭',
                style: TextStyle(fontSize: fs, color: Colors.white.withValues(alpha: 0.28)),
              ),
            ),
            // Inventory toolbar (left)
            Positioned(
              left: w * 0.012,
              top: h * 0.06,
              bottom: h * 0.06,
              width: w * 0.07,
              child: parchmentBox(
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
                        child: Column(
                          children: [
                            for (var i = 0; i < 6; i++)
                              Expanded(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: parchmentDark.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '物品栏',
                        style: TextStyle(
                          fontSize: fs * 0.82,
                          fontWeight: FontWeight.w700,
                          color: parchmentDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Clock / date / gold box (top-right)
            Positioned(
              right: w * 0.015,
              top: h * 0.04,
              width: w * (large ? 0.2 : 0.22),
              height: h * (large ? 0.21 : 0.22),
              child: parchmentBox(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: large ? 8 : 5, vertical: large ? 4 : 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: large
                        ? [
                            Text('时间 · 日期 · 金币',
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                    fontSize: fs * 0.82,
                                    fontWeight: FontWeight.w700,
                                    color: parchmentDark)),
                            Text('星期二 2日   上午 6:40',
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(fontSize: fs * 0.84, color: parchmentDark)),
                            Text('715 G',
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w800, color: parchmentDark)),
                          ]
                        : [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('时间 · 日期',
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: fs * 0.82,
                                      fontWeight: FontWeight.w700,
                                      color: parchmentDark)),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('715 G',
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: fs * 0.88,
                                      fontWeight: FontWeight.w800,
                                      color: parchmentDark)),
                            ),
                          ],
                  ),
                ),
              ),
            ),
            // Quest / menu buttons under the clock
            Positioned(
              right: w * 0.015,
              top: h * (large ? 0.28 : 0.30),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final label in const ['任务', '菜单'])
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: SizedBox(
                        width: h * (large ? 0.13 : 0.125),
                        height: h * (large ? 0.13 : 0.125),
                        child: parchmentBox(
                          radius: 5,
                          child: Center(
                            child: Text(label,
                                style: TextStyle(
                                    fontSize: fs * 0.72,
                                    fontWeight: FontWeight.w700,
                                    color: parchmentDark)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Stamina bar (bottom-right)
            Positioned(
              right: w * 0.02,
              bottom: h * 0.05,
              width: w * 0.034,
              height: h * 0.36,
              child: parchmentBox(
                radius: 5,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Text('E',
                            style: TextStyle(
                                fontSize: fs * 0.8,
                                fontWeight: FontWeight.w800,
                                color: parchmentDark)),
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF8FD16A), Color(0xFF3F9E3D)],
                            ),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: w * 0.058,
              bottom: h * 0.05,
              child: Text('体力条',
                  style: TextStyle(fontSize: fs * 0.8, color: Colors.white.withValues(alpha: 0.5))),
            ),
          ],
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 1; i < 10; i++) {
      final x = size.width * i / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var i = 1; i < 6; i++) {
      final y = size.height * i / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.color != color;
}

// ---------------------------------------------------------------------------
// Button visuals
// ---------------------------------------------------------------------------

class _KeyChip extends StatelessWidget {
  final Map<String, dynamic> data;
  final double size;
  final double opacity;
  final bool circle;
  final bool selected;

  const _KeyChip({
    required this.data,
    required this.size,
    required this.opacity,
    required this.circle,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = data['Enabled'] != false;
    final bg = _parseHex(data['ColorHex']?.toString(), const Color(0xFF335C81));
    return Opacity(
      opacity: enabled ? opacity : 0.3,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(size * 0.22),
          border: Border.all(
            color: selected ? Colors.amberAccent : Colors.white70,
            width: selected ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              (data['Label'] ?? '?').toString(),
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Button editor sheet
// ---------------------------------------------------------------------------

Future<_EditResult?> _showButtonEditor(
  BuildContext context, {
  Map<String, dynamic>? existing,
}) {
  return showModalBottomSheet<_EditResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
    builder: (ctx) => _KeyButtonEditorSheet(existing: existing),
  );
}

class _KeyButtonEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const _KeyButtonEditorSheet({this.existing});

  @override
  State<_KeyButtonEditorSheet> createState() => _KeyButtonEditorSheetState();
}

class _KeyButtonEditorSheetState extends State<_KeyButtonEditorSheet> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _keysCtrl;
  late String _mode;
  late double _sizePx;
  late String _colorHex;
  late bool _enabled;
  late bool _onlyWhenLoaded;
  late String _modId;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: (e?['Label'] ?? '按键').toString());
    final keys = e != null && e['Keys'] is List
        ? List<String>.from((e['Keys'] as List).map((x) => x.toString()))
        : ['P'];
    _keysCtrl = TextEditingController(text: keys.join('+'));
    _mode = (e?['Mode'] ?? 'Tap').toString();
    _sizePx = ((e?['SizePx'] as num?)?.toDouble() ?? 64).clamp(44, 150).toDouble();
    _colorHex = (e?['ColorHex'] ?? '#335C81').toString();
    _enabled = e?['Enabled'] != false;
    _onlyWhenLoaded = e?['OnlyWhenModLoaded'] == true;
    _modId = (e?['ModId'] ?? '').toString();
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _keysCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsedKeys = _keysCtrl.text
        .split('+')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parsedKeys.isEmpty) parsedKeys.add('P');
    final e = widget.existing;
    final result = <String, dynamic>{
      'Id': e?['Id'] ?? 'btn-${DateTime.now().millisecondsSinceEpoch % 100000}',
      'Label': _labelCtrl.text.trim().isEmpty ? parsedKeys.first : _labelCtrl.text.trim(),
      'Keys': parsedKeys,
      'Mode': _mode,
      if (_modId.isNotEmpty) 'ModId': _modId,
      if (e?['ModName'] != null) 'ModName': e!['ModName'],
      'OnlyWhenModLoaded': _onlyWhenLoaded,
      if (e?['XRatio'] != null) 'XRatio': e!['XRatio'],
      if (e?['YRatio'] != null) 'YRatio': e!['YRatio'],
      'SizePx': _sizePx.round(),
      'ColorHex': _colorHex,
      'Enabled': _enabled,
    };
    Navigator.pop(context, _EditResult.save(result));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isNew ? '添加自定义按键' : '编辑按键「${widget.existing!['Label'] ?? ''}」',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _labelCtrl,
              decoration: const InputDecoration(
                labelText: '按键上显示的文字（如：作弊、查物）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _keysCtrl,
              decoration: const InputDecoration(
                labelText: '对应的键盘按键（组合键用 + 连接，如 LeftShift+R）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in _commonKeys)
                  ActionChip(
                    label: Text(k, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () => setState(() => _keysCtrl.text = k),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('触发方式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Tap', label: Text('点一下')),
                ButtonSegment(value: 'Hold', label: Text('按住不放')),
                ButtonSegment(value: 'Toggle', label: Text('点按锁定')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Text('按键大小', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text('${_sizePx.round()}', style: const TextStyle(fontSize: 12.5)),
              ],
            ),
            Slider(
              value: _sizePx,
              min: 44,
              max: 140,
              divisions: 24,
              onChanged: (v) => setState(() => _sizePx = v),
            ),
            const Text('按键颜色', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final hex in _colorPalette)
                  GestureDetector(
                    onTap: () => setState(() => _colorHex = hex),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: _parseHex(hex, Colors.blueGrey),
                        shape: BoxShape.circle,
                        border: _colorHex.toUpperCase() == hex.toUpperCase()
                            ? Border.all(color: cs.primary, width: 3)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('显示此按键'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            if (_modId.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('没装对应模组时自动隐藏'),
                subtitle: Text('关联模组：$_modId', style: const TextStyle(fontSize: 11.5)),
                value: _onlyWhenLoaded,
                onChanged: (v) => setState(() => _onlyWhenLoaded = v),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!_isNew)
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, const _EditResult.remove()),
                    style: TextButton.styleFrom(foregroundColor: cs.error),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('删除'),
                  ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(onPressed: _submit, child: const Text('保存')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Portrait management page
// ---------------------------------------------------------------------------

/// Visual manager for ScreenKeyOverlay (ModFixes/ScreenKeyOverlay/config.json & presets/*.json).
/// Position editing happens in a dedicated full-screen landscape editor for pixel-accurate placement.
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
      final raw = await NativeBridge.instance.call('getScreenKeyState');
      if (raw is Map && mounted) {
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
      if (!silent) widget.onToast('读取按键设置失败：$e');
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _activePreset {
    if (_presets.isEmpty) return null;
    final activeId = (_config['ActivePresetId'] ?? 'default-smart').toString();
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
      final saved = await NativeBridge.instance.call('saveScreenKeyConfig', {'config': next});
      if (saved is Map && mounted) {
        setState(() => _config = Map<String, dynamic>.from(saved));
      }
    } catch (e) {
      widget.onToast('保存按键设置失败：$e');
    }
  }

  Future<void> _persistActivePreset(List<Map<String, dynamic>> nextButtons) async {
    final preset = _activePreset;
    if (preset == null) return;
    final updated = Map<String, dynamic>.from(preset)..['Buttons'] = nextButtons;
    setState(() {
      final idx = _presets.indexWhere((p) => p['Id'] == preset['Id']);
      if (idx >= 0) _presets[idx] = updated;
    });
    try {
      await NativeBridge.instance.call('saveScreenKeyPreset', {'preset': updated});
    } catch (e) {
      widget.onToast('保存预设失败：$e');
    }
  }

  Future<void> _openLandscapeEditor() async {
    NativeBridge.instance.haptic('confirm');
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
    NativeBridge.instance.haptic('confirm');
    try {
      final res = await NativeBridge.instance.call('encodeScreenKeyShareCode', {'preset': preset});
      if (res is Map && res['code'] != null) {
        widget.onToast('已复制按键分享码，发给好友即可导入');
      }
    } catch (e) {
      widget.onToast('生成分享码失败：$e');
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

    NativeBridge.instance.haptic('confirm');
    try {
      final saved = await NativeBridge.instance.call('importScreenKeyShareCode', {'code': code});
      if (saved is Map) {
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
      await NativeBridge.instance.call('createScreenKeyPreset', {
        'name': name,
        'copyFromPresetId': _activePreset?['Id']?.toString(),
      });
      await _load(silent: true);
      widget.onToast('已创建方案「$name」');
    } catch (e) {
      widget.onToast('创建失败：$e');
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
      await NativeBridge.instance.call('deleteScreenKeyPreset', {'id': id});
      await _load();
      widget.onToast('已删除方案');
    } catch (e) {
      widget.onToast('删除失败：$e');
    }
  }

  void _addButtonFromMod(Map<String, dynamic> mod) {
    final buttons = _activeButtons;
    final modId = (mod['modId'] ?? '').toString();
    if (buttons.any((b) => (b['ModId'] ?? '').toString().toLowerCase() == modId.toLowerCase())) {
      widget.onToast('当前方案里已经有这个模组的按键了');
      return;
    }
    final idx = buttons.length;
    final col = idx ~/ 5;
    final row = idx % 5;
    buttons.add({
      'Id': 'mod-${modId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
      'Label': (mod['label'] ?? '键').toString(),
      'Keys': List<String>.from((mod['keys'] as List? ?? ['P']).map((e) => e.toString())),
      'Mode': 'Tap',
      'ModId': modId,
      'ModName': (mod['modName'] ?? '').toString(),
      'OnlyWhenModLoaded': true,
      'XRatio': (0.11 + col * 0.09).clamp(0.05, 0.88),
      'YRatio': (0.28 + row * 0.13).clamp(0.12, 0.86),
      'SizePx': 64,
      'ColorHex': (mod['colorHex'] ?? '#335C81').toString(),
      'Enabled': true,
    });
    NativeBridge.instance.haptic('confirm');
    _persistActivePreset(buttons);
    widget.onToast('已添加「${mod['label']}」按键，可进入横屏微调位置');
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
                            if (activePreset != null && activePreset['Id'] != 'default-smart')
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
                                      NativeBridge.instance.haptic();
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

                  if (_discovered.isNotEmpty) ...[
                    GlassSurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('已识别的模组快捷键', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            '根据你安装的模组自动识别，点一下即可加入当前方案',
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final m in _discovered)
                                ActionChip(
                                  avatar: const Icon(Icons.add_circle_outline_rounded, size: 16),
                                  label: Text(
                                    '${m['label']} (${(m['keys'] as List).join('+')}) · ${m['modName']}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  onPressed: () => _addButtonFromMod(m),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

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
                          title: const Text('进游戏时默认收起'),
                          subtitle: const Text('只显示小键盘图标，点击后再展开所有按键'),
                          value: _config['StartCollapsed'] == true,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['StartCollapsed'] = v),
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

class _LandscapeKeyEditorPage extends StatefulWidget {
  final Map<String, dynamic> initialConfig;
  final Map<String, dynamic>? initialPreset;
  final void Function(String msg) onToast;

  const _LandscapeKeyEditorPage({
    required this.initialConfig,
    required this.initialPreset,
    required this.onToast,
  });

  @override
  State<_LandscapeKeyEditorPage> createState() => _LandscapeKeyEditorPageState();
}

class _LandscapeKeyEditorPageState extends State<_LandscapeKeyEditorPage> {
  late Map<String, dynamic> _config;
  Map<String, dynamic>? _preset;
  String? _selectedId;
  bool _dirty = false;
  bool _exiting = false;
  bool _orientationRestored = false;

  @override
  void initState() {
    super.initState();
    _config = Map<String, dynamic>.from(widget.initialConfig);
    _preset = widget.initialPreset == null ? null : Map<String, dynamic>.from(widget.initialPreset!);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _restorePortrait() async {
    if (_orientationRestored) return;
    _orientationRestored = true;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    if (!_orientationRestored) {
      _orientationRestored = true;
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    }
    super.dispose();
  }

  List<Map<String, dynamic>> get _buttons {
    final raw = _preset?['Buttons'];
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  void _setLocalButtons(List<Map<String, dynamic>> next) {
    if (_preset == null) return;
    setState(() {
      _preset = Map<String, dynamic>.from(_preset!)..['Buttons'] = next;
      _dirty = true;
    });
  }

  Future<void> _savePreset() async {
    if (_preset == null) return;
    try {
      await NativeBridge.instance.call('saveScreenKeyPreset', {'preset': _preset});
    } catch (e) {
      widget.onToast('保存按键位置失败：$e');
    }
  }

  Future<void> _saveConfig() async {
    try {
      await NativeBridge.instance.call('saveScreenKeyConfig', {'config': _config});
    } catch (e) {
      widget.onToast('保存按键设置失败：$e');
    }
  }

  Future<void> _addButton() async {
    if (_preset == null) {
      widget.onToast('当前没有可编辑的方案');
      return;
    }
    final res = await _showButtonEditor(context);
    if (res == null || res.button == null) return;
    final buttons = _buttons;
    final n = buttons.length;
    final b = Map<String, dynamic>.from(res.button!);
    b['XRatio'] = (0.16 + (n % 4) * 0.09).clamp(0.05, 0.88);
    b['YRatio'] = (0.30 + (n ~/ 4) * 0.14).clamp(0.12, 0.84);
    buttons.add(b);
    _setLocalButtons(buttons);
    await _savePreset();
    widget.onToast('已添加按键，拖动即可调整位置');
  }

  Future<void> _editButton(Map<String, dynamic> b) async {
    final res = await _showButtonEditor(context, existing: b);
    if (res == null) return;
    final buttons = _buttons;
    final idx = buttons.indexWhere((x) => x['Id'] == b['Id']);
    if (idx < 0) return;
    if (res.delete) {
      buttons.removeAt(idx);
      _selectedId = null;
    } else if (res.button != null) {
      final updated = Map<String, dynamic>.from(res.button!);
      updated['XRatio'] = b['XRatio'];
      updated['YRatio'] = b['YRatio'];
      buttons[idx] = updated;
    }
    _setLocalButtons(buttons);
    await _savePreset();
  }

  Future<void> _finish() async {
    if (_exiting) return;
    _exiting = true;
    NativeBridge.instance.haptic('confirm');
    if (_dirty) {
      await _savePreset();
      await _saveConfig();
    }
    // Restore portrait BEFORE popping (with zero reverse route slide) so the OS rotation
    // transitions directly from the landscape editor into the portrait page in one smooth motion.
    await _restorePortrait();
    if (mounted) {
      Navigator.of(context).pop((config: _config, preset: _preset));
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _config['Enabled'] != false;
    final opacity = ((_config['Opacity'] as num?)?.toDouble() ?? 0.78).clamp(0.1, 1.0);
    final scale = ((_config['GlobalScale'] as num?)?.toDouble() ?? 1.0).clamp(0.4, 2.0);
    final shape = (_config['ButtonShape'] ?? 'rounded').toString();
    final buttons = _buttons;
    final presetName = (_preset?['Name'] ?? '当前方案').toString();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            final pillX = ((_config['TogglePillXRatio'] as num?)?.toDouble() ?? 0.11).clamp(0.01, 0.95);
            final pillY = ((_config['TogglePillYRatio'] as num?)?.toDouble() ?? 0.14).clamp(0.01, 0.95);
            final pxScale = h / _kReferenceScreenHeightPx;
            const minHit = 40.0;

            return Stack(
              children: [
                _StardewHudBackdrop(large: true, enabled: enabled),

                // Collapsed keyboard pill
                Builder(builder: (_) {
                  final size = (44 * pxScale * scale).clamp(24.0, 44.0);
                  final hit = size < minHit ? minHit : size;
                  return Positioned(
                    left: pillX * w - (hit - size) / 2,
                    top: pillY * h - (hit - size) / 2,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onPanUpdate: (d) {
                        setState(() {
                          _config['TogglePillXRatio'] =
                              double.parse(((pillX * w + d.delta.dx) / w).clamp(0.01, 0.95).toStringAsFixed(4));
                          _config['TogglePillYRatio'] =
                              double.parse(((pillY * h + d.delta.dy) / h).clamp(0.01, 0.92).toStringAsFixed(4));
                          _dirty = true;
                        });
                      },
                      onPanEnd: (_) => _saveConfig(),
                      child: SizedBox(
                        width: hit,
                        height: hit,
                        child: Center(
                          child: Opacity(
                            opacity: enabled ? opacity : 0.4,
                            child: Container(
                              width: size,
                              height: size,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white60, width: 1.2),
                              ),
                              child: Icon(Icons.keyboard_rounded, size: size * 0.55, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),

                // Buttons
                for (final b in buttons)
                  Builder(builder: (_) {
                    final bx = ((b['XRatio'] as num?)?.toDouble() ?? 0.12).clamp(0.0, 0.97);
                    final by = ((b['YRatio'] as num?)?.toDouble() ?? 0.3).clamp(0.0, 0.95);
                    final size = (((b['SizePx'] as num?)?.toDouble() ?? 64) * scale * pxScale).clamp(26.0, 80.0);
                    final hit = size < minHit ? minHit : size;
                    return Positioned(
                      left: bx * w - (hit - size) / 2,
                      top: by * h - (hit - size) / 2,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () {
                          setState(() => _selectedId = b['Id']?.toString());
                          _editButton(b);
                        },
                        onPanStart: (_) => setState(() => _selectedId = b['Id']?.toString()),
                        onPanUpdate: (d) {
                          final nx = ((bx * w + d.delta.dx) / w).clamp(0.0, 0.97);
                          final ny = ((by * h + d.delta.dy) / h).clamp(0.0, 0.95);
                          final list = _buttons;
                          final i = list.indexWhere((x) => x['Id'] == b['Id']);
                          if (i < 0) return;
                          list[i] = Map<String, dynamic>.from(list[i])
                            ..['XRatio'] = double.parse(nx.toStringAsFixed(4))
                            ..['YRatio'] = double.parse(ny.toStringAsFixed(4));
                          _setLocalButtons(list);
                        },
                        onPanEnd: (_) => _savePreset(),
                        child: SizedBox(
                          width: hit,
                          height: hit,
                          child: Center(
                            child: _KeyChip(
                              data: b,
                              size: size,
                              opacity: enabled ? opacity : 0.0,
                              circle: shape == 'circle',
                              selected: _selectedId == b['Id'],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                // Top floating control bar
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  presetName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Text(
                                  '拖动调整位置 · 点一下编辑按键',
                                  style: TextStyle(color: Colors.white70, fontSize: 10.5),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            FilledButton.tonalIcon(
                              onPressed: _addButton,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('添加按键'),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: _finish,
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('完成'),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
