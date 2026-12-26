import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../widgets/md3_components.dart';

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

part 'screen_key/hud_backdrop_widgets.dart';
part 'screen_key/key_button_editor_sheet.dart';
part 'screen_key/landscape_key_editor_page.dart';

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
  'VolumeUp', 'VolumeDown',
  'P', 'I', 'F1', 'F2', 'F3', 'F5', 'F6', 'F7', 'F8',
  'Tab', 'U', 'O', 'K', 'L', 'M', 'G', 'H',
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
  final bool syncModConfig;
  const _EditResult.save(this.button, {this.syncModConfig = false}) : delete = false;
  const _EditResult.remove()
      : button = null,
        delete = true,
        syncModConfig = false;
}

// ---------------------------------------------------------------------------
// Stardew-style HUD reference backdrop (inventory bar, clock/gold box, stamina bar)
// ---------------------------------------------------------------------------


class ScreenKeyPage extends StatefulWidget {
  final void Function(String msg) onToast;

  const ScreenKeyPage({super.key, required this.onToast});

  @override
  State<ScreenKeyPage> createState() => _ScreenKeyPageState();
}

class _ScreenKeyPageState extends State<ScreenKeyPage> with LocalizedState<ScreenKeyPage> {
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
      final raw = await LauncherApi.instance.screenKey.getState();
      if (raw != null && mounted) {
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
      if (!silent) widget.onToast(l10n.couldNotLoadKeys(formatRpcError(e, l10n)));
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _activePreset {
    if (_presets.isEmpty) return null;
    final activeId = (_config['ActivePresetId'] ?? 'profile-default').toString();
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
      final saved = await LauncherApi.instance.screenKey.saveConfig(next);
      if (saved != null && mounted) {
        setState(() => _config = saved);
      }
    } catch (e) {
      widget.onToast(l10n.couldNotSaveKeys(formatRpcError(e, l10n)));
    }
  }

  Future<bool> _persistActivePreset(List<Map<String, dynamic>> nextButtons) async {
    final preset = _activePreset;
    if (preset == null) return false;
    final updated = Map<String, dynamic>.from(preset)..['Buttons'] = nextButtons;
    setState(() {
      final idx = _presets.indexWhere((p) => p['Id'] == preset['Id']);
      if (idx >= 0) _presets[idx] = updated;
    });
    try {
      await LauncherApi.instance.screenKey.savePreset(updated);
      return true;
    } catch (e) {
      if (mounted) {
        final idx = _presets.indexOf(updated);
        if (idx >= 0) setState(() => _presets[idx] = preset);
        widget.onToast(l10n.couldNotSavePreset(formatRpcError(e, l10n)));
      }
      return false;
    }
  }

  Future<void> _openLandscapeEditor() async {
    LauncherApi.instance.haptic('confirm');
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
    LauncherApi.instance.haptic('confirm');
    try {
      final code = await LauncherApi.instance.screenKey.encodeShareCode(preset);
      if (code.isNotEmpty) {
        widget.onToast(l10n.layoutCodeCopied);
      }
    } catch (e) {
      widget.onToast(l10n.couldNotCreateCode(formatRpcError(e, l10n)));
    }
  }

  Future<void> _importShareCode() async {
    String draft = '';
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.importKeyLayout),
        content: TextField(
          maxLines: 3,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: (v) => draft = v,
          style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
          decoration: InputDecoration(
            labelText: l10n.shareCode,
            hintText: l10n.layoutCodeHint(_shareCodePrefix),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, draft.trim()),
            child: Text(l10n.importCodeAction),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;

    LauncherApi.instance.haptic('confirm');
    try {
      final saved = await LauncherApi.instance.screenKey.importShareCode(code);
      if (saved != null) {
        await _load(silent: true);
        widget.onToast(l10n.layoutImported((saved['Name'] ?? saved['Id']).toString()));
      }
    } catch (e) {
      widget.onToast(l10n.invalidLayoutCode);
    }
  }

  Future<void> _createNewPreset() async {
    String draft = '';
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.newKeyLayout),
        content: TextField(
          autofocus: true,
          textInputAction: TextInputAction.done,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: (v) => draft = v,
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          decoration: InputDecoration(
            labelText: l10n.profileName,
            hintText: l10n.layoutNameHint,
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, draft.trim()),
            child: Text(l10n.create),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      await LauncherApi.instance.screenKey.createPreset(
        name,
        copyFromPresetId: _activePreset?['Id']?.toString(),
      );
      await _load(silent: true);
      widget.onToast(l10n.created(name));
    } catch (e) {
      widget.onToast(l10n.couldNotCreateProfile(formatRpcError(e, l10n)));
    }
  }

  Future<void> _deleteActivePreset() async {
    final preset = _activePreset;
    if (preset == null) return;
    final id = (preset['Id'] ?? '').toString();
    if (preset['canDelete'] == false) {
      widget.onToast(l10n.protectedProfile);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteActiveProfile),
        content: Text(l10n.confirmDeleteProfile((preset['Name'] ?? id).toString())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await LauncherApi.instance.screenKey.deletePreset(id);
      await _load();
      widget.onToast(l10n.profileDeleted);
    } catch (e) {
      widget.onToast(l10n.couldNotDelete(formatRpcError(e, l10n)));
    }
  }

  bool _matchesHotkey(Map<String, dynamic> button, Map<String, dynamic> item) {
    final modId = (item['modId'] ?? '').toString().toLowerCase();
    final bindingKey = (item['bindingKey'] ?? '').toString().toLowerCase();
    final buttonMod = (button['ModId'] ?? '').toString().toLowerCase();
    if (buttonMod != modId) return false;
    final buttonBinding = (button['BindingKey'] ?? '').toString().toLowerCase();
    if (bindingKey.isNotEmpty && buttonBinding.isNotEmpty) {
      return buttonBinding == bindingKey;
    }
    final keys = ((item['keys'] as List?) ?? []).join('+').toLowerCase();
    final buttonKeys = ((button['Keys'] as List?) ?? []).join('+').toLowerCase();
    return buttonKeys == keys;
  }

  bool _isHotkeyInPreset(List<Map<String, dynamic>> buttons, Map<String, dynamic> item) =>
      buttons.any((button) => _matchesHotkey(button, item));

  Map<String, dynamic> _buildButtonFromDiscovered(Map<String, dynamic> item, int index) {
    final modId = (item['modId'] ?? '').toString();
    final bindingKey = (item['bindingKey'] ?? '').toString();
    final keys = (item['keys'] as List? ?? ['P']).map((e) => e.toString()).toList();
    final binding = bindingKey.isNotEmpty ? bindingKey : keys.join('-');
    final slug = '$modId-$binding'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final col = index ~/ 5;
    final row = index % 5;
    return {
      'Id': 'mod-$slug',
      'Label': (item['label'] ?? l10n.keyFallback).toString(),
      'Keys': keys,
      'Mode': 'Tap',
      'ModId': modId,
      'ModName': (item['modName'] ?? '').toString(),
      if (bindingKey.isNotEmpty) 'BindingKey': bindingKey,
      'OnlyWhenModLoaded': true,
      'XRatio': (0.11 + col * 0.09).clamp(0.05, 0.88),
      'YRatio': (0.28 + row * 0.13).clamp(0.12, 0.86),
      'SizePx': 64,
      'ColorHex': (item['colorHex'] ?? '#335C81').toString(),
      'Enabled': true,
    };
  }

  Future<void> _toggleButtonFromMod(Map<String, dynamic> item) async {
    final buttons = _activeButtons;
    final removing = _isHotkeyInPreset(buttons, item);
    if (removing) {
      buttons.removeWhere((button) => _matchesHotkey(button, item));
    } else {
      buttons.add(_buildButtonFromDiscovered(item, buttons.length));
    }
    LauncherApi.instance.haptic('confirm');
    if (await _persistActivePreset(buttons) && mounted) {
      final name = (item['displayName'] ?? item['label'] ?? l10n.key).toString();
      widget.onToast(
        removing ? l10n.removedFromThisProfile(name) : l10n.shortcutAdded(name),
      );
    }
  }

  Future<void> _toggleAllButtonsForMod(String modName, List<Map<String, dynamic>> items) async {
    final buttons = _activeButtons;
    final removing = items.every((item) => _isHotkeyInPreset(buttons, item));
    final previousCount = buttons.length;
    if (removing) {
      buttons.removeWhere((button) => items.any((item) => _matchesHotkey(button, item)));
    } else {
      for (final item in items) {
        if (!_isHotkeyInPreset(buttons, item)) {
          buttons.add(_buildButtonFromDiscovered(item, buttons.length));
        }
      }
    }
    LauncherApi.instance.haptic('confirm');
    if (await _persistActivePreset(buttons) && mounted) {
      widget.onToast(
        removing
            ? l10n.removedAllDetectedKeysFor(modName)
            : l10n.addedKeyFor(modName, buttons.length - previousCount),
      );
    }
  }

  Map<String, List<Map<String, dynamic>>> _groupDiscoveredByMod() {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in _discovered) {
      final modId = (item['modId'] ?? '').toString();
      grouped.putIfAbsent(modId, () => []).add(item);
    }
    return grouped;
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
          title: AutoMarqueeText(
            l10n.onScreenKeys,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              onPressed: _importShareCode,
              icon: const Icon(Icons.download_rounded),
              tooltip: l10n.importCode,
            ),
            IconButton(
              onPressed: _exportShareCode,
              icon: const Icon(Icons.share_outlined),
              tooltip: l10n.copyCode,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ResponsiveCenter(
                maxWidth: 860,
                child: ListView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(
                    Responsive.hPad(context),
                    8,
                    Responsive.hPad(context),
                    32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                  // Tap-to-open landscape editor preview
                  GlassSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(l10n.keyPositions, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _openLandscapeEditor,
                              icon: const Icon(Icons.screen_rotation_rounded, size: 17),
                              label: Text(l10n.landscape),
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
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.screen_rotation_rounded, size: 14, color: Colors.white),
                                                SizedBox(width: 5),
                                                Flexible(
                                                  child: Text(
                                                    l10n.landscapeEditorHint,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(color: Colors.white, fontSize: 11.5),
                                                  ),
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
                                l10n.keyAutoSaveHint,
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
                            Expanded(
                              child: Text(l10n.keyLayouts, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            ),
                            TextButton.icon(
                              onPressed: _createNewPreset,
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: Text(l10n.createNew),
                            ),
                            if (activePreset != null && activePreset['Id'] != 'profile-default')
                              IconButton(
                                onPressed: _deleteActivePreset,
                                icon: Icon(Icons.delete_outline_rounded, size: 19, color: cs.error),
                                tooltip: l10n.deleteActiveProfile,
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
                                      LauncherApi.instance.haptic();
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

                  Builder(
                    builder: (context) {
                      final grouped = _groupDiscoveredByMod();
                      return GlassSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(l10n.modShortcuts, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    LauncherApi.instance.haptic();
                                    _load(silent: true);
                                    widget.onToast(l10n.rescannedModShortcuts);
                                  },
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: Text(l10n.scanAgain),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              grouped.isEmpty
                                  ? l10n.noShortcutsHint
                                  : l10n.shortcutCount(_discovered.length),
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                            if (grouped.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              for (final entry in grouped.entries) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: AutoMarqueeText(
                                              (entry.value.first['modName'] ?? entry.key).toString(),
                                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: cs.secondaryContainer.withValues(alpha: 0.7),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              entry.value.any((e) => e['source'] == 'gmcm') ? 'GMCM' : l10n.config,
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: cs.onSecondaryContainer),
                                            ),
                                          ),
                                          if (entry.value.length > 1) ...[
                                            const SizedBox(width: 6),
                                            TextButton(
                                              onPressed: () => _toggleAllButtonsForMod(
                                                (entry.value.first['modName'] ?? entry.key).toString(),
                                                entry.value,
                                              ),
                                              style: TextButton.styleFrom(
                                                visualDensity: VisualDensity.compact,
                                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                                minimumSize: Size.zero,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              ),
                                              child: Text(
                                                entry.value.every((m) => _isHotkeyInPreset(buttons, m))
                                                    ? l10n.removeAll : l10n.addAll,
                                                style: const TextStyle(fontSize: 11.5),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final m in entry.value)
                                            Builder(
                                              builder: (_) {
                                                final added = _isHotkeyInPreset(buttons, m);
                                                final keysText = ((m['keys'] as List?) ?? []).join('+');
                                                final title = (m['displayName'] ?? m['label'] ?? keysText).toString();
                                                return FilterChip(
                                                  selected: added,
                                                  avatar: added ? null : const Icon(Icons.add_circle_outline_rounded, size: 16),
                                                  tooltip: added ? l10n.removeFromThisLayout : l10n.addToThisLayout,
                                                  label: Text(
                                                    '$title ($keysText)',
                                                    style: const TextStyle(fontSize: 12),
                                                  ),
                                                  onSelected: (_) => _toggleButtonFromMod(m),
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  GlassSurfaceCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: Text(l10n.enableOnScreenKeys, style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(l10n.onScreenKeysHint),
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
                                  Expanded(
                                    child: Text(l10n.keyOpacity, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ),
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
                                  Expanded(
                                    child: Text(l10n.overallKeySize, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ),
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
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                children: [
                                  Text(l10n.keyShape, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  SegmentedButton<String>(
                                    showSelectedIcon: false,
                                    segments: [
                                      ButtonSegment(value: 'rounded', label: AutoMarqueeText(l10n.rounded)),
                                      ButtonSegment(value: 'circle', label: AutoMarqueeText(l10n.circle)),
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
                          title: Text(l10n.allowDraggingInGame),
                          subtitle: Text(l10n.dragKeysHint),
                          value: _config['AllowInGameDrag'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['AllowInGameDrag'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: Text(l10n.collapseAtLaunch),
                          subtitle: Text(l10n.collapseOnLaunchHint),
                          value: _config['StartCollapsed'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['StartCollapsed'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: Text(l10n.collapseAfterUse),
                          subtitle: Text(l10n.collapseAfterUseHint),
                          value: _config['AutoCollapseAfterPress'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['AutoCollapseAfterPress'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: Text(l10n.hideInInventoryAndOptions),
                          subtitle: Text(l10n.hideInMenusHint),
                          value: _config['HideInGameMenu'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideInGameMenu'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: Text(l10n.hideDuringCutscenes),
                          value: _config['HideInCutscenes'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideInCutscenes'] = v),
                        ),
                        const Divider(),
                        SwitchListTile(
                          title: Text(l10n.hideOnTitleScreen),
                          value: _config['HideOnTitleScreen'] != false,
                          onChanged: (v) => _persistConfig(Map<String, dynamic>.from(_config)..['HideOnTitleScreen'] = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Full-screen landscape editor
// ---------------------------------------------------------------------------

