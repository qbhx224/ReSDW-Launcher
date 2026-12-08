part of '../screen_key_page.dart';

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
      if (e?['BindingKey'] != null) 'BindingKey': e!['BindingKey'],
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
                ActionChip(
                  label: const Text('Y (表情)', style: TextStyle(fontSize: 11.5)),
                  onPressed: () => setState(() {
                    _keysCtrl.text = 'Y';
                    if (_labelCtrl.text.trim().isEmpty || _labelCtrl.text.trim() == '按键') {
                      _labelCtrl.text = '表情';
                    }
                  }),
                ),
                ActionChip(
                  label: const Text('SMAPI 命令', style: TextStyle(fontSize: 11.5)),
                  onPressed: () => setState(() {
                    _keysCtrl.text = 'SMAPI_COMMAND';
                    if (_labelCtrl.text.trim().isEmpty || _labelCtrl.text.trim() == '按键') {
                      _labelCtrl.text = '命令';
                    }
                  }),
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
