import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/app/tokens.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/features/settings/provider_catalog_page.dart';
import 'package:qingluan/features/settings/settings_models.dart';
import 'package:qingluan/features/settings/settings_provider.dart';
import 'package:qingluan/features/settings/settings_screen.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _CatalogSettings extends SettingsBundleNotifier {
  @override
  SettingsBundle build() => SettingsBundle(
    providers: [
      for (var index = 0; index < 30; index++)
        ProviderItem.fromJson({'id': 'provider-$index', 'name': '服务商 $index'}),
      ProviderItem.fromJson({
        'id': 'alpha',
        'name': '已配置服务商 Alpha',
        'configured': true,
      }),
    ],
    models: [
      ModelItem.fromJson({
        'providerId': 'provider-0',
        'modelId': 'public',
        'name': '内置目录模型',
      }),
      ModelItem.fromJson({
        'providerId': 'alpha',
        'modelId': 'alpha-text',
        'name': '文本模型',
        'available': true,
      }),
      ModelItem.fromJson({
        'providerId': 'alpha',
        'modelId': 'alpha-vision',
        'name': '视觉模型',
        'enabled': false,
      }),
    ],
  );

  void refreshFixedModel({required bool available}) {
    state = SettingsBundle(
      providers: state.providers,
      models: [
        for (final model in state.models)
          if (model.key == 'alpha::alpha-text')
            ModelItem.fromJson({
              'providerId': model.providerId,
              'modelId': model.modelId,
              'name': available ? '已恢复文本模型' : '文本模型',
              'available': available,
            })
          else
            model,
      ],
      settings: const RuntimeSettingsData(
        defaultModelMode: 'fixed',
        defaultModelProvider: 'alpha',
        defaultModelId: 'alpha-text',
      ),
    );
  }
}

Future<void> _showSettings(
  WidgetTester tester,
  String section, {
  bool connected = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(900, 600);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        settingsBundleProvider.overrideWith(_CatalogSettings.new),
      ],
      child: MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildQingluanTheme(Brightness.light),
        home: SettingsScreen(initialSection: section),
      ),
    ),
  );
  if (!connected) {
    await tester.pumpAndSettle();
    return;
  }
  ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
      .read(runtimeControllerProvider.notifier)
      .setExternalEndpointForTest(
        const RuntimeEndpoint(
          host: '127.0.0.1',
          port: 4545,
          token: 'test-token',
          version: '1.0.0',
          piVersion: '1.8.0',
          pid: 100,
        ),
      );
  await tester.pumpAndSettle();
}

void main() {
  test('模型与服务商标题使用青鸾的中英文字体栈', () {
    for (final brightness in Brightness.values) {
      final headline = buildQingluanTheme(brightness).textTheme.headlineSmall!;
      expect(headline.fontFamily, QingluanFonts.sans);
      expect(headline.fontFamilyFallback, QingluanFonts.sansFallback);
    }
  });

  testWidgets('900×600 模型页按可搜索的服务商、模型 ID 和启用状态筛选', (tester) async {
    await _showSettings(tester, 'providers');
    expect(find.byType(ChoiceChip), findsNothing);
    final providerSearch = find.widgetWithText(TextField, '搜索服务商');
    await tester.enterText(providerSearch, 'provider-0');
    await tester.pumpAndSettle();
    await tester.tap(find.text('服务商 0'));
    await tester.pumpAndSettle();
    expect(find.text('配置密钥'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '返回列表'));
    await tester.pumpAndSettle();
    await tester.enterText(providerSearch, 'alpha');
    await tester.pumpAndSettle();
    await tester.tap(find.text('已配置服务商 Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看模型'));
    await tester.pumpAndSettle();
    expect(find.text('内置目录模型'), findsNothing);
    expect(find.text('文本模型').hitTestable(), findsOneWidget);

    final modelSearch = find.widgetWithText(TextField, '搜索模型、ID 或服务商');
    await tester.enterText(modelSearch, 'vision');
    await tester.pumpAndSettle();
    expect(find.text('视觉模型').hitTestable(), findsOneWidget);
    expect(find.text('文本模型'), findsNothing);
    await tester.tap(find.text('全部模型'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅已启用'));
    await tester.pumpAndSettle();
    expect(find.text('视觉模型'), findsNothing);
    expect(find.text('暂无匹配的模型'), findsOneWidget);
  });

  testWidgets('全局模型按服务商和 ID 筛选，清空服务商后恢复跨服务商搜索', (tester) async {
    await _showSettings(tester, 'models');
    final filter = find.byType(QingluanSelect<String?>);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '服务商 0'));
    await tester.pumpAndSettle();
    expect(find.text('内置目录模型'), findsOneWidget);
    expect(find.text('文本模型'), findsNothing);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '全部服务商'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '搜索模型、ID 或服务商'),
      'alpha-vision',
    );
    await tester.pumpAndSettle();
    expect(find.text('视觉模型'), findsOneWidget);
    expect(find.text('文本模型'), findsNothing);
    await tester.tap(find.text('视觉模型'));
    await tester.pumpAndSettle();
    expect(find.text('模型规格'), findsOneWidget);
    expect(find.text('编辑自定义模型'), findsNothing);
    await tester.tap(find.text('模型列表'));
    await tester.pumpAndSettle();
    expect(find.text('alpha-vision'), findsOneWidget);
    expect(find.text('文本模型'), findsNothing);
  });

  testWidgets('固定默认模型恢复可用时，设置页原位刷新已选标签', (tester) async {
    await _showSettings(tester, 'models');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    final notifier =
        container.read(settingsBundleProvider.notifier) as _CatalogSettings;
    notifier.refreshFixedModel(available: false);
    await tester.pumpAndSettle();
    final picker = find.byType(QingluanSelect<String>).first;
    final selected = find.descendant(
      of: picker,
      matching: find.byType(InputDecorator),
    );
    expect(
      find.descendant(of: selected, matching: find.textContaining('文本模型')),
      findsOneWidget,
    );
    final oldLabel = tester
        .widget<QingluanSelect<String>>(picker)
        .options
        .singleWhere((option) => option.value == 'alpha::alpha-text');
    expect(oldLabel.enabled, isFalse);
    final originalState = tester.state(picker);

    notifier.refreshFixedModel(available: true);
    await tester.pumpAndSettle();
    expect(tester.state(picker), same(originalState));
    expect(
      tester.widget<QingluanSelect<String>>(picker).value,
      'alpha::alpha-text',
    );
    expect(
      find.descendant(of: selected, matching: find.text('已恢复文本模型 (alpha)')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: selected, matching: find.text(oldLabel.label)),
      findsNothing,
    );
    await tester.tap(picker);
    await tester.pumpAndSettle();
    final option = find.widgetWithText(MenuItemButton, '已恢复文本模型 (alpha)');
    expect(tester.widget<MenuItemButton>(option).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('断连时服务商目录禁止启停，未检查的服务商只显示已配置', (tester) async {
    await _showSettings(tester, 'providers', connected: false);
    final catalog = find.byType(ProviderCatalogPage);
    final toggle = find.descendant(of: catalog, matching: find.byType(Switch));
    expect(tester.widget<Switch>(toggle).onChanged, isNull);
    expect(find.textContaining('已配置 ·'), findsOneWidget);
    await tester.tap(find.text('已配置服务商 Alpha'));
    await tester.pumpAndSettle();
    expect(find.text('已配置'), findsOneWidget);
    expect(find.text('尚未检测'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).first).onChanged, isNull);
  });

  testWidgets('服务商目录按名称搜索并展示已配置服务商', (tester) async {
    await _showSettings(tester, 'providers');
    expect(find.byType(ProviderCatalogPage), findsOneWidget);
    expect(find.text('已配置服务商 Alpha'), findsOneWidget);
    final providerSearch = find.widgetWithText(TextField, '搜索服务商');
    await tester.enterText(providerSearch, 'provider-29');
    await tester.pumpAndSettle();
    expect(find.text('服务商 29'), findsOneWidget);
    expect(find.text('已配置服务商 Alpha'), findsNothing);
  });
}
