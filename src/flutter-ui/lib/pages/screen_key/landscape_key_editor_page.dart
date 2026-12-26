part of '../screen_key_page.dart';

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

class _LandscapeKeyEditorPageState extends State<_LandscapeKeyEditorPage> with LocalizedState<_LandscapeKeyEditorPage> {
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
      await LauncherApi.instance.screenKey.savePreset(_preset!);
    } catch (e) {
      widget.onToast(l10n.couldNotSavePositions(formatRpcError(e, l10n)));
    }
  }

  Future<void> _saveConfig() async {
    try {
      await LauncherApi.instance.screenKey.saveConfig(_config);
    } catch (e) {
      widget.onToast(l10n.couldNotSaveKeys(formatRpcError(e, l10n)));
    }
  }

  void _moveGroup(Offset delta, double width, double height) {
    if (width <= 0 || height <= 0) return;

    final pillX = ((_config['TogglePillXRatio'] as num?)?.toDouble() ?? 0.11).clamp(0.01, 0.95);
    final pillY = ((_config['TogglePillYRatio'] as num?)?.toDouble() ?? 0.14).clamp(0.01, 0.95);
    final buttons = _buttons;
    var minX = pillX;
    var maxX = pillX;
    var minY = pillY;
    var maxY = pillY;
    for (final button in buttons) {
      final x = (button['XRatio'] as num?)?.toDouble() ?? 0.12;
      final y = (button['YRatio'] as num?)?.toDouble() ?? 0.30;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    final minDx = 0.01 - minX;
    final maxDx = 0.94 - maxX;
    final minDy = 0.01 - minY;
    final maxDy = 0.92 - maxY;
    final dx = minDx <= maxDx ? (delta.dx / width).clamp(minDx, maxDx) : 0.0;
    final dy = minDy <= maxDy ? (delta.dy / height).clamp(minDy, maxDy) : 0.0;
    if (dx == 0 && dy == 0) return;

    setState(() {
      _config['TogglePillXRatio'] = pillX + dx;
      _config['TogglePillYRatio'] = pillY + dy;
      for (final button in buttons) {
        button['XRatio'] = ((button['XRatio'] as num?)?.toDouble() ?? 0.12) + dx;
        button['YRatio'] = ((button['YRatio'] as num?)?.toDouble() ?? 0.30) + dy;
      }
      if (_preset != null) _preset = Map<String, dynamic>.from(_preset!)..['Buttons'] = buttons;
      _dirty = true;
    });
  }

  Future<void> _addButton() async {
    if (_preset == null) {
      widget.onToast(l10n.noEditableProfile);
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
    widget.onToast(l10n.keyAddedDragToMoveIt);
  }

  Future<void> _editButton(Map<String, dynamic> b) async {
    final res = await _showButtonEditor(context, existing: b);
    if (res == null) return;
    final buttons = _buttons;
    final idx = buttons.indexWhere((x) => x['Id'] == b['Id']);
    if (idx < 0) return;
    List<String> oldKeys = b['Keys'] is List
        ? List<String>.from((b['Keys'] as List).map((x) => x.toString().trim()))
        : const [];
    Map<String, dynamic>? updated;
    if (res.delete) {
      buttons.removeAt(idx);
      _selectedId = null;
    } else if (res.button != null) {
      updated = Map<String, dynamic>.from(res.button!);
      updated['XRatio'] = b['XRatio'];
      updated['YRatio'] = b['YRatio'];
      buttons[idx] = updated;
    }
    _setLocalButtons(buttons);
    await _savePreset();

    if (updated != null && res.syncModConfig) {
      final newKeys = updated['Keys'] is List
          ? List<String>.from((updated['Keys'] as List).map((x) => x.toString().trim()))
          : const <String>[];
      final changed = oldKeys.length != newKeys.length ||
          List.generate(newKeys.length, (i) => oldKeys[i].toLowerCase() != newKeys[i].toLowerCase()).any((d) => d);
      final modId = (updated['ModId'] ?? '').toString().trim();
      final bindingKey = (updated['BindingKey'] ?? '').toString().trim();
      final hasSpecial = newKeys.any((k) => k.toUpperCase() == 'SMAPI_COMMAND');
      if (changed && modId.isNotEmpty && bindingKey.isNotEmpty && newKeys.isNotEmpty && !hasSpecial) {
        try {
          final syncRes = await LauncherApi.instance.screenKey.syncModConfigHotkey(
            modId: modId,
            bindingKey: bindingKey,
            keys: newKeys,
          );
          if (!mounted) return;
          if (syncRes.synced) {
            widget.onToast(l10n.syncedModConfigToast(syncRes.updatedValue));
          } else {
            widget.onToast(l10n.syncModConfigSkippedToast);
          }
        } catch (_) {
          if (mounted) widget.onToast(l10n.syncModConfigSkippedToast);
        }
      }
    }
  }

  Future<void> _finish() async {
    if (_exiting) return;
    _exiting = true;
    LauncherApi.instance.haptic('confirm');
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
    final presetName = (_preset?['Name'] ?? l10n.activeProfile).toString();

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
                      key: const ValueKey('screen-key-toggle-pill'),
                      behavior: HitTestBehavior.translucent,
                      onPanUpdate: (d) => _moveGroup(d.delta, w, h),
                      onPanEnd: (_) async {
                        await Future.wait([_saveConfig(), _savePreset()]);
                      },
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
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AutoMarqueeText(
                                    presetName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  AutoMarqueeText(
                                    l10n.dragToMoveTapToEdit,
                                    style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            FilledButton.tonalIcon(
                              onPressed: _addButton,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(l10n.addKey),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: _finish,
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(l10n.done),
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
