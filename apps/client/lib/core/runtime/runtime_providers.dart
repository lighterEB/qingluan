import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/appearance_storage.dart';
import 'runtime_api_client.dart';
import 'runtime_models.dart';
import 'runtime_process.dart';
import 'runtime_ws_client.dart';

final appearanceStorageProvider = Provider<AppearanceStorage>(
  (ref) => FileAppearanceStorage(),
);

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceSettings>(
      AppearanceNotifier.new,
    );

class AppearanceNotifier extends Notifier<AppearanceSettings> {
  late final Future<void> loaded;
  @override
  AppearanceSettings build() {
    loaded = Future.microtask(_load);
    return const AppearanceSettings();
  }

  Future<void> _load() async {
    final loaded = await ref.read(appearanceStorageProvider).load();
    if (ref.mounted) state = loaded;
  }

  Future<void> update(AppearanceSettings next) async {
    state = next;
    await ref.read(appearanceStorageProvider).save(next);
  }
}

final runtimeAutoStartProvider = Provider<bool>((ref) => true);

final runtimeProcessManagerProvider = Provider<RuntimeProcessManager>((ref) {
  final manager = RuntimeProcessManager();
  ref.onDispose(() {
    unawaited(manager.dispose());
  });
  return manager;
});

final runtimeControllerProvider =
    NotifierProvider<RuntimeController, RuntimeConnectionState>(
      RuntimeController.new,
    );

final runtimeApiProvider = Provider<RuntimeApiClient?>((ref) {
  final state = ref.watch(runtimeControllerProvider);
  final endpoint = state.endpoint;
  if (!state.isConnected || endpoint == null) return null;
  final client = RuntimeApiClient(endpoint);
  ref.onDispose(client.close);
  return client;
});

class RuntimeController extends Notifier<RuntimeConnectionState> {
  RuntimeWsClient? _wsClient;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  StreamSubscription<void>? _disconnectSub;
  StreamSubscription<int?>? _exitSub;
  final StreamController<Map<String, dynamic>> _eventBus =
      StreamController<Map<String, dynamic>>.broadcast();
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _exiting = false;
  bool _interrupting = false;

  bool get _isClosing => _disposed || _exiting;

  Stream<Map<String, dynamic>> get events => _eventBus.stream;

  @override
  RuntimeConnectionState build() {
    ref.onDispose(() {
      _disposed = true;
      _reconnectTimer?.cancel();
      unawaited(_exitSub?.cancel());
      unawaited(_cleanupWs());
      unawaited(_eventBus.close());
    });

    if (ref.read(runtimeAutoStartProvider)) {
      Future.microtask(startAndConnect);
      return const RuntimeConnectionState(
        phase: RuntimeConnectionPhase.starting,
      );
    }
    return const RuntimeConnectionState(phase: RuntimeConnectionPhase.starting);
  }

  Future<void> startAndConnect() async {
    if (_isClosing) return;
    state = const RuntimeConnectionState(
      phase: RuntimeConnectionPhase.starting,
    );
    try {
      final manager = ref.read(runtimeProcessManagerProvider);
      _exitSub ??= manager.unexpectedExits.listen(_onUnexpectedExit);
      final endpoint = manager.endpoint ?? await manager.start();
      await _attachWs(endpoint);
      if (_isClosing) return;
      state = RuntimeConnectionState(
        phase: RuntimeConnectionPhase.connected,
        endpoint: endpoint,
      );
    } catch (error) {
      if (_isClosing) return;
      state = RuntimeConnectionState(
        phase: RuntimeConnectionPhase.error,
        errorMessage: error.toString(),
      );
    }
  }

  Future<void> reconnect() async {
    if (_isClosing) return;
    _reconnectTimer?.cancel();
    final manager = ref.read(runtimeProcessManagerProvider);
    final endpoint = manager.endpoint;
    if (endpoint == null) {
      await startAndConnect();
      return;
    }
    state = state.copyWith(
      phase: RuntimeConnectionPhase.reconnecting,
      clearError: true,
    );
    try {
      final api = RuntimeApiClient(endpoint);
      try {
        await api.getJson('/api/health');
      } finally {
        api.close();
      }
      await _attachWs(endpoint);
      if (_isClosing) return;
      state = RuntimeConnectionState(
        phase: RuntimeConnectionPhase.connected,
        endpoint: endpoint,
      );
    } catch (error) {
      await startAndConnect();
    }
  }

  Future<bool> requestInterruption({
    required bool restart,
    required RuntimeApiClient? connectedApi,
    required Future<bool> Function(int? activeTasks) confirm,
  }) async {
    if (_interrupting || _isClosing) return false;
    _interrupting = true;
    try {
      final activeTasks = await _loadActiveTaskCount(connectedApi);
      if (activeTasks != 0 && !await confirm(activeTasks)) return false;
      if (_disposed) return false;
      if (!restart) {
        await _shutdownForAppExit();
        return true;
      }
      _reconnectTimer?.cancel();
      await _cleanupWs();
      await ref.read(runtimeProcessManagerProvider).shutdown();
    } finally {
      _interrupting = false;
    }
    // The replacement process can take time to start; allow an exit to cancel it.
    await startAndConnect();
    return true;
  }

  Future<int?> _loadActiveTaskCount(RuntimeApiClient? connectedApi) async {
    if (connectedApi != null) return _readActiveTaskCount(connectedApi);

    // The WebSocket may have disconnected while the process is still running.
    final endpoint = ref.read(runtimeProcessManagerProvider).endpoint;
    if (endpoint == null) return 0;
    final api = RuntimeApiClient(endpoint);
    try {
      return await _readActiveTaskCount(api);
    } finally {
      api.close();
    }
  }

  Future<int?> _readActiveTaskCount(RuntimeApiClient api) async {
    try {
      final data = await api.getJson(
        '/api/diagnostics',
        timeout: const Duration(seconds: 3),
      );
      final diagnostics = data['diagnostics'];
      return diagnostics is Map<String, dynamic>
          ? diagnostics['activeTasks'] as int?
          : null;
    } catch (_) {
      // An unreachable Runtime does not imply that its tasks have stopped.
      return null;
    }
  }

  Future<void> _shutdownForAppExit() async {
    _exiting = true;
    _reconnectTimer?.cancel();
    await ref.read(runtimeProcessManagerProvider).shutdown();
  }

  void setExternalEndpointForTest(RuntimeEndpoint endpoint) {
    state = RuntimeConnectionState(
      phase: RuntimeConnectionPhase.connected,
      endpoint: endpoint,
    );
  }

  void emitEventForTest(Map<String, dynamic> event) {
    if (!_disposed) {
      _eventBus.add(event);
    }
  }

  Future<void> _attachWs(RuntimeEndpoint endpoint) async {
    await _cleanupWs();
    if (_isClosing) return;
    final ws = RuntimeWsClient(endpoint);
    _wsClient = ws;
    _wsSub = ws.events.listen(_eventBus.add);
    _disconnectSub = ws.disconnects.listen((_) => _scheduleReconnect());
    await ws.connect();
  }

  void _onUnexpectedExit(int? code) {
    if (_isClosing) return;
    state = RuntimeConnectionState(
      phase: RuntimeConnectionPhase.error,
      errorMessage: '运行环境意外退出（退出码 ${code ?? -1}）',
    );
  }

  void _scheduleReconnect() {
    if (_isClosing) return;
    state = state.copyWith(phase: RuntimeConnectionPhase.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 2), () {
      unawaited(reconnect());
    });
  }

  Future<void> _cleanupWs() async {
    await _wsSub?.cancel();
    _wsSub = null;
    await _disconnectSub?.cancel();
    _disconnectSub = null;
    await _wsClient?.dispose();
    _wsClient = null;
  }
}
