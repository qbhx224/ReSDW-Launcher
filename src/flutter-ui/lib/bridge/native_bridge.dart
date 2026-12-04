import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

String formatRpcError(Object error) => switch (error) {
  PlatformException(:final message, :final code) =>
    message != null && message.trim().isNotEmpty ? message : code,
  FormatException(:final message) => message,
  _ => error.toString(),
};

class NativeEvent {
  final String name;
  final Map<String, dynamic> payload;
  const NativeEvent(this.name, this.payload);

  String get code => (payload['code'] ?? '').toString();
  String get message => (payload['message'] ?? '').toString();
}

int requireRpcCount(Object? response, String field, String action) {
  if (response is! Map || response['ok'] != true) {
    throw FormatException('$action回包无效：服务未确认操作成功');
  }
  final value = response[field];
  if (value is num && value.isFinite && value >= 0) {
    final count = value.toInt();
    if (count == value) return count;
  }
  throw FormatException('$action回包无效：$field 必须是非负整数');
}

class NativeBridge {
  NativeBridge._();
  static final NativeBridge instance = NativeBridge._();

  static const MethodChannel _rpc = MethodChannel('org.qbhx.resdwlauncher/rpc');
  static const EventChannel _events = EventChannel('org.qbhx.resdwlauncher/events');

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
