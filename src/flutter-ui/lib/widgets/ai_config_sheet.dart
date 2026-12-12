import 'package:flutter/material.dart';
import '../api/launcher_api.dart';

const _kAiPresets = <({String id, String label, String baseUrl, String model, String modelHint})>[
  (
    id: 'deepseek',
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
    modelHint: '如 deepseek-chat / deepseek-reasoner',
  ),
  (
    id: 'kimi',
    label: 'Kimi',
    baseUrl: 'https://api.moonshot.cn/v1',
    model: 'moonshot-v1-8k',
    modelHint: '如 kimi-k2.5 / moonshot-v1-8k',
  ),
  (
    id: 'siliconflow',
    label: '硅基流动',
    baseUrl: 'https://api.siliconflow.cn/v1',
    model: 'Qwen/Qwen2.5-7B-Instruct',
    modelHint: '如 Qwen/Qwen2.5-7B-Instruct（免费）',
  ),
  (
    id: 'zhipu',
    label: '智谱 GLM',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    model: 'glm-4-flash',
    modelHint: '如 glm-4-flash（免费）',
  ),
  (
    id: 'custom',
    label: '自定义',
    baseUrl: '',
    model: '',
    modelHint: '点击右侧「获取模型」或手动填写模型名',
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

  final knownIds = _kAiPresets.map((p) => p.id).toSet();
  String preset = knownIds.contains(current.preset) ? current.preset : 'custom';
  final initialPresetObj = _kAiPresets.firstWhere(
    (p) => p.id == preset,
    orElse: () => _kAiPresets.last,
  );
  final baseUrlCtrl = TextEditingController(
    text: preset == 'custom' ? current.baseUrl : initialPresetObj.baseUrl,
  );
  final modelCtrl = TextEditingController(
    text: current.model.isNotEmpty ? current.model : initialPresetObj.model,
  );
  final apiKeyCtrl = TextEditingController();
  bool clearKey = false;
  bool obscureKey = true;
  bool saving = false;
  bool fetchingModels = false;
  List<String> fetchedModels = const [];

  final updated = await showModalBottomSheet<AiDiagnosisConfig?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetCtx) {
      final cs = Theme.of(sheetCtx).colorScheme;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final currentPreset = _kAiPresets.firstWhere(
            (p) => p.id == preset,
            orElse: () => _kAiPresets.last,
          );
          final isCustom = preset == 'custom';
          final hasExistingKey = current.hasApiKey && !clearKey;

          Future<void> handleFetchModels() async {
            final url = baseUrlCtrl.text.trim();
            final typedKey = apiKeyCtrl.text.trim();
            if (url.isEmpty || !url.toLowerCase().startsWith('https://')) {
              onToast('请先填写以 https:// 开头的接口地址');
              return;
            }
            if (typedKey.isEmpty && !hasExistingKey) {
              onToast('请先填写 API Key 再获取模型列表');
              return;
            }
            setSheetState(() => fetchingModels = true);
            try {
              final models = await LauncherApi.instance.system.fetchAiModels(
                baseUrl: url,
                apiKey: typedKey.isNotEmpty ? typedKey : null,
              );
              if (!ctx.mounted) return;
              setSheetState(() => fetchedModels = models);
              if (models.length == 1) {
                modelCtrl.text = models.first;
                onToast('已获取并选中模型：${models.first}');
              } else {
                final picked = await _pickModelDialog(ctx, models, modelCtrl.text.trim());
                if (picked != null && picked.isNotEmpty) {
                  modelCtrl.text = picked;
                }
              }
            } catch (e) {
              onToast(e.toString().replaceFirst('Exception: ', ''));
            } finally {
              if (ctx.mounted) setSheetState(() => fetchingModels = false);
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              4,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 19, color: cs.primary),
                      const SizedBox(width: 8),
                      const Text(
                        'AI 日志排错配置',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '配置自己的 API Key 后，可在「SMAPI → 运行日志与排错」中直接出排错报告。Key 仅存在本机私有目录，不会上传或打入诊断包。',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final p in _kAiPresets)
                        ChoiceChip(
                          label: Text(p.label, style: const TextStyle(fontSize: 12.5)),
                          selected: preset == p.id,
                          onSelected: (_) {
                            setSheetState(() {
                              preset = p.id;
                              fetchedModels = const [];
                              if (p.id == 'custom') {
                                baseUrlCtrl.clear();
                                modelCtrl.clear();
                              } else {
                                baseUrlCtrl.text = p.baseUrl;
                                modelCtrl.text = p.model;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: baseUrlCtrl,
                    enabled: isCustom,
                    readOnly: !isCustom,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: isCustom ? '接口地址（Base URL）' : '接口地址（官方预设已锁定）',
                      hintText: isCustom ? 'https://your-endpoint.example/v1' : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: apiKeyCtrl,
                    obscureText: obscureKey,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      hintText: hasExistingKey
                          ? '已保存（${current.maskedApiKey}），留空则保持不变'
                          : '请输入 sk-... 或厂商 API Key',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureKey ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          size: 19,
                        ),
                        onPressed: () => setSheetState(() => obscureKey = !obscureKey),
                      ),
                    ),
                  ),
                  if (hasExistingKey) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setSheetState(() {
                          clearKey = true;
                          apiKeyCtrl.clear();
                        }),
                        icon: Icon(Icons.delete_outline_rounded, size: 16, color: cs.error),
                        label: Text('清除已保存的 Key', style: TextStyle(fontSize: 12, color: cs.error)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: modelCtrl,
                          decoration: InputDecoration(
                            labelText: '模型名称（Model）',
                            hintText: currentPreset.modelHint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: FilledButton.tonalIcon(
                          onPressed: fetchingModels ? null : handleFetchModels,
                          icon: fetchingModels
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: cs.onSecondaryContainer,
                                  ),
                                )
                              : const Icon(Icons.cloud_sync_rounded, size: 16),
                          label: Text(
                            fetchingModels ? '获取中' : '获取模型',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (fetchedModels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        ),
                        onPressed: () async {
                          final picked = await _pickModelDialog(ctx, fetchedModels, modelCtrl.text.trim());
                          if (picked != null && picked.isNotEmpty) {
                            modelCtrl.text = picked;
                          }
                        },
                        icon: const Icon(Icons.list_alt_rounded, size: 15),
                        label: Text(
                          '从已获取的 ${fetchedModels.length} 个模型中选择',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final url = baseUrlCtrl.text.trim();
                              final model = modelCtrl.text.trim();
                              final key = apiKeyCtrl.text.trim();
                              if (url.isNotEmpty && !url.toLowerCase().startsWith('https://')) {
                                onToast('接口地址必须以 https:// 开头');
                                return;
                              }
                              setSheetState(() => saving = true);
                              try {
                                final saved = await LauncherApi.instance.system.saveAiConfig(
                                  preset: preset,
                                  baseUrl: url,
                                  model: model,
                                  apiKey: key.isNotEmpty ? key : null,
                                  clearApiKey: clearKey,
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop(saved);
                                onToast('已保存 AI 排错接口配置');
                              } catch (e) {
                                onToast(e.toString().replaceFirst('Exception: ', ''));
                              } finally {
                                if (ctx.mounted) setSheetState(() => saving = false);
                              }
                            },
                      child: Text(saving ? '正在保存...' : '保存配置'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  baseUrlCtrl.dispose();
  modelCtrl.dispose();
  apiKeyCtrl.dispose();
  return updated;
}

Future<String?> _pickModelDialog(
  BuildContext context,
  List<String> models,
  String currentModel,
) {
  String query = '';
  return showDialog<String>(
    context: context,
    builder: (dialogCtx) {
      final cs = Theme.of(dialogCtx).colorScheme;
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filtered = query.isEmpty
              ? models
              : models
                  .where((m) => m.toLowerCase().contains(query.toLowerCase()))
                  .toList();
          return AlertDialog(
            title: Text('选择模型（${models.length}）', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: '搜索模型名...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                    ),
                    onChanged: (v) => setDialogState(() => query = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              '没有匹配的模型',
                              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final m = filtered[i];
                              final selected = m == currentModel;
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                                title: Text(
                                  m,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                    color: selected ? cs.primary : cs.onSurface,
                                  ),
                                ),
                                trailing: selected
                                    ? Icon(Icons.check_rounded, size: 18, color: cs.primary)
                                    : null,
                                onTap: () => Navigator.of(ctx).pop(m),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
            ],
          );
        },
      );
    },
  );
}
