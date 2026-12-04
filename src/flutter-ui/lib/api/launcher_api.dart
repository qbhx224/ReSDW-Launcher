import '../bridge/native_bridge.dart';
import 'mod_profiles_api.dart';
import 'mods_api.dart';
import 'saves_api.dart';
import 'screen_key_api.dart';
import 'smapi_api.dart';
import 'system_api.dart';

export '../bridge/native_bridge.dart' show NativeEvent, formatRpcError;
export 'mod_profiles_api.dart';
export 'mods_api.dart';
export 'saves_api.dart';
export 'screen_key_api.dart';
export 'smapi_api.dart';
export 'system_api.dart';

/// Unified, strongly-typed frontend API facade over NativeBridge.
/// UI pages and widgets should depend exclusively on LauncherApi instead of calling raw RPC names.
class LauncherApi {
  LauncherApi._();
  static final LauncherApi instance = LauncherApi._();

  final ModsApi mods = const ModsApi();
  final ModProfilesApi profiles = const ModProfilesApi();
  final SavesApi saves = const SavesApi();
  final SmapiApi smapi = const SmapiApi();
  final ScreenKeyApi screenKey = const ScreenKeyApi();
  final SystemApi system = const SystemApi();

  Stream<NativeEvent> get events => NativeBridge.instance.events;

  void haptic([String kind = 'tick']) => NativeBridge.instance.haptic(kind);
}
