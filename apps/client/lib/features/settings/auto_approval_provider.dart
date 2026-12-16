import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';

class AutoApprovalRuleItem {
  const AutoApprovalRuleItem({
    required this.id,
    required this.pattern,
    required this.kind,
    required this.enabled,
    required this.builtin,
  });

  final String id;
  final String pattern;
  final String kind;
  final bool enabled;
  final bool builtin;

  factory AutoApprovalRuleItem.fromJson(Map<String, dynamic> json) {
    return AutoApprovalRuleItem(
      id: json['id'] as String? ?? '',
      pattern: json['pattern'] as String? ?? '',
      kind: json['kind'] as String? ?? 'command_prefix',
      enabled: json['enabled'] as bool? ?? true,
      builtin: json['builtin'] as bool? ?? false,
    );
  }
}

class AutoApprovalRedlineItem {
  const AutoApprovalRedlineItem({required this.id, required this.label});

  final String id;
  final String label;

  factory AutoApprovalRedlineItem.fromJson(Map<String, dynamic> json) {
    return AutoApprovalRedlineItem(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
    );
  }
}

class AutoApprovalState {
  const AutoApprovalState({
    this.rules = const [],
    this.redlines = const [],
    this.loading = false,
  });

  final List<AutoApprovalRuleItem> rules;
  final List<AutoApprovalRedlineItem> redlines;
  final bool loading;
}

final autoApprovalProvider =
    NotifierProvider<AutoApprovalNotifier, AutoApprovalState>(
      AutoApprovalNotifier.new,
    );

class AutoApprovalNotifier extends Notifier<AutoApprovalState> {
  @override
  AutoApprovalState build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) {
      Future.microtask(refresh);
    }
    return const AutoApprovalState();
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final data = await api.getJson('/api/auto-approval/rules');
    final rules = (data['rules'] as List<dynamic>? ?? const [])
        .map((e) => AutoApprovalRuleItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final redlines = (data['redlines'] as List<dynamic>? ?? const [])
        .map((e) => AutoApprovalRedlineItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    state = AutoApprovalState(rules: rules, redlines: redlines, loading: false);
  }

  Future<void> addRule(String pattern, {String kind = 'command_prefix'}) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.postJson('/api/auto-approval/rules', {
      'pattern': pattern.trim(),
      'kind': kind,
    });
    await refresh();
  }

  Future<void> toggleRule(String id, bool enabled) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.patchJson('/api/auto-approval/rules/$id', {'enabled': enabled});
    await refresh();
  }

  Future<void> deleteRule(String id) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) throw StateError(runtimeNotConnectedMessage);
    await api.delete('/api/auto-approval/rules/$id');
    await refresh();
  }
}
