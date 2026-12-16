import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../session/session_provider.dart';
import 'assistant_models.dart';

class AssistantsState {
  const AssistantsState({
    this.assistants = const [],
    this.skills = const [],
    this.loading = true,
  });

  final List<AssistantItem> assistants;
  final List<SkillCandidate> skills;
  final bool loading;

  AssistantItem? assistantFor(String? id) => assistants
      .where((item) => id == null ? item.isBuiltin : item.id == id)
      .firstOrNull;

  AssistantsState copyWith({
    List<AssistantItem>? assistants,
    List<SkillCandidate>? skills,
    bool? loading,
  }) {
    return AssistantsState(
      assistants: assistants ?? this.assistants,
      skills: skills ?? this.skills,
      loading: loading ?? this.loading,
    );
  }
}

final assistantsProvider =
    NotifierProvider<AssistantsNotifier, AssistantsState>(
      AssistantsNotifier.new,
    );

class AssistantsNotifier extends Notifier<AssistantsState> {
  @override
  AssistantsState build() {
    final api = ref.watch(runtimeApiProvider);
    ref.watch(
      sessionsProvider.select((sessions) => sessions.activeWorkspaceId),
    );
    if (api != null) Future.microtask(refresh);
    return const AssistantsState();
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final workspaceId = ref.read(sessionsProvider).activeWorkspaceId;
    final results = await Future.wait([
      api.getJson('/api/assistants'),
      api.getJson(
        workspaceId == null
            ? '/api/assistants/resources'
            : '/api/assistants/resources?workspaceId=$workspaceId',
      ),
    ]);
    if (!ref.mounted ||
        ref.read(runtimeApiProvider) != api ||
        ref.read(sessionsProvider).activeWorkspaceId != workspaceId) {
      return;
    }
    state = AssistantsState(
      assistants: (results[0]['assistants'] as List<dynamic>? ?? const [])
          .map((item) => AssistantItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      skills: (results[1]['resources'] as List<dynamic>? ?? const [])
          .map((item) => SkillCandidate.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      loading: false,
    );
  }

  Future<AssistantItem> create({
    required String name,
    String description = '',
    String icon = 'general',
    String systemPrompt = '',
    String? modelProvider,
    String? modelId,
    String? thinkingLevel,
    List<String>? skillIds,
    bool canBePrimary = true,
    bool canBeDelegated = true,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/assistants', {
      'name': name,
      'description': description,
      'icon': icon,
      'systemPrompt': systemPrompt,
      'modelProvider': modelProvider,
      'modelId': modelId,
      'thinkingLevel': thinkingLevel,
      'skillIds': skillIds,
      'canBePrimary': canBePrimary,
      'canBeDelegated': canBeDelegated,
    });
    await refresh();
    return AssistantItem.fromJson(data['assistant'] as Map<String, dynamic>);
  }

  Future<AssistantItem> update(
    String id, {
    String? name,
    String? description,
    String? icon,
    String? systemPrompt,
    String? modelProvider,
    String? modelId,
    String? thinkingLevel,
    bool clearModel = false,
    bool clearThinking = false,
    List<String>? skillIds,
    bool useAllSkills = false,
    bool? canBePrimary,
    bool? canBeDelegated,
  }) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.patchJson('/api/assistants/$id', {
      'name': ?name,
      'description': ?description,
      'icon': ?icon,
      'systemPrompt': ?systemPrompt,
      if (clearModel) ...{
        'modelProvider': null,
        'modelId': null,
      } else ...{
        'modelProvider': ?modelProvider,
        'modelId': ?modelId,
      },
      if (clearThinking)
        'thinkingLevel': null
      else
        'thinkingLevel': ?thinkingLevel,
      if (useAllSkills) 'skillIds': null else 'skillIds': ?skillIds,
      'canBePrimary': ?canBePrimary,
      'canBeDelegated': ?canBeDelegated,
    });
    await refresh();
    return AssistantItem.fromJson(data['assistant'] as Map<String, dynamic>);
  }

  Future<AssistantItem> duplicate(String id) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    final data = await api.postJson('/api/assistants/$id/duplicate');
    await refresh();
    return AssistantItem.fromJson(data['assistant'] as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/assistants/$id');
    final sessions = ref.read(sessionsProvider.notifier);
    if (ref.read(sessionsProvider).draft.assistantId == id) {
      sessions.updateDraftAssistant(null);
    }
    await sessions.refresh();
    await refresh();
  }
}
