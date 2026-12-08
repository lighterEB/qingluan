import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/app/tokens.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/provider_navigation.dart';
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
}

Future<void> _showSettings(WidgetTester tester, String section) async {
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
    await _showSettings(tester, 'models');
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('内置目录模型').hitTestable(), findsOneWidget);
    final providerSearch = find.widgetWithText(TextField, '搜索服务商');
    await tester.tap(providerSearch);
    await tester.enterText(providerSearch, 'alpha');
    await tester.pumpAndSettle();
    await tester.tap(find.text('已配置服务商 Alpha').last);
    await tester.pumpAndSettle();
    expect(find.text('内置目录模型'), findsNothing);
    expect(find.text('文本模型').hitTestable(), findsOneWidget);

    final modelSearch = find.widgetWithText(TextField, '搜索模型名称或 ID');
    await tester.enterText(modelSearch, 'vision');
    await tester.pumpAndSettle();
    expect(find.text('视觉模型').hitTestable(), findsOneWidget);
    expect(find.text('文本模型'), findsNothing);
    await tester.tap(find.text('仅已启用'));
    await tester.pumpAndSettle();
    expect(find.text('视觉模型'), findsNothing);
    expect(find.text('暂无匹配的模型'), findsOneWidget);
  });

  testWidgets('服务商页优先展示已配置服务商，搜索保持详情与列表滚动条', (tester) async {
    await _showSettings(tester, 'providers');
    final navigation = find.byType(ProviderNavigation);
    final tiles = find.descendant(
      of: navigation,
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(tiles.first).selected, isTrue);
    expect(
      find.descendant(of: tiles.first, matching: find.text('已配置服务商 Alpha')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Scrollbar>(
            find.descendant(of: navigation, matching: find.byType(Scrollbar)),
          )
          .thumbVisibility,
      isTrue,
    );
    await tester.enterText(
      find.widgetWithText(TextField, '搜索服务商'),
      'provider-29',
    );
    await tester.pumpAndSettle();
    expect(tiles, findsOneWidget);
    expect(find.text('服务商 29'), findsOneWidget);
    expect(find.text('已配置服务商 Alpha'), findsOneWidget);
  });
}
