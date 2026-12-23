import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/settings/resource_models.dart';
import 'package:qingluan/features/settings/resources_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

class _QaResourcesNotifier extends ResourcesNotifier {
  @override
  ResourcesState build() => const ResourcesState(
    loading: false,
    catalog: ResourceCatalog(
      skills: [
        ResourceItem(
          id: 'skill:user:release-audit',
          kind: 'skill',
          name: 'release-audit',
          description: '发布前核对版本号、构建产物与变更日志',
          path: '/home/user/.qingluan/skills/release-audit/SKILL.md',
          scope: 'user',
          source: 'local',
          origin: 'top-level',
          enabled: true,
          loaded: true,
          removable: true,
        ),
        ResourceItem(
          id: 'skill:workspace:ui-parity',
          kind: 'skill',
          name: 'ui-parity',
          description: '对照桌面端视觉系统检查排版层级与深浅主题对比度',
          path: '/workspace/qingluan/.agents/skills/ui-parity/SKILL.md',
          scope: 'workspace',
          source: 'workspace',
          origin: 'top-level',
          enabled: true,
          loaded: true,
          removable: false,
        ),
      ],
    ),
  );
}

const _boundary = Key('v4-parity-qa-boundary');

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/v4-parity-qa',
    ),
    name,
  );
}

FakeRuntimeState _v4ParityState() {
  return FakeRuntimeState()
    ..approvalPolicy = 'lead_auto'
    ..workspaces.single['name'] = 'qingluan'
    ..assistants.clear()
    ..assistants.addAll([
      {
        'id': 'builtin-default',
        'name': '默认助手',
        'description': '通用对话、编码与跨角色任务协调',
        'icon': 'general',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': false,
        'systemPrompt': '你是青鸾默认主助手，擅长拆解工程任务并协调专家角色。',
      },
      {
        'id': 'builtin-reviewer',
        'name': '代码评审',
        'description': '审查变更风险、边界条件与工程规范',
        'icon': 'reviewer',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
        'allowedTools': ['read', 'grep', 'find', 'ls'],
        'systemPrompt': '聚焦回归风险、边界条件与类型安全。',
      },
      {
        'id': 'builtin-architect',
        'name': '架构设计',
        'description': '梳理模块边界、数据模型与技术取舍',
        'icon': 'architect',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
        'allowedTools': ['read', 'grep', 'find', 'ls'],
      },
      {
        'id': 'builtin-debugger',
        'name': '排障调试',
        'description': '定位故障根因、复现问题与验证修复',
        'icon': 'debugger',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
      },
      {
        'id': 'builtin-designer',
        'name': '产品设计',
        'description': '打磨界面信息层级、交互流程与文案',
        'icon': 'designer',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
      },
      {
        'id': 'builtin-research',
        'name': '深度研究',
        'description': '检索源码文档、对比方案并提炼依据',
        'icon': 'research',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
      },
      {
        'id': 'builtin-analyst',
        'name': '数据分析',
        'description': '解析日志指标、统计数据与性能瓶颈',
        'icon': 'analyst',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
      },
      {
        'id': 'builtin-devops',
        'name': '构建运维',
        'description': '处理构建脚本、CI 流水线与环境检查',
        'icon': 'devops',
        'isBuiltin': true,
        'canBePrimary': true,
        'canBeDelegated': true,
      },
    ])
    ..sessions.addAll([
      {
        'id': 'sess-ws-1',
        'title': '工作区协作任务：检查构建配置',
        'workspaceId': 'ws-1',
        'assistantId': 'builtin-reviewer',
        'status': 'completed',
      },
      {
        'id': 'sess-free-1',
        'title': '快速梳理 v4 视觉规范细节',
        'assistantId': 'builtin-designer',
        'status': 'idle',
      },
    ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);

  testWidgets('capture v4 parity visual QA screenshots (light & dark)', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      _v4ParityState(),
      size: const Size(1280, 800),
      captureBoundaryKey: _boundary,
      overrides: [resourcesProvider.overrideWith(_QaResourcesNotifier.new)],
    );

    // 1. Launchpad Light (预热一帧确保品牌图标解码完成)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await _capture(tester, '01-launchpad-light');

    // 2. Launchpad Dark (预热暗色品牌图标)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await _capture(tester, '02-launchpad-dark');

    // 3. Add Workspace Dialog Dark
    await tester.tap(find.byTooltip('添加工作区'));
    await _capture(tester, '03-add-workspace-dark');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    // Enter Settings
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 4. Settings -> Providers Light (previously had clipped floating labels)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await tester.tap(find.widgetWithText(ListTile, '模型服务商'));
    await _capture(tester, '04-settings-providers-light');

    // 5. Settings -> Assistants Light (3-col cards + right permanent drawer)
    await tester.tap(find.widgetWithText(ListTile, '助手'));
    await _capture(tester, '05-settings-assistants-light');

    // 6. Settings -> Assistants -> Pipelines Dark
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    await tester.tap(find.text('协作流水线'));
    await _capture(tester, '06-settings-pipelines-dark');

    // 7. Settings -> Prompts Dark (4-layer chain + right live preview drawer)
    await tester.tap(find.widgetWithText(ListTile, '提示词与规则'));
    await _capture(tester, '07-settings-prompts-dark');

    // 8. Settings -> MCP Light (Codemode + grid + right drawer)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await tester.tap(find.widgetWithText(ListTile, 'MCP 服务'));
    await _capture(tester, '08-settings-mcp-light');

    // 9. Settings -> Skills Dark (2-col cards + right SKILL.md drawer)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    await tester.tap(find.widgetWithText(ListTile, '技能管理'));
    await _capture(tester, '09-settings-skills-dark');

    // 10. Settings -> Permissions Light (3-col cards + lead_auto whitelist/redlines)
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await tester.tap(find.widgetWithText(ListTile, '权限与安全'));
    await _capture(tester, '10-settings-permissions-light');

    expect(tester.takeException(), isNull);
  });
}
