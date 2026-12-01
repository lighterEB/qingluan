import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/assistant_models.dart';
import 'package:qingluan/features/settings/assistants_pane.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';
import 'package:qingluan/features/settings/resource_models.dart';
import 'package:qingluan/features/settings/resources_pane.dart';
import 'package:qingluan/features/settings/resources_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _AssistantsFixture extends AssistantsNotifier {
  @override
  AssistantsState build() => const AssistantsState(
    assistants: [
      AssistantItem(
        id: 'builtin-default',
        name: '默认助手',
        description: '',
        icon: 'bot',
        systemPrompt: '',
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        skillIds: [],
        isBuiltin: true,
        createdAt: '',
        updatedAt: '',
      ),
      AssistantItem(
        id: 'assistant-1',
        name: '研究助手',
        description: '擅长资料整理',
        icon: 'bot',
        systemPrompt: '简洁回答',
        modelProvider: 'p1',
        modelId: 'm1',
        thinkingLevel: 'off',
        skillIds: ['user:local:demo', 'project:auto:old-skill'],
        isBuiltin: false,
        createdAt: '',
        updatedAt: '',
      ),
    ],
    skills: [
      SkillCandidate(
        id: 'user:local:demo',
        name: 'demo',
        description: '演示技能',
        source: 'local',
        scope: 'user',
        available: true,
      ),
    ],
    loading: false,
  );
}

class _ResourcesFixture extends ResourcesNotifier {
  @override
  ResourcesState build() => const ResourcesState(
    catalog: ResourceCatalog(
      skills: [
        ResourceItem(
          id: 'user:local:demo',
          kind: 'skill',
          name: 'demo',
          description: '演示技能',
          source: 'local',
          scope: 'user',
          origin: 'top-level',
          enabled: true,
          path: '/tmp/demo/SKILL.md',
        ),
      ],
      extensions: [
        ResourceItem(
          id: 'user:local:ext',
          kind: 'extension',
          name: 'fixture-ext',
          description: 'local',
          source: 'local',
          scope: 'user',
          origin: 'package',
          enabled: true,
          path: '/tmp/demo/extension.ts',
        ),
      ],
      packages: [
        InstalledPackage(
          source: '/tmp/demo',
          scope: 'user',
          filtered: false,
          installedPath: '/tmp/demo',
        ),
      ],
    ),
    loading: false,
  );
}

Widget _buildTestApp(ProviderContainer container, Widget body) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.dark),
      home: Scaffold(body: body),
    ),
  );
}

void main() {
  testWidgets('助手面板展示内置标记与创建入口，内置助手不可删除', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        assistantsProvider.overrideWith(_AssistantsFixture.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildTestApp(container, const AssistantsPane()));
    await tester.pumpAndSettle();

    expect(find.text('默认助手'), findsOneWidget);
    expect(find.text('研究助手'), findsOneWidget);
    expect(find.text('内置'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '新建助手'), findsOneWidget);

    final deleteButtons = find.byTooltip('删除');
    expect(deleteButtons, findsNWidgets(2));
    final builtinDelete = tester.widget<IconButton>(
      find.ancestor(of: deleteButtons.first, matching: find.byType(IconButton)),
    );
    expect(builtinDelete.onPressed, isNull);

    await tester.tap(find.widgetWithText(FilledButton, '新建助手'));
    await tester.pumpAndSettle();
    expect(find.text('名称'), findsOneWidget);
    expect(find.text('提示词'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑助手').last);
    await tester.pumpAndSettle();
    expect(find.text('p1 / m1 · 不可用'), findsOneWidget);
    final unavailable = find.widgetWithText(InputChip, '不可用的技能');
    expect(unavailable, findsOneWidget);
    final demo = find.widgetWithText(FilterChip, 'demo');
    expect(tester.widget<FilterChip>(demo).selected, isTrue);
    await tester.ensureVisible(unavailable);
    await tester.pumpAndSettle();
    final remove = find.descendant(
      of: unavailable,
      matching: find.byType(Icon),
    );
    expect(remove.hitTestable(), findsOneWidget);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(unavailable, findsNothing);
    expect(tester.widget<FilterChip>(demo).selected, isTrue);
  });

  testWidgets('扩展面板展示包、技能与扩展，并提供导入与重载入口', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        resourcesProvider.overrideWith(_ResourcesFixture.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildTestApp(container, const ResourcesPane()));
    await tester.pumpAndSettle();

    expect(find.text('扩展包'), findsOneWidget);
    expect(find.text('技能'), findsWidgets);
    expect(find.text('扩展'), findsWidgets);
    expect(find.text('/tmp/demo'), findsWidgets);
    expect(find.text('demo'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '导入扩展包'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '重载资源'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
