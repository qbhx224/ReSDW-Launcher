import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import 'md3_components.dart';

List<({String id, String label, String baseUrl, String model, String modelHint})> _aiPresets(AppLocalizations l10n) => [
  (
    id: 'deepseek',
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
    modelHint: l10n.deepSeekHint,
  ),
  (
    id: 'kimi',
    label: 'Kimi',
    baseUrl: 'https://api.moonshot.cn/v1',
    model: 'moonshot-v1-8k',
    modelHint: l10n.kimiHint,
  ),
  (
    id: 'siliconflow',
    label: l10n.siliconflow,
    baseUrl: 'https://api.siliconflow.cn/v1',
    model: 'Qwen/Qwen2.5-7B-Instruct',
    modelHint: l10n.siliconFlowHint,
  ),
  (
    id: 'zhipu',
    label: l10n.zhipuGlm,
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    model: 'glm-4-flash',
    modelHint: l10n.zhipuHint,
  ),
  (
    id: 'custom',
    label: l10n.customProvider,
    baseUrl: '',
    model: '',
    modelHint: l10n.fetchModelsOrEnterAModel,
  ),
];

Future<AiDiagnosisConfig?> showAiConfigSheet({
  required BuildContext context,
  required void Function(String msg) onToast,
}) async {
  AiDiagnosisConfig current = const AiDiagnosisConfig();
  try {
    current = await LauncherApi.instance.system.getAiConfig();
  } catch (_) {}
  if (!context.mounted) return null;

  return showModalBottomSheet<AiDiagnosisConfig?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AiConfigSheetBody(initial: current, onToast: onToast),
  );
}

class _AiConfigSheetBody extends StatefulWidget {
  final AiDiagnosisConfig initial;
  final void Function(String msg) onToast;

  const _AiConfigSheetBody({required this.initial, required this.onToast});

  @override
  State<_AiConfigSheetBody> createState() => _AiConfigSheetBodyState();
}

class _AiConfigSheetBodyState extends State<_AiConfigSheetBody> with LocalizedState<_AiConfigSheetBody> {
  late String _preset;
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _apiKeyCtrl;
  bool _clearKey = false;
  bool _obscureKey = true;
  bool _saving = false;
  bool _fetchingModels = false;
  List<String> _fetchedModels = const [];

  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final presets = _aiPresets(l10n);
    final knownIds = presets.map((p) => p.id).toSet();
    _preset = knownIds.contains(widget.initial.preset) ? widget.initial.preset : 'custom';
    final initialPresetObj = presets.firstWhere(
      (p) => p.id == _preset,
      orElse: () => presets.last,
    );
    _baseUrlCtrl = TextEditingController(
      text: _preset == 'custom' ? widget.initial.baseUrl : initialPresetObj.baseUrl,
    );
    _modelCtrl = TextEditingController(
      text: widget.initial.model.isNotEmpty ? widget.initial.model : initialPresetObj.model,
    );
    _apiKeyCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleFetchModels() async {
    final url = _baseUrlCtrl.text.trim();
    final typedKey = _apiKeyCtrl.text.trim();
    final hasExistingKey = widget.initial.hasApiKey && !_clearKey;
    if (url.isEmpty || !url.toLowerCase().startsWith('https://')) {
      widget.onToast(l10n.enterAnEndpointStartingWithHttps);
      return;
    }
    if (typedKey.isEmpty && !hasExistingKey) {
      widget.onToast(l10n.apiKeyRequiredForModels);
      return;
    }
    LauncherApi.instance.haptic();
    setState(() => _fetchingModels = true);
    try {
      final models = await LauncherApi.instance.system.fetchAiModels(
        baseUrl: url,
        apiKey: typedKey.isNotEmpty ? typedKey : null,
      );
      if (!mounted) return;
      setState(() => _fetchedModels = models);
      if (models.length == 1) {
        _modelCtrl.text = models.first;
        widget.onToast(l10n.selectedModel(models.first));
      } else {
        final picked = await _pickModelDialog(context, models, _modelCtrl.text.trim());
        if (picked != null && picked.isNotEmpty && mounted) {
          _modelCtrl.text = picked;
        }
      }
    } catch (e) {
      widget.onToast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  Future<void> _save() async {
    final url = _baseUrlCtrl.text.trim();
    final model = _modelCtrl.text.trim();
    final key = _apiKeyCtrl.text.trim();
    if (url.isNotEmpty && !url.toLowerCase().startsWith('https://')) {
      widget.onToast(l10n.endpointMustStartWithHttps);
      return;
    }
    LauncherApi.instance.haptic('confirm');
    setState(() => _saving = true);
    try {
      final saved = await LauncherApi.instance.system.saveAiConfig(
        preset: _preset,
        baseUrl: url,
        model: model,
        apiKey: key.isNotEmpty ? key : null,
        clearApiKey: _clearKey,
      );
      if (mounted) Navigator.of(context).pop(saved);
      widget.onToast(l10n.aiSettingsSaved);
    } catch (e) {
      widget.onToast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = _aiPresets(l10n);
    final currentPreset = presets.firstWhere(
      (p) => p.id == _preset,
      orElse: () => presets.last,
    );
    final isCustom = _preset == 'custom';
    final hasExistingKey = widget.initial.hasApiKey && !_clearKey;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, sheetBottomPadding(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 20, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(
                  l10n.aiAnalysisSettings,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                )),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.aiSettingsDetail,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.45),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final p in presets)
                  ChoiceChip(
                    label: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    selected: _preset == p.id,
                    onSelected: (_) {
                      LauncherApi.instance.haptic();
                      setState(() {
                        _preset = p.id;
                        _fetchedModels = const [];
                        if (p.id == 'custom') {
                          _baseUrlCtrl.clear();
                          _modelCtrl.clear();
                        } else {
                          _baseUrlCtrl.text = p.baseUrl;
                          _modelCtrl.text = p.model;
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _baseUrlCtrl,
              enabled: isCustom,
              readOnly: !isCustom,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              decoration: InputDecoration(
                labelText: isCustom ? l10n.baseUrl : l10n.baseUrlPreset,
                hintText: isCustom ? 'https://your-endpoint.example/v1' : null,
                isDense: true,
                filled: !isCustom,
                fillColor: !isCustom ? cs.surfaceContainerHighest.withValues(alpha: 0.42) : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyCtrl,
              obscureText: _obscureKey,
              textInputAction: TextInputAction.next,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              decoration: InputDecoration(
                labelText: l10n.apiKey,
                hintText: hasExistingKey
                    ? l10n.savedLeaveBlankToKeep(widget.initial.maskedApiKey)
                    : l10n.enterSkOrProviderKey,
                isDense: true,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureKey ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                    size: 19,
                  ),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
            ),
            if (hasExistingKey) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _clearKey = true;
                    _apiKeyCtrl.clear();
                  }),
                  icon: Icon(Icons.delete_outline_rounded, size: 16, color: cs.error),
                  label: Text(l10n.clearSavedKey, style: TextStyle(fontSize: 12, color: cs.error)),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _modelCtrl,
                    textInputAction: TextInputAction.done,
                    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      labelText: l10n.modelName,
                      hintText: currentPreset.modelHint,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _fetchingModels ? null : _handleFetchModels,
                  icon: _fetchingModels
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_sync_rounded, size: 16),
                  label: Text(
                    _fetchingModels ? l10n.loading : l10n.getModels,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
            if (_fetchedModels.isNotEmpty) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  ),
                  onPressed: () async {
                    final picked = await _pickModelDialog(context, _fetchedModels, _modelCtrl.text.trim());
                    if (picked != null && picked.isNotEmpty && mounted) {
                      _modelCtrl.text = picked;
                    }
                  },
                  icon: const Icon(Icons.list_alt_rounded, size: 15),
                  label: Text(
                    l10n.chooseFromModel(_fetchedModels.length),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? l10n.savingAi : l10n.saveConfig),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _pickModelDialog(
  BuildContext context,
  List<String> models,
  String currentModel,
) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ModelPickerDialog(models: models, currentModel: currentModel),
  );
}

class _ModelPickerDialog extends StatefulWidget {
  final List<String> models;
  final String currentModel;

  const _ModelPickerDialog({required this.models, required this.currentModel});

  @override
  State<_ModelPickerDialog> createState() => _ModelPickerDialogState();
}

class _ModelPickerDialogState extends State<_ModelPickerDialog> with LocalizedState<_ModelPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filtered = _query.isEmpty
        ? widget.models
        : widget.models.where((m) => m.toLowerCase().contains(_query.toLowerCase())).toList();

    return AlertDialog(
      title: Text(l10n.chooseModel(widget.models.length)),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            LauncherSearchField(
              controller: _searchCtrl,
              hintText: l10n.searchModels,
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        l10n.noMatchingModels,
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final m = filtered[i];
                        final selected = m == widget.currentModel;
                        return ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          title: Text(
                            m,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? cs.primary : cs.onSurface,
                            ),
                          ),
                          trailing: selected
                              ? Icon(Icons.check_circle_rounded, size: 18, color: cs.primary)
                              : null,
                          onTap: () => Navigator.of(context).pop(m),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
