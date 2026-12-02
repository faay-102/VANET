import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, WebSocket;
import 'package:flutter/foundation.dart';

/// Lightweight live WebSocket event client subscribing to FastAPI `/ws/live`.
/// Gracefully handles disconnected backend and web builds without extra packages.
class VanetWebSocketService {
  WebSocket? _socket;
  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  bool _connected = false;
  bool _disposed = false;

  bool get isConnected => _connected;
  Stream<Map<String, dynamic>> get events => _controller.stream;

  String get wsUrl {
    if (!kIsWeb && Platform.isAndroid) {
      return 'ws://10.0.2.2:8000/ws/live';
    }
    return 'ws://127.0.0.1:8000/ws/live';
  }

  Future<void> connect() async {
    if (kIsWeb || _disposed || _connected) return;
    try {
      _socket = await WebSocket.connect(wsUrl)
          .timeout(const Duration(seconds: 4));
      _connected = true;
      _socket!.listen(
        (dynamic message) {
          try {
            if (message is String) {
              final decoded = jsonDecode(message);
              if (decoded is Map<String, dynamic>) {
                _controller.add(decoded);
              }
            }
          } catch (_) {}
        },
        onDone: () {
          _connected = false;
        },
        onError: (_) {
          _connected = false;
        },
      );
    } catch (e) {
      _connected = false;
      debugPrint('VanetWebSocketService offline fallback: $e');
    }
  }

  void sendPing(String vehicleId) {
    if (_connected && _socket != null) {
      try {
        _socket!.add(jsonEncode({'ping': vehicleId}));
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _connected = false;
    try {
      await _socket?.close();
    } catch (_) {}
    await _controller.close();
  }
}
