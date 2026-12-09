import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_api_client.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import 'session_queue.dart';

final sessionQueueApiProvider = Provider<SessionQueueApi>(
  (ref) => SessionQueueApi(ref.watch(runtimeApiProvider)),
);

/// Queue commands use the Runtime's authoritative snapshot and events.
class SessionQueueApi {
  const SessionQueueApi(this._api);

  final RuntimeApiClient? _api;

  Future<String> enqueue(
    String sessionId,
    String text,
    QueueDelivery delivery,
  ) async {
    final api = _api;
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/sessions/$sessionId/queue', {
      'text': text,
      'mode': delivery.wire,
    });
    return data['disposition'] as String;
  }

  Future<List<String>> retrieve(String sessionId) async {
    final api = _api;
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/sessions/$sessionId/queue/retrieve');
    return (data['messages'] as List<dynamic>).cast<String>();
  }
}
