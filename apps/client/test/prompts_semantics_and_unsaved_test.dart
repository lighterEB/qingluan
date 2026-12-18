import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/prompts_pane.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4996,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.10.0',
  pid: 45,
);

http.Response _json(Map<String, dynamic> body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets(
    'CR-059 & CR-061 PromptsPane surfaces coexisting file notice and tracks unsaved changes',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final unsavedEvents = <bool>[];
      final client = MockClient((request) async {
        if (request.url.path == '/api/prompts/global') {
          return _json({
            'global': {
              'appendSystem': '始终使用中文。',
              'systemOverride': '自定义系统核心指令。',
              'personalRules': '保持简洁。',
            },
          });
        }
        if (request.url.path.startsWith('/api/prompts/templates')) {
          return _json({'templates': []});
        }
        if (request.url.path.startsWith('/api/prompts/preview')) {
          return _json({
            'preview': {'layers': [], 'composedPreview': '', 'totalChars': 0},
          });
        }
        return _json({});
      });

      final api = RuntimeApiClient(_endpoint, client: client);
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: [
              ...AppLocalizations.localizationsDelegates,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildQingluanTheme(Brightness.light),
            home: Scaffold(
              body: PromptsPane(onUnsavedChanges: unsavedEvents.add),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both APPEND_SYSTEM.md and SYSTEM.md are populated -> notice visible & both marked configured
      expect(
        find.byKey(const Key('prompts_coexisting_notice')),
        findsOneWidget,
      );
      expect(find.text('追加指令 (APPEND_SYSTEM · 已配置)'), findsOneWidget);
      expect(find.text('替换指令 (SYSTEM · 已配置)'), findsOneWidget);

      // Editing text marks unsaved changes = true
      await tester.enterText(find.byType(TextField).first, '修改后的附加指令');
      await tester.pumpAndSettle();
      expect(unsavedEvents, isNotEmpty);
      expect(unsavedEvents.last, isTrue);
    },
  );
}
