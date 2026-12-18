import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/assistant_editor_dialog.dart';
import 'package:qingluan/features/settings/assistant_models.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';
import 'package:qingluan/features/settings/model_defaults_card.dart';
import 'package:qingluan/features/settings/settings_models.dart';
import 'package:qingluan/features/settings/settings_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _colonModel = ModelItem(
  providerId: 'custom',
  modelId: 'org::model',
  name: 'Colon Model',
  api: 'openai-completions',
  isCustom: true,
  enabled: true,
  available: true,
  reasoning: true,
  thinkingLevels: ['off', 'high'],
  contextWindow: 32000,
  maxTokens: 4096,
);

class _SettingsFixture extends SettingsBundleNotifier {
  final List<Map<String, dynamic>?> updates = [];

  @override
  SettingsBundle build() => const SettingsBundle(
    models: [
      _colonModel,
      ModelItem(
        providerId: 'custom',
        modelId: 'secondary',
        name: 'Secondary Model',
        api: 'openai-completions',
        isCustom: true,
        enabled: true,
        available: true,
        reasoning: false,
        thinkingLevels: ['off'],
        contextWindow: 32000,
        maxTokens: 4096,
      ),
    ],
    settings: RuntimeSettingsData(defaultModelMode: 'auto'),
  );

  @override
  Future<void> updateAppSettings({
    Map<String, dynamic>? defaultModel,
    String? defaultThinkingLevel,
    String? approvalPolicy,
    String? projectResourcePolicy,
  }) async {
    updates.add(defaultModel);
    if (defaultModel != null) {
      final mode = defaultModel['mode'] as String? ?? 'auto';
      state = SettingsBundle(
        models: state.models,
        settings: RuntimeSettingsData(
          defaultModelMode: mode,
          defaultModelProvider: defaultModel['providerId'] as String?,
          defaultModelId: defaultModel['modelId'] as String?,
        ),
      );
    }
  }
}

AssistantItem _assistant({
  String? modelProvider = 'custom',
  String? modelId = 'org::model',
}) => AssistantItem(
  id: 'assistant-1',
  name: '绑定助手',
  description: '',
  icon: 'general',
  systemPrompt: '',
  modelProvider: modelProvider,
  modelId: modelId,
  thinkingLevel: null,
  skillIds: null,
  isBuiltin: false,
  createdAt: '',
  updatedAt: '',
);

class _AssistantsFixture extends AssistantsNotifier {
  _AssistantsFixture({AssistantItem? assistant})
    : assistant = assistant ?? _assistant();

  final AssistantItem assistant;
  final List<Map<String, dynamic>> updates = [];

  @override
  AssistantsState build() => AssistantsState(
    assistants: [assistant],
    skills: const [],
    loading: false,
  );

  @override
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
    updates.add({
      'id': id,
      'modelProvider': modelProvider,
      'modelId': modelId,
      'clearModel': clearModel,
    });
    return assistant;
  }
}

Widget _app(ProviderContainer container, Widget home) {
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
      home: home,
    ),
  );
}

void main() {
  testWidgets('助手保存含 :: 的模型 ID 时保留结构化绑定，并可明确清除模型', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        settingsBundleProvider.overrideWith(_SettingsFixture.new),
        assistantsProvider.overrideWith(_AssistantsFixture.new),
      ],
    );
    addTearDown(container.dispose);
    final assistants =
        container.read(assistantsProvider.notifier) as _AssistantsFixture;

    await tester.pumpWidget(
      _app(
        container,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    AssistantEditorDialog(assistant: assistants.assistant),
              ),
              child: const Text('打开助手编辑'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开助手编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(assistants.updates, hasLength(1));
    expect(assistants.updates.single['modelProvider'], 'custom');
    expect(assistants.updates.single['modelId'], 'org::model');
    expect(assistants.updates.single['clearModel'], isFalse);

    await tester.tap(find.text('打开助手编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(QingluanSelect<String?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '跟随应用默认'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(assistants.updates, hasLength(2));
    expect(assistants.updates.last['modelProvider'], isNull);
    expect(assistants.updates.last['modelId'], isNull);
    expect(assistants.updates.last['clearModel'], isTrue);
  });

  testWidgets('默认模型选择含 :: 的模型 ID 时提交完整服务商与模型 ID', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        settingsBundleProvider.overrideWith(_SettingsFixture.new),
      ],
    );
    addTearDown(container.dispose);
    final settings =
        container.read(settingsBundleProvider.notifier) as _SettingsFixture;

    await tester.pumpWidget(
      _app(container, const Scaffold(body: ModelDefaultsCard(enabled: true))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(QingluanSelect<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(MenuItemButton, 'Colon Model (custom)'),
    );
    await tester.pumpAndSettle();
    expect(settings.updates, hasLength(1));
    expect(settings.updates.single, {
      'mode': 'fixed',
      'providerId': 'custom',
      'modelId': 'org::model',
    });
    await tester.tap(find.byType(QingluanSelect<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '自动选择可用模型'));
    await tester.pumpAndSettle();
    expect(settings.updates, hasLength(2));
    expect(settings.updates.last, {'mode': 'auto'});
  });
}
