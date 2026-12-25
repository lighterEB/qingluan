import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/launch_pad.dart';
import 'package:qingluan/features/inspector/context_tab.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/inspector/subagents_provider.dart';
import 'package:qingluan/features/inspector/subagents_tab.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/assistant_models.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';
import 'package:qingluan/features/settings/settings_models.dart';
import 'package:qingluan/features/settings/settings_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _FixedAssistantsNotifier extends AssistantsNotifier {
  _FixedAssistantsNotifier(this._initial);
  final AssistantsState _initial;

  @override
  AssistantsState build() => _initial;
}

class _FixedSessionsNotifier extends SessionsNotifier {
  _FixedSessionsNotifier(this._initial);
  final SessionsState _initial;

  @override
  SessionsState build() => _initial;
}

class _FixedSettingsNotifier extends SettingsBundleNotifier {
  _FixedSettingsNotifier(this._initial);
  final SettingsBundle _initial;

  @override
  SettingsBundle build() => _initial;
}

class _FixedInspectorNotifier extends InspectorNotifier {
  _FixedInspectorNotifier(this._initial);
  final InspectorState _initial;

  @override
  InspectorState build() => _initial;
}

class _FixedSubagentsNotifier extends SubagentsNotifier {
  _FixedSubagentsNotifier(this._initial, {this.onRunPipeline});
  final SubagentsState _initial;
  final Future<void> Function(String input)? onRunPipeline;

  @override
  SubagentsState build() => _initial;

  @override
  Future<void> runPipeline({
    required String sessionId,
    required String pipelineId,
    required String input,
  }) async {
    if (onRunPipeline != null) {
      await onRunPipeline!(input);
    }
  }
}

Widget _wrap(ProviderContainer container, Widget child) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.light),
      home: Scaffold(body: child),
    ),
  );
}

const _defaultRole = AssistantItem(
  id: 'builtin-default',
  name: '默认助手',
  description: '通用对话',
  icon: 'general',
  systemPrompt: '',
  modelProvider: null,
  modelId: null,
  thinkingLevel: null,
  skillIds: null,
  allowedTools: null,
  canBePrimary: true,
  canBeDelegated: true,
  isBuiltin: true,
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

const _reviewerRole = AssistantItem(
  id: 'builtin-reviewer',
  name: '代码评审',
  description: '只读审查代码',
  icon: 'reviewer',
  systemPrompt: '',
  modelProvider: null,
  modelId: null,
  thinkingLevel: null,
  skillIds: null,
  allowedTools: ['read', 'grep', 'find', 'ls'],
  canBePrimary: true,
  canBeDelegated: true,
  isBuiltin: true,
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

const _subagentOnlyRole = AssistantItem(
  id: 'subagent-only',
  name: '仅委派专员',
  description: '不能作为主对话助手',
  icon: 'devops',
  systemPrompt: '',
  modelProvider: null,
  modelId: null,
  thinkingLevel: null,
  skillIds: null,
  allowedTools: null,
  canBePrimary: false,
  canBeDelegated: true,
  isBuiltin: false,
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

void main() {
  testWidgets(
    'CR-012 & CR-016 LaunchPad filters non-primary roles and shows read-only badge',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
          appearanceStorageProvider.overrideWithValue(
            MemoryAppearanceStorage(),
          ),
          assistantsProvider.overrideWith(
            () => _FixedAssistantsNotifier(
              const AssistantsState(
                assistants: [_defaultRole, _reviewerRole, _subagentOnlyRole],
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const LaunchPad()));
      await tester.pump();

      expect(find.text('代码评审'), findsOneWidget);
      expect(find.text('仅只读工具'), findsOneWidget);
      expect(find.text('仅委派专员'), findsNothing);
    },
  );

  testWidgets(
    'CR-013 ContextTab displays role tool scope and approval policy alongside tools',
    (tester) async {
      final session = SessionSummary(
        id: 'sess-review',
        title: '评审会话',
        workspaceId: 'ws-1',
        cwd: '/tmp/ws',
        archived: false,
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        assistantId: 'builtin-reviewer',
        approvalPolicy: 'full_access',
        parentSessionId: null,
        status: SessionRunStatus.idle,
        errorMessage: null,
        workspaceMissing: false,
        pendingApprovalsCount: 0,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      );
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
          assistantsProvider.overrideWith(
            () => _FixedAssistantsNotifier(
              const AssistantsState(assistants: [_defaultRole, _reviewerRole]),
            ),
          ),
          sessionsProvider.overrideWith(
            () => _FixedSessionsNotifier(
              SessionsState(sessions: [session], selectedSessionId: session.id),
            ),
          ),
          settingsBundleProvider.overrideWith(
            () => _FixedSettingsNotifier(const SettingsBundle()),
          ),
          inspectorProvider.overrideWith(
            () => _FixedInspectorNotifier(
              const InspectorState(
                contextData: SessionContextData(
                  sessionId: 'sess-review',
                  userMessages: 1,
                  assistantMessages: 1,
                  totalTokens: 100,
                  inputTokens: 60,
                  outputTokens: 40,
                  cost: null,
                  availableTools: [(name: 'read', description: 'Read file')],
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const ContextTab()));
      await tester.pump();
      await tester.tap(find.text('用量与权限'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('context_role_policy_overview')),
        findsOneWidget,
      );
      expect(find.textContaining('代码评审'), findsOneWidget);
      expect(find.textContaining('仅只读工具'), findsOneWidget);
      expect(find.textContaining('完全访问'), findsOneWidget);
    },
  );

  testWidgets(
    'CR-020 SubagentsTab hides pipeline launcher on archived sessions while keeping history',
    (tester) async {
      final archivedSession = SessionSummary(
        id: 'sess-archived',
        title: '已归档会话',
        workspaceId: 'ws-1',
        cwd: '/tmp/ws',
        archived: true,
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        assistantId: 'builtin-default',
        parentSessionId: null,
        status: SessionRunStatus.idle,
        errorMessage: null,
        workspaceMissing: false,
        pendingApprovalsCount: 0,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      );
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
          sessionsProvider.overrideWith(
            () => _FixedSessionsNotifier(
              SessionsState(
                sessions: [archivedSession],
                selectedSessionId: archivedSession.id,
              ),
            ),
          ),
          subagentsProvider.overrideWith(
            () => _FixedSubagentsNotifier(
              const SubagentsState(
                pipelines: [
                  AgentPipelineItem(
                    id: 'pipe-1',
                    name: '规划 → 实现 → 评审',
                    description: '默认流水线',
                    stepCount: 1,
                    isBuiltin: true,
                    steps: [
                      AgentPipelineStepItem(
                        roleId: 'builtin-reviewer',
                        label: '评审',
                      ),
                    ],
                  ),
                ],
                runs: [
                  SubagentRunItem(
                    id: 'run-hist-1',
                    roleId: 'builtin-reviewer',
                    roleName: '代码评审',
                    roleIcon: 'reviewer',
                    task: '历史评审任务',
                    status: 'completed',
                    depth: 1,
                    previewText: '已完成历史评审',
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const SubagentsTab()));
      await tester.pump();

      expect(
        find.byKey(const Key('subagents_readonly_notice')),
        findsOneWidget,
      );
      expect(find.text('历史评审任务'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );

  testWidgets(
    'CR-026 preserves new pipeline draft typed while previous run completes and survives disposal',
    (tester) async {
      final activeSession = SessionSummary(
        id: 'sess-active',
        title: '活动会话',
        workspaceId: 'ws-1',
        cwd: '/tmp/ws',
        archived: false,
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        assistantId: 'builtin-default',
        parentSessionId: null,
        status: SessionRunStatus.idle,
        errorMessage: null,
        workspaceMissing: false,
        pendingApprovalsCount: 0,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      );
      final runCompleter = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(null),
          sessionsProvider.overrideWith(
            () => _FixedSessionsNotifier(
              SessionsState(
                sessions: [activeSession],
                selectedSessionId: activeSession.id,
              ),
            ),
          ),
          subagentsProvider.overrideWith(
            () => _FixedSubagentsNotifier(
              const SubagentsState(
                pipelines: [
                  AgentPipelineItem(
                    id: 'pipe-1',
                    name: '规划 → 实现',
                    description: '测试流水线',
                    stepCount: 1,
                    isBuiltin: true,
                    steps: [
                      AgentPipelineStepItem(
                        roleId: 'builtin-reviewer',
                        label: '评审',
                      ),
                    ],
                  ),
                ],
              ),
              onRunPipeline: (_) => runCompleter.future,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const SubagentsTab()));
      await tester.pump();

      await tester.enterText(find.byType(TextField), '任务 A');
      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      // User starts typing task B before task A finishes
      await tester.enterText(find.byType(TextField), '任务 B 草稿');
      runCompleter.complete();
      await tester.pumpAndSettle();

      // Task B draft must NOT be wiped by task A's completion
      expect(find.text('任务 B 草稿'), findsOneWidget);
    },
  );
}
