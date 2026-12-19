part of '../smapi_page.dart';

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

class _PluginConfigSheetState extends State<_PluginConfigSheet> with LocalizedState<_PluginConfigSheet> {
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
      await LauncherApi.instance.smapi.savePluginConfig(widget.plugin.id, _cfg);
      LauncherApi.instance.haptic('confirm');
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onError(l10n.saveFailed(formatRpcError(e, l10n)));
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
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
        value: val,
        onChanged: (v) {
          LauncherApi.instance.haptic();
          setState(() => _cfg[key] = v);
        },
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
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          textInputAction: TextInputAction.done,
          keyboardType: TextInputType.numberWithOptions(decimal: type != 'int'),
          decoration: InputDecoration(
            labelText: title,
            helperText: subtitle.isNotEmpty ? subtitle : null,
            isDense: true,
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
              runSpacing: 6,
              children: [
                for (final o in opts)
                  ChoiceChip(
                    label: Text(o.label),
                    selected: cur == o.value,
                    onSelected: (_) {
                      LauncherApi.instance.haptic();
                      setState(() => _cfg[key] = o.value);
                    },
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
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: title,
          helperText: subtitle.isNotEmpty ? subtitle : null,
          isDense: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final displayName = l10n.patchName(widget.plugin.id, widget.plugin.name);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, sheetBottomPadding(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              widget.hotReload ? l10n.patchHotReloadHint : l10n.appliesAtNextLaunch,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final field in widget.schema) _buildField(field, cs),
            const SizedBox(height: 12),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? l10n.saving : l10n.saveSettings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

