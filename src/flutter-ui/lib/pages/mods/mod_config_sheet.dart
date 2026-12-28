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

class _ModConfigSheetState extends State<_ModConfigSheet> with LocalizedState<_ModConfigSheet> {
  static final Map<String, Map<String, String>> _translationCache = {};

  late TextEditingController _rawCtrl;
  late List<Map<String, dynamic>> _fields;
  final _nestedDrafts = <int, String>{};
  final _invalidNumbers = <int, String>{};
  Map<String, String> _translatedLabels = {};
  bool _showMachineTranslations = true;
  bool _translating = false;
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
    final cached = _translationCache[widget.mod.uniqueId];
    if (cached != null) {
      _translatedLabels = Map<String, String>.from(cached);
    }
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
      throw FormatException(l10n.invalidFieldNumber(key.toString()));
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
          l10n.fieldError(_fields[draft.key]['key'].toString(), formatRpcError(e, l10n)),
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
      widget.onError(l10n.noEditableFields);
      return;
    }
    final oldMeta = <String, ({String? label, String? description})>{
      for (final f in _fields)
        (f['key'] ?? '').toString(): (
          label: f['label']?.toString(),
          description: f['description']?.toString(),
        ),
    };
    final nextFields = parsed.fields.map((f) {
      final copy = Map<String, dynamic>.from(f);
      final meta = oldMeta[(copy['key'] ?? '').toString()];
      if (meta != null) {
        if (meta.label != null && meta.label!.isNotEmpty) copy['label'] = meta.label;
        if (meta.description != null && meta.description!.isNotEmpty) copy['description'] = meta.description;
      }
      return copy;
    }).toList();
    setState(() {
      _fields = nextFields;
      _formMode = true;
    });
  });

  bool _isZhHans(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return locale.languageCode == 'zh' && locale.scriptCode != 'Hant';
  }

  Future<void> _toggleTranslateKeys() async {
    if (_translating || _busy) return;
    final pendingKeys = _fields
        .where((f) {
          final key = (f['key'] ?? '').toString();
          final localLabel = (f['label'] ?? '').toString().trim();
          return key.isNotEmpty && localLabel.isEmpty && !_translatedLabels.containsKey(key);
        })
        .map((f) => (f['key'] ?? '').toString())
        .toList();

    if (pendingKeys.isEmpty) {
      if (_translatedLabels.isNotEmpty) {
        setState(() => _showMachineTranslations = !_showMachineTranslations);
      }
      return;
    }

    setState(() => _translating = true);
    try {
      final result = await LauncherApi.instance.mods.translateModConfigKeys(pendingKeys);
      if (!mounted) return;
      if (result.isNotEmpty) {
        _translatedLabels.addAll(result);
        _translationCache[widget.mod.uniqueId] = Map<String, String>.from(_translatedLabels);
      }
      setState(() => _showMachineTranslations = true);
    } catch (e) {
      if (mounted) {
        widget.onError(formatRpcError(e, l10n));
      }
    } finally {
      if (mounted) setState(() => _translating = false);
    }
  }

  bool _isStringBoolTrue(Object? raw) =>
      (raw ?? '').toString().trim().toLowerCase() == 'true';

  String _formatStringBool(Object? prevRaw, bool nextValue) {
    final prev = (prevRaw ?? '').toString().trim();
    final capitalized = prev.isNotEmpty && prev[0] == prev[0].toUpperCase() && prev[0] != prev[0].toLowerCase();
    if (capitalized) return nextValue ? 'True' : 'False';
    return nextValue ? 'true' : 'false';
  }

  Future<void> _save() => _runConfigAction(() async {
    if (_formMode) await _applyFormDrafts();
    if (!mounted) return;
    if (_rawCtrl.text.trim().isEmpty) {
      throw FormatException(l10n.configurationCannotBeEmpty);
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
        final message = formatRpcError(e, l10n);
        widget.onError(saving ? l10n.saveFailed(message) : message);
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
        sheetBottomPadding(context),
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
                        l10n.modSettingsSafeSave,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_formMode && _fields.isNotEmpty && _isZhHans(context)) ...[
                  IconButton.filledTonal(
                    tooltip: _translatedLabels.isNotEmpty && _showMachineTranslations
                        ? l10n.showOriginalConfigKeys
                        : l10n.translateConfigKeys,
                    onPressed: (_busy || _translating) ? null : _toggleTranslateKeys,
                    style: IconButton.styleFrom(
                      backgroundColor: _translatedLabels.isNotEmpty && _showMachineTranslations
                          ? cs.primaryContainer
                          : null,
                      foregroundColor: _translatedLabels.isNotEmpty && _showMachineTranslations
                          ? cs.onPrimaryContainer
                          : null,
                    ),
                    icon: _translating
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.primary,
                            ),
                          )
                        : const Icon(Icons.translate_rounded, size: 18),
                  ),
                  const SizedBox(width: 6),
                ],
                FilledButton.tonal(
                  onPressed: _busy ? null : _toggleMode,
                  child: Text(
                    _formMode ? l10n.codeView : l10n.formView,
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
                        final localLabel = (f['label'] ?? '').toString().trim();
                        final machineLabel = _showMachineTranslations
                            ? (_translatedLabels[key] ?? '').trim()
                            : '';
                        final displayLabel = localLabel.isNotEmpty ? localLabel : machineLabel;
                        final description = (f['description'] ?? '').toString().trim();
                        return GlassSurfaceCard(
                          borderRadius: 16,
                          tintColor: cs.surfaceContainer,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (displayLabel.isNotEmpty) ...[
                                      Text(
                                        displayLabel,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        key,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontFamily: 'monospace',
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ] else
                                      Text(
                                        key,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    if (description.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (type == 'bool')
                                Switch(
                                  value: f['value'] == true,
                                  onChanged: _busy
                                      ? null
                                      : (v) => _updateField(i, v),
                                )
                              else if (type == 'string_bool')
                                Switch(
                                  value: _isStringBoolTrue(f['value']),
                                  onChanged: _busy
                                      ? null
                                      : (v) => _updateField(i, _formatStringBool(f['value'], v)),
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
                                    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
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
                                          ? l10n.enterAValidNumber
                                          : null,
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
                      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: cs.surfaceContainerLowest,
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? l10n.working : l10n.saveConfig),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
