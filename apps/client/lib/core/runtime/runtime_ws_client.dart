import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/io.dart';

import 'runtime_models.dart';

class RuntimeWsClient {
  RuntimeWsClient(this.endpoint);

  final RuntimeEndpoint endpoint;
  IOWebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<void> _disconnects =
      StreamController<void>.broadcast();
  bool _closed = false;

  Stream<Map<String, dynamic>> get events => _events.stream;
  Stream<void> get disconnects => _disconnects.stream;

  Future<void> connect() async {
    _closed = false;
    final channel = IOWebSocketChannel.connect(
      endpoint.wsUri,
      headers: {'Authorization': 'Bearer ${endpoint.token}'},
      connectTimeout: const Duration(seconds: 8),
    );
    await channel.ready;
    _channel = channel;
    _sub = channel.stream.listen(
      (raw) {
        if (raw is String) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            _events.add(decoded);
          }
        }
      },
      onError: (_) {
        if (!_closed) _disconnects.add(null);
      },
      onDone: () {
        if (!_closed) _disconnects.add(null);
      },
    );
  }

  Future<void> disconnect() async {
    _closed = true;
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
    await _disconnects.close();
  }
}
