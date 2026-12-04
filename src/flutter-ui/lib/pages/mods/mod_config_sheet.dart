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
  final _nestedDrafts = <int, String>{};
  final _invalidNumbers = <int, String>{};
  bool _formMode = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _rawCtrl = TextEditingController(text: widget.initialRaw);
    _fields = widget.initialFields
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    _formMode = _fields.isNotEmpty;
  }

  @override
  void dispose() {
    _rawCtrl.dispose();
    super.dispose();
  }

  void _updateField(int idx, Object? nextVal) {
    setState(() {
      _fields[idx]['value'] = nextVal;
      _syncRawFromFields();
    });
  }

  void _syncRawFromFields() {
    final entries = _fields.map((field) {
      final value = field['value'];
      final encoded = field['type'] == 'json' ? value : jsonEncode(value);
      return '  ${jsonEncode(field['key'])}: $encoded';
    });
    _rawCtrl.text = '{\n${entries.join(',\n')}\n}';
  }

  void _editNumber(int idx, String text) {
    final number = num.tryParse(text);
    if (number == null || !number.isFinite) {
      setState(() => _invalidNumbers[idx] = text);
      return;
    }
    _invalidNumbers.remove(idx);
    _updateField(idx, number);
  }

  Future<void> _applyFormDrafts() async {
    if (_invalidNumbers.isNotEmpty) {
      final key = _fields[_invalidNumbers.keys.first]['key'];
      throw FormatException('「$key」请输入有效数字');
    }
    if (_nestedDrafts.isEmpty) return;

    final validated = <int, String>{};
    for (final draft in _nestedDrafts.entries) {
      try {
        final parsed = await LauncherApi.instance.mods.parseModConfigText(
          draft.value,
        );
        validated[draft.key] = parsed.normalized;
      } catch (e) {
        throw FormatException(
          '「${_fields[draft.key]['key']}」${formatRpcError(e)}',
        );
      }
      if (!mounted) return;
    }
    setState(() {
      for (final field in validated.entries) {
        _fields[field.key]['value'] = field.value;
      }
      _nestedDrafts.clear();
      _syncRawFromFields();
    });
  }

  Future<void> _toggleMode() => _runConfigAction(() async {
    if (_formMode) {
      await _applyFormDrafts();
      if (mounted) setState(() => _formMode = false);
      return;
    }

    final parsed = await LauncherApi.instance.mods.parseModConfigText(
      _rawCtrl.text,
    );
    if (!mounted) return;
    if (parsed.fields.isEmpty) {
      widget.onError('这份配置没有可编辑的顶层字段，请使用代码视图');
      return;
    }
    setState(() {
      _fields = parsed.fields;
      _formMode = true;
    });
  });

  Future<void> _save() => _runConfigAction(() async {
    if (_formMode) await _applyFormDrafts();
    if (!mounted) return;
    if (_rawCtrl.text.trim().isEmpty) {
      throw const FormatException('配置内容不能为空');
    }
    await LauncherApi.instance.mods.writeModConfig(
      widget.mod.folderPath,
      _rawCtrl.text,
    );
    if (!mounted) return;
    LauncherApi.instance.haptic('confirm');
    widget.onSaved();
    Navigator.pop(context);
  }, saving: true);

  Future<void> _runConfigAction(
    Future<void> Function() action, {
    bool saving = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        final message = formatRpcError(e);
        widget.onError(saving ? '保存失败：$message' : message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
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
                      Text(
                        widget.mod.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '模组配置（保存时自动防损坏）',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: _busy ? null : _toggleMode,
                  child: Text(
                    _formMode ? '代码视图' : '常规视图',
                    style: const TextStyle(fontSize: 12),
                  ),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  key,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                              if (type == 'bool')
                                Switch(
                                  value: f['value'] == true,
                                  onChanged: _busy
                                      ? null
                                      : (v) => _updateField(i, v),
                                )
                              else
                                SizedBox(
                                  width: 140,
                                  child: TextFormField(
                                    initialValue:
                                        _nestedDrafts[i] ??
                                        _invalidNumbers[i] ??
                                        '${f['value'] ?? ''}',
                                    readOnly: _busy,
                                    keyboardType: type == 'number'
                                        ? TextInputType.number
                                        : TextInputType.text,
                                    textAlign: type == 'number'
                                        ? TextAlign.end
                                        : TextAlign.start,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFamily: 'monospace',
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      filled: true,
                                      fillColor: cs.surfaceContainerLowest,
                                      errorText: _invalidNumbers.containsKey(i)
                                          ? '请输入有效数字'
                                          : null,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onChanged: (val) {
                                      if (type == 'number') {
                                        _editNumber(i, val);
                                      } else if (type == 'json') {
                                        _nestedDrafts[i] = val;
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
                      readOnly: _busy,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: cs.surfaceContainerLowest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? '处理中...' : '保存配置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
