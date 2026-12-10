import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../models/models.dart';

class LiveJamService {
  WebSocket? _ws;
  Timer? _hbTimer;
  int _ref = 1;
  bool connected = false;
  void Function(Map<String, dynamic> payload)? onEvent;
  void Function(bool isConnected)? onStatusChanged;

  Future<void> connect({String presenceKey = 'native_he'}) async {
    await disconnect();
    try {
      final wsUrl = '${kSupabaseUrl.replaceFirst('https://', 'wss://')}/realtime/v1/websocket?apikey=$kSupabaseKey&vsn=1.0.0';
      _ws = await WebSocket.connect(wsUrl).timeout(const Duration(seconds: 8));
      final joinRef = '${_ref++}';

      _send({
        'topic': 'realtime:elysion-live-v13',
        'event': 'phx_join',
        'payload': {
          'config': {
            'broadcast': {'self': false},
            'presence': {'key': presenceKey},
          }
        },
        'ref': joinRef,
      });

      _hbTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _send({'topic': 'phoenix', 'event': 'heartbeat', 'payload': {}, 'ref': '${_ref++}'});
      });

      final socket = _ws;
      _ws!.listen(
        (raw) {
          try {
            final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
            final ev = msg['event'];
            if (ev == 'phx_reply' && msg['ref'] == joinRef && msg['payload']?['status'] == 'ok') {
              connected = true;
              onStatusChanged?.call(true);
            }
            if (ev == 'broadcast') {
              final p = msg['payload'];
              if (p is Map<String, dynamic>) {
                final inner = p['payload'];
                if (inner is Map<String, dynamic>) onEvent?.call(inner);
              }
            }
          } catch (_) {}
        },
        onDone: () {
          if (!identical(socket, _ws)) return;
          _hbTimer?.cancel();
          connected = false;
          onStatusChanged?.call(false);
        },
        onError: (_) {
          if (!identical(socket, _ws)) return;
          _hbTimer?.cancel();
          connected = false;
          onStatusChanged?.call(false);
        },
      );
    } catch (_) {
      connected = false;
      onStatusChanged?.call(false);
    }
  }

  void _send(Map<String, dynamic> data) {
    try {
      _ws?.add(jsonEncode(data));
    } catch (_) {}
  }

  void broadcast(Map<String, dynamic> payload) {
    if (!connected) return;
    _send({
      'topic': 'realtime:elysion-live-v13',
      'event': 'broadcast',
      'payload': {'type': 'broadcast', 'event': 'jam_evt', 'payload': {...payload, 'ts': DateTime.now().millisecondsSinceEpoch}},
      'ref': '${_ref++}',
    });
  }

  Future<void> disconnect() async {
    _hbTimer?.cancel();
    _hbTimer = null;
    final old = _ws;
    _ws = null;
    try { await old?.close(); } catch (_) {}
    connected = false;
    onStatusChanged?.call(false);
  }
}
