import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';

class SubagentRunItem {
  const SubagentRunItem({
    required this.id,
    required this.roleId,
    required this.roleName,
    required this.roleIcon,
    required this.task,
    required this.status,
    required this.depth,
    this.stepLabel,
    this.previewText,
    this.output,
    this.activeTool,
    this.durationMs,
    this.errorMessage,
  });

  final String id;
  final String roleId;
  final String roleName;
  final String roleIcon;
  final String task;
  final String status;
  final int depth;
  final String? stepLabel;
  final String? previewText;
  final String? output;
  final String? activeTool;
  final int? durationMs;
  final String? errorMessage;

  bool get isActive => status == 'queued' || status == 'running';

  factory SubagentRunItem.fromJson(Map<String, dynamic> json) {
    return SubagentRunItem(
      id: json['id'] as String? ?? '',
      roleId: json['roleId'] as String? ?? '',
      roleName: json['roleName'] as String? ?? '',
      roleIcon: json['roleIcon'] as String? ?? 'general',
      task: json['task'] as String? ?? '',
      status: json['status'] as String? ?? 'queued',
      depth: (json['depth'] as num?)?.toInt() ?? 1,
      stepLabel: json['stepLabel'] as String?,
      previewText: json['previewText'] as String?,
      output: json['output'] as String?,
      activeTool: json['activeTool'] as String?,
      durationMs: (json['durationMs'] as num?)?.toInt(),
      errorMessage: json['errorMessage'] as String?,
    );
  }

  SubagentRunItem copyWith({
    String? status,
    String? previewText,
    String? activeTool,
  }) {
    return SubagentRunItem(
      id: id,
      roleId: roleId,
      roleName: roleName,
      roleIcon: roleIcon,
      task: task,
      status: status ?? this.status,
      depth: depth,
      stepLabel: stepLabel,
      previewText: previewText ?? this.previewText,
      output: output,
      activeTool: activeTool ?? this.activeTool,
      durationMs: durationMs,
      errorMessage: errorMessage,
    );
  }
}

class AgentPipelineStepItem {
  const AgentPipelineStepItem({
    required this.roleId,
    required this.label,
    this.parallelGroup,
  });

  final String roleId;
  final String label;
  final String? parallelGroup;

  factory AgentPipelineStepItem.fromJson(Map<String, dynamic> json) {
    return AgentPipelineStepItem(
      roleId: json['roleId'] as String? ?? '',
      label: json['label'] as String? ?? '',
      parallelGroup: json['parallelGroup'] as String?,
    );
  }
}

class AgentPipelineItem {
  const AgentPipelineItem({
    required this.id,
    required this.name,
    required this.description,
    required this.stepCount,
    required this.isBuiltin,
    this.steps = const [],
  });

  final String id;
  final String name;
  final String description;
  final int stepCount;
  final bool isBuiltin;
  final List<AgentPipelineStepItem> steps;

  factory AgentPipelineItem.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'] as List<dynamic>? ?? const [];
    final steps = rawSteps
        .whereType<Map<String, dynamic>>()
        .map(AgentPipelineStepItem.fromJson)
        .toList(growable: false);
    return AgentPipelineItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      stepCount: steps.length,
      isBuiltin: json['isBuiltin'] as bool? ?? false,
      steps: steps,
    );
  }
}

class SubagentsState {
  const SubagentsState({
    this.runs = const [],
    this.pipelines = const [],
    this.runningPipeline = false,
  });

  final List<SubagentRunItem> runs;
  final List<AgentPipelineItem> pipelines;
  final bool runningPipeline;

  SubagentsState copyWith({
    List<SubagentRunItem>? runs,
    List<AgentPipelineItem>? pipelines,
    bool? runningPipeline,
  }) {
    return SubagentsState(
      runs: runs ?? this.runs,
      pipelines: pipelines ?? this.pipelines,
      runningPipeline: runningPipeline ?? this.runningPipeline,
    );
  }
}

final subagentsProvider = NotifierProvider<SubagentsNotifier, SubagentsState>(
  SubagentsNotifier.new,
);

class SubagentsNotifier extends Notifier<SubagentsState> {
  StreamSubscription<Map<String, dynamic>>? _sub;
  int _refreshGeneration = 0;

  @override
  SubagentsState build() {
    final api = ref.watch(runtimeApiProvider);
    final controller = ref.read(runtimeControllerProvider.notifier);
    final sessionId = ref.watch(
      sessionsProvider.select((s) => s.selectedSessionId),
    );
    _refreshGeneration += 1;
    _sub?.cancel();
    _sub = controller.events.listen((ev) => _onEvent(sessionId, ev));
    ref.onDispose(() => _sub?.cancel());
    if (api != null) {
      Future.microtask(() => refresh(sessionId));
    }
    return const SubagentsState();
  }

  void _onEvent(String? sessionId, Map<String, dynamic> event) {
    if (sessionId == null || event['sessionId'] != sessionId) return;
    if (ref.read(sessionsProvider).selectedSessionId != sessionId) return;
    final type = event['type'] as String?;
    if (type == 'subagent.spawned' || type == 'subagent.completed') {
      final raw = event['run'] as Map<String, dynamic>?;
      if (raw == null) return;
      final run = SubagentRunItem.fromJson(raw);
      final updated = [
        for (final item in state.runs)
          if (item.id == run.id) run else item,
        if (!state.runs.any((item) => item.id == run.id)) run,
      ];
      state = state.copyWith(runs: updated);
    } else if (type == 'subagent.progress') {
      final runId = event['runId'] as String?;
      if (runId == null) return;
      state = state.copyWith(
        runs: [
          for (final item in state.runs)
            if (item.id == runId)
              item.copyWith(
                status: event['status'] as String?,
                previewText: event['previewText'] as String?,
                activeTool: event['activeTool'] as String?,
              )
            else
              item,
        ],
      );
    }
  }

  Future<void> refresh(String? sessionId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_refreshGeneration;
    final pipesFuture = api.getJson('/api/pipelines');
    final runsFuture = sessionId != null
        ? api.getJson('/api/sessions/$sessionId/subagents')
        : Future.value(const <String, dynamic>{'runs': []});
    final results = await Future.wait([pipesFuture, runsFuture]);
    if (!ref.mounted ||
        _refreshGeneration != generation ||
        ref.read(runtimeApiProvider) != api ||
        ref.read(sessionsProvider).selectedSessionId != sessionId) {
      return;
    }
    final pipes = (results[0]['pipelines'] as List<dynamic>? ?? const [])
        .map((e) => AgentPipelineItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final runs = (results[1]['runs'] as List<dynamic>? ?? const [])
        .map((e) => SubagentRunItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    state = state.copyWith(pipelines: pipes, runs: runs);
  }

  Future<void> cancelRun(String sessionId, String runId) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    await api.postJson('/api/sessions/$sessionId/subagents/$runId/cancel');
    await refresh(sessionId);
  }

  Future<void> runPipeline({
    required String sessionId,
    required String pipelineId,
    required String input,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    state = state.copyWith(runningPipeline: true);
    try {
      await api.postJson('/api/sessions/$sessionId/pipelines/$pipelineId/run', {
        'input': input,
      }, const Duration(minutes: 10));
      await refresh(sessionId);
    } on TimeoutException {
      await refresh(sessionId);
      rethrow;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(runningPipeline: false);
      }
    }
  }
}
