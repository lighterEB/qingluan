import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/app/v4_surface.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('model-services-qa');
const _providerIds = ['gateway-a', 'gateway-b'];

class _ModelServicesRuntime extends FakeRuntimeState {
  Map<String, dynamic> defaultModel = {'mode': 'auto'};

  http.Response _json(Map<String, dynamic> body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/providers') {
        return _json({
          'providers': [
            for (final (index, id) in _providerIds.indexed)
              {
                'id': id,
                'name': index == 0 ? 'Gateway A' : 'Gateway B',
                'api': 'openai-completions',
                'baseUrl': 'https://example.com/v1',
                'isCustom': true,
                'configured': true,
                'enabled': true,
                'authSource': 'api_key',
                'modelCount': 1,
              },
            for (final id in ['openai', 'google', 'anthropic', 'openrouter'])
              {
                'id': id,
                'name': id,
                'configured': false,
                'enabled': true,
                'modelCount': 0,
              },
          ],
        });
      }
      if (path == '/api/models') {
        return _json({
          'models': [
            for (final (index, id) in _providerIds.indexed)
              {
                'providerId': id,
                'modelId': 'shared-model',
                'name': index == 0 ? 'Model A' : 'Model B',
                'api': 'openai-completions',
                'isCustom': true,
                'enabled': true,
                'available': true,
                'reasoning': false,
                'supportsImages': false,
                'thinkingLevels': ['off'],
                'contextWindow': 32000,
                'maxTokens': 4096,
              },
          ],
        });
      }
      if (path == '/api/settings') {
        if (request.method == 'PATCH') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          defaultModel =
              body['defaultModel'] as Map<String, dynamic>? ?? defaultModel;
        }
        return _json({
          'settings': {
            'defaultModel': defaultModel,
            'defaultThinkingLevel': 'medium',
          },
        });
      }
      final forwarded = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await fallback.send(forwarded));
    });
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ??
          'build/visual-qa/model-services',
    ),
    name,
  );
}

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('model service selection and global defaults: ${theme.name}', (
      tester,
    ) async {
      final fake = _ModelServicesRuntime();
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(1280, 800),
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      await _tap(tester, find.text('设置'));
      await _tap(tester, find.widgetWithText(ListTile, '模型服务'));
      await _capture(tester, 'catalog-1280x800-${theme.name}');
      await _tap(tester, find.text('Gateway A'));
      expect(find.text('Model A'), findsOneWidget);
      expect(find.text('Model B'), findsNothing);
      final back = find.widgetWithText(TextButton, '模型服务');
      await _capture(tester, 'models-1280x800-${theme.name}');
      await _tap(tester, back);
      final picker = find.descendant(
        of: find.widgetWithText(V4FieldGroup, '默认模型'),
        matching: find.byType(QingluanSelect<String>),
      );
      expect(
        tester
            .widget<QingluanSelect<String>>(picker)
            .options
            .map((option) => option.value),
        containsAll(['gateway-a::shared-model', 'gateway-b::shared-model']),
      );
      await _tap(tester, picker);
      await _tap(
        tester,
        find.widgetWithText(MenuItemButton, 'Model B (gateway-b)'),
      );
      expect(fake.defaultModel, {
        'mode': 'fixed',
        'providerId': 'gateway-b',
        'modelId': 'shared-model',
      });
      expect(
        tester.widget<QingluanSelect<String>>(picker).value,
        'gateway-b::shared-model',
      );
      tester.view.physicalSize = const Size(900, 600);
      await _capture(tester, 'catalog-900x600-${theme.name}');
      await _tap(tester, find.text('Gateway B'));
      expect(find.text('Model A'), findsNothing);
      expect(find.text('Model B'), findsOneWidget);
      await _capture(tester, 'models-900x600-${theme.name}');
      await _tap(tester, find.text('连接配置'));
      final credential = find.widgetWithText(TextField, 'API Key');
      await tester.ensureVisible(credential);
      await tester.pumpAndSettle();
      expect(credential.hitTestable(), findsOneWidget);
      await _capture(tester, 'connection-900x600-${theme.name}');
      await _tap(tester, find.text('模型列表'));
      expect(find.text('Model B'), findsOneWidget);
      await _tap(tester, back);
      expect(
        tester.widget<QingluanSelect<String>>(picker).value,
        'gateway-b::shared-model',
      );
      expect(tester.takeException(), isNull);
    });
  }
}
