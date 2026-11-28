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

  Future<void> connect() async {
    await disconnect();
    try {
      final wsUrl = '${kSupabaseUrl.replaceFirst('https://', 'wss://')}/realtime/v1/websocket?apikey=$kSupabaseKey&vsn=1.0.0';
      _ws = await WebSocket.connect(wsUrl).timeout(const Duration(seconds: 8));
      connected = true;
      onStatusChanged?.call(true);

      // Join exact same channel as iPhone PWA v3.2: elysion-live-v13
      _send({
        'topic': 'realtime:elysion-live-v13',
        'event': 'phx_join',
        'payload': {
          'config': {
            'broadcast': {'self': false},
            'presence': {'key': 'native_he'},
          }
        },
        'ref': '${_ref++}',
      });

      _hbTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _send({'topic': 'phoenix', 'event': 'heartbeat', 'payload': {}, 'ref': '${_ref++}'});
      });

      _ws!.listen(
        (raw) {
          try {
            final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
            if (msg['event'] == 'broadcast') {
              final p = msg['payload'];
              if (p is Map<String, dynamic>) {
                final inner = p['payload'];
                if (inner is Map<String, dynamic>) onEvent?.call(inner);
              }
            }
          } catch (_) {}
        },
        onDone: () {
          connected = false;
          onStatusChanged?.call(false);
        },
        onError: (_) {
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
      'payload': {'type': 'broadcast', 'event': 'jam', 'payload': payload},
      'ref': '${_ref++}',
    });
  }

  Future<void> disconnect() async {
    _hbTimer?.cancel();
    _hbTimer = null;
    try { await _ws?.close(); } catch (_) {}
    _ws = null;
    connected = false;
    onStatusChanged?.call(false);
  }
}
