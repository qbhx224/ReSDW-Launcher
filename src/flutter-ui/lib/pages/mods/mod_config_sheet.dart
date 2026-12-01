part of '../mods_page.dart';

class _ModConfigSheet extends StatefulWidget {
  final ModItem mod;
  final String initialRaw;
  final List<Map<String, dynamic>> initialFields;
  final VoidCallback onSaved;
  final void Function(String msg) onError;

  const _ModConfigSheet({
    required this.mod,
    required this.initialRaw,
    required this.initialFields,
    required this.onSaved,
    required this.onError,
  });

  @override
  State<_ModConfigSheet> createState() => _ModConfigSheetState();
}

class _ModConfigSheetState extends State<_ModConfigSheet> {
  late TextEditingController _rawCtrl;
  late List<Map<String, dynamic>> _fields;
  bool _formMode = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rawCtrl = TextEditingController(text: widget.initialRaw);
    _fields = widget.initialFields.map((e) => Map<String, dynamic>.from(e)).toList();
    _formMode = _fields.isNotEmpty;
  }

  @override
  void dispose() {
    _rawCtrl.dispose();
    super.dispose();
  }

  void _updateField(int idx, dynamic nextVal) {
    setState(() {
      _fields[idx]['value'] = nextVal;
      try {
        final decoded = jsonDecode(_rawCtrl.text);
        if (decoded is Map<String, dynamic>) {
          final key = _fields[idx]['key'].toString();
          if (_fields[idx]['type'] == 'json' && nextVal is String) {
            decoded[key] = jsonDecode(nextVal);
          } else {
            decoded[key] = nextVal;
          }
          _rawCtrl.text = const JsonEncoder.withIndent('  ').convert(decoded);
        }
      } catch (_) {}
    });
  }

  Future<void> _save() async {
    try {
      jsonDecode(_rawCtrl.text);
    } catch (_) {
      widget.onError('配置格式有误，请检查括号或引号后再保存');
      return;
    }
    setState(() => _saving = true);
    try {
      await LauncherApi.instance.mods.writeModConfig(widget.mod.folderPath, _rawCtrl.text);
      LauncherApi.instance.haptic('confirm');
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      widget.onError('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.mod.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('模组配置（保存时自动防损坏）', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (_fields.isNotEmpty)
                  FilledButton.tonal(
                    onPressed: () => setState(() => _formMode = !_formMode),
                    child: Text(_formMode ? '代码视图' : '常规视图', style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _formMode && _fields.isNotEmpty
                  ? ListView.separated(
                      itemCount: _fields.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final f = _fields[i];
                        final type = (f['type'] ?? 'string').toString();
                        final key = (f['key'] ?? '').toString();
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(key, style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace')),
                              ),
                              if (type == 'bool')
                                Switch(
                                  value: f['value'] == true,
                                  onChanged: (v) => _updateField(i, v),
                                )
                              else
                                SizedBox(
                                  width: 140,
                                  child: TextFormField(
                                    initialValue: '${f['value'] ?? ''}',
                                    keyboardType: type == 'number' ? TextInputType.number : TextInputType.text,
                                    textAlign: type == 'number' ? TextAlign.end : TextAlign.start,
                                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      filled: true,
                                      fillColor: cs.surfaceContainerLowest,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onChanged: (val) {
                                      if (type == 'number') {
                                        final n = num.tryParse(val);
                                        if (n != null) _updateField(i, n);
                                      } else {
                                        _updateField(i, val);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    )
                  : TextField(
                      controller: _rawCtrl,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: cs.surfaceContainerLowest,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '保存中...' : '保存配置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
