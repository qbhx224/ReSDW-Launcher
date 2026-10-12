import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

class NativeEvent {
  final String name;
  final Map<String, dynamic> payload;
  const NativeEvent(this.name, this.payload);
}

class NativeBridge {
  NativeBridge._();
  static final NativeBridge instance = NativeBridge._();

  static const MethodChannel _rpc = MethodChannel('com.resdw.launcher/rpc');
  static const EventChannel _events = EventChannel('com.resdw.launcher/events');

  int _seq = 1;
  Stream<NativeEvent>? _eventStream;

  Stream<NativeEvent> get events {
    _eventStream ??= _events.receiveBroadcastStream().map((raw) {
      if (raw is Map) {
        final name = raw['name']?.toString() ?? '';
        final rawPayload = raw['payload']?.toString() ?? '{}';
        try {
          final decoded = jsonDecode(rawPayload);
          if (decoded is Map<String, dynamic>) {
            return NativeEvent(name, decoded);
          }
        } catch (_) {}
        return NativeEvent(name, {'raw': rawPayload});
      }
      return const NativeEvent('', {});
    }).asBroadcastStream();
    return _eventStream!;
  }

  Future<dynamic> call(String method, [Map<String, dynamic>? payload]) async {
    final id = 'fl_${_seq++}';
    final raw = await _rpc.invokeMethod<String>('invoke', {
      'id': id,
      'method': method,
      'payload': jsonEncode(payload ?? const {}),
    });
    if (raw == null || raw.isEmpty || raw == 'null') return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }

  void haptic([String kind = 'tick']) {
    if (kind == 'confirm') {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }
}
