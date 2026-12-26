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
    constraints: BoxConstraints(
      maxWidth: 560,
      maxHeight: MediaQuery.of(context).size.height * 0.88,
    ),
    builder: (ctx) => _KeyButtonEditorSheet(existing: existing),
  );
}

class _KeyButtonEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const _KeyButtonEditorSheet({this.existing});

  @override
  State<_KeyButtonEditorSheet> createState() => _KeyButtonEditorSheetState();
}

class _KeyButtonEditorSheetState extends State<_KeyButtonEditorSheet> with LocalizedState<_KeyButtonEditorSheet> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _keysCtrl;
  late String _mode;
  late double _sizePx;
  late String _colorHex;
  late bool _enabled;
  late bool _onlyWhenLoaded;
  late String _modId;
  late String _bindingKey;
  late bool _syncModConfig;

  bool get _isNew => widget.existing == null;

  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: (e?['Label'] ?? l10n.key).toString());
    final keys = e != null && e['Keys'] is List
        ? List<String>.from((e['Keys'] as List).map((x) => x.toString()))
        : ['P'];
    _keysCtrl = TextEditingController(text: keys.join('+'));
    _mode = (e?['Mode'] ?? 'Tap').toString();
    _sizePx = ((e?['SizePx'] as num?)?.toDouble() ?? 64).clamp(44, 140).toDouble();
    _colorHex = (e?['ColorHex'] ?? '#335C81').toString();
    _enabled = e?['Enabled'] != false;
    _onlyWhenLoaded = e?['OnlyWhenModLoaded'] == true;
    _modId = (e?['ModId'] ?? '').toString().trim();
    _bindingKey = (e?['BindingKey'] ?? '').toString().trim();
    _syncModConfig = _modId.isNotEmpty && _bindingKey.isNotEmpty;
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
    Navigator.pop(
      context,
      _EditResult.save(
        result,
        syncModConfig: _syncModConfig && _modId.isNotEmpty && _bindingKey.isNotEmpty,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, sheetBottomPadding(context, extra: 16)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isNew ? l10n.addCustomKey : l10n.editKey(widget.existing!['Label'] ?? ''),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _labelCtrl,
              textInputAction: TextInputAction.next,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              decoration: InputDecoration(
                labelText: l10n.label,
                hintText: l10n.keyLabelHint,
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _keysCtrl,
              textInputAction: TextInputAction.done,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              decoration: InputDecoration(
                labelText: l10n.keyBinding,
                hintText: l10n.bindingHint,
                helperText: l10n.shortcutHint,
                isDense: true,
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
                  label: Text(l10n.yEmote, style: TextStyle(fontSize: 11.5)),
                  onPressed: () => setState(() {
                    _keysCtrl.text = 'Y';
                    if (_labelCtrl.text.trim().isEmpty || _labelCtrl.text.trim() == l10n.key) {
                      _labelCtrl.text = l10n.emote;
                    }
                  }),
                ),
                ActionChip(
                  label: Text(l10n.smapiCommand, style: TextStyle(fontSize: 11.5)),
                  onPressed: () => setState(() {
                    _keysCtrl.text = 'SMAPI_COMMAND';
                    if (_labelCtrl.text.trim().isEmpty || _labelCtrl.text.trim() == l10n.key) {
                      _labelCtrl.text = l10n.command;
                    }
                  }),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(l10n.behavior, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'Tap', label: AutoMarqueeText(l10n.tap)),
                ButtonSegment(value: 'Hold', label: AutoMarqueeText(l10n.hold)),
                ButtonSegment(value: 'Toggle', label: AutoMarqueeText(l10n.toggle)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(l10n.keySize, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
            Text(l10n.keyColor, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final hex in _colorPalette)
                  Builder(
                    builder: (_) {
                      final color = _parseHex(hex, Colors.blueGrey);
                      final selected = _colorHex.toUpperCase() == hex.toUpperCase();
                      final checkColor = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                          ? Colors.white
                          : Colors.black87;
                      return InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _colorHex = hex),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(color: cs.onSurface, width: 2.5)
                                : Border.all(color: cs.outlineVariant.withValues(alpha: 0.6), width: 1),
                          ),
                          child: selected ? Icon(Icons.check_rounded, size: 18, color: checkColor) : null,
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.showKey),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            if (_modId.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.hideWhenLinkedModIsMissing),
                subtitle: Text(l10n.linkedMod(_modId), style: const TextStyle(fontSize: 11.5)),
                value: _onlyWhenLoaded,
                onChanged: (v) => setState(() => _onlyWhenLoaded = v),
              ),
            if (_modId.isNotEmpty && _bindingKey.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.syncModConfigTitle),
                subtitle: Text(l10n.syncModConfigSubtitle(_bindingKey), style: const TextStyle(fontSize: 11.5)),
                value: _syncModConfig,
                onChanged: (v) => setState(() => _syncModConfig = v),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!_isNew)
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, const _EditResult.remove()),
                    style: TextButton.styleFrom(foregroundColor: cs.error),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(l10n.delete),
                  ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
                const SizedBox(width: 8),
                FilledButton(onPressed: _submit, child: Text(l10n.save)),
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
