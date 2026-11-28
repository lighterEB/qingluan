enum RuntimeConnectionPhase { starting, connected, reconnecting, error }

/// 运行环境未连接时的统一错误说明。
const String runtimeNotConnectedMessage = '运行环境未连接';

class RuntimeEndpoint {
  const RuntimeEndpoint({
    required this.host,
    required this.port,
    required this.token,
    required this.version,
    required this.piVersion,
    required this.pid,
  });

  final String host;
  final int port;
  final String token;
  final String version;
  final String piVersion;
  final int pid;

  Uri get baseUri => Uri.parse('http://$host:$port');
  Uri get wsUri => Uri.parse('ws://$host:$port/ws');
}

class RuntimeConnectionState {
  const RuntimeConnectionState({
    required this.phase,
    this.endpoint,
    this.errorMessage,
  });

  final RuntimeConnectionPhase phase;
  final RuntimeEndpoint? endpoint;
  final String? errorMessage;

  bool get isConnected =>
      phase == RuntimeConnectionPhase.connected && endpoint != null;

  RuntimeConnectionState copyWith({
    RuntimeConnectionPhase? phase,
    RuntimeEndpoint? endpoint,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RuntimeConnectionState(
      phase: phase ?? this.phase,
      endpoint: endpoint ?? this.endpoint,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RuntimeApiException implements Exception {
  RuntimeApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => message;
}
