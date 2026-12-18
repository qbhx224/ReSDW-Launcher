import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';

/// Defer translating validation errors until the UI displays them.
class RpcResponseError extends FormatException {
  final String Function(AppLocalizations) localize;

  const RpcResponseError(this.localize) : super('Invalid RPC response');
}

String formatRpcError(Object error, [AppLocalizations? l10n]) => switch (error) {
  RpcResponseError(:final localize) when l10n != null => localize(l10n),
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

int requireRpcCount(Object? response, String field, String Function(AppLocalizations) action) {
  if (response is! Map || response['ok'] != true) {
    throw RpcResponseError((l10n) => l10n.rpcNotConfirmed(action(l10n)));
  }
  final value = response[field];
  if (value is num && value.isFinite && value >= 0) {
    final count = value.toInt();
    if (count == value) return count;
  }
  throw RpcResponseError((l10n) => l10n.rpcInvalidCount(action(l10n), field));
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
