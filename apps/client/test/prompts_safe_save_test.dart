import 'dart:async';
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
import 'package:qingluan/features/settings/prompts_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _PromptsApi {
  String appendSystem = '已有追加规则';
  String personalRules = '已有个人规则';
  String systemOverride = '';
  Completer<void>? globalGate;
  bool failGlobal = false;
  int globalGets = 0;
  final List<Map<String, dynamic>> globalPuts = [];

  Map<String, dynamic> get global => {
    'appendSystem': appendSystem,
    'appendSystemPath': '/tmp/agent/APPEND_SYSTEM.md',
    'systemOverride': systemOverride,
    'systemOverridePath': '/tmp/agent/SYSTEM.md',
    'personalRules': personalRules,
    'personalRulesPath': '/tmp/agent/AGENTS.md',
  };

  MockClient buildClient() {
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/prompts/global') {
        if (request.method == 'PUT') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          globalPuts.add(body);
          appendSystem = body['appendSystem'] as String? ?? appendSystem;
          personalRules = body['personalRules'] as String? ?? personalRules;
          systemOverride = body['systemOverride'] as String? ?? systemOverride;
          return _json({'global': global});
        }
        globalGets += 1;
        final gate = globalGate;
        if (gate != null) await gate.future;
        if (failGlobal) {
          return _json({
            'error': 'internal_error',
            'message': '提示词加载失败',
          }, statusCode: 500);
        }
        return _json({'global': global});
      }
      if (path == '/api/prompts/templates') {
        return _json({'templates': []});
      }
      if (path == '/api/prompts/preview') {
        return _json({
          'preview': {'layers': [], 'composedPreview': '', 'totalChars': 0},
        });
      }
      if (path == '/api/workspaces') return _json({'workspaces': []});
      if (path == '/api/assistants') return _json({'assistants': []});
      if (path == '/api/assistants/resources') {
        return _json({'resources': []});
      }
      return _json({});
    });
  }

  http.Response _json(Map<String, dynamic> data, {int statusCode = 200}) {
    return http.Response(
      jsonEncode(data),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4545,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.6.1',
  pid: 999,
);

Future<ProviderContainer> _pumpPrompts(
  WidgetTester tester,
  _PromptsApi api,
) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final client = RuntimeApiClient(_endpoint, client: api.buildClient());
  addTearDown(client.close);
  final container = ProviderContainer(
    overrides: [runtimeApiProvider.overrideWithValue(client)],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildQingluanTheme(Brightness.light),
        home: const Scaffold(body: PromptsPane()),
      ),
    ),
  );
  await tester.pump();
  return container;
}

FilledButton _saveButton(WidgetTester tester) {
  return tester.widget<FilledButton>(find.widgetWithText(FilledButton, '保存规则'));
}

void main() {
  testWidgets('全局提示词加载中保存按钮禁用且不产生写请求', (tester) async {
    final gate = Completer<void>();
    final api = _PromptsApi()..globalGate = gate;
    final container = await _pumpPrompts(tester, api);

    expect(_saveButton(tester).onPressed, isNull);
    await tester.tap(find.text('保存规则'), warnIfMissed: false);
    await tester.pump();
    expect(api.globalPuts, isEmpty);

    await expectLater(
      container
          .read(promptsProvider.notifier)
          .saveGlobal(
            appendSystem: '危险写入',
            personalRules: '',
            systemOverride: '',
          ),
      throwsStateError,
    );
    expect(api.globalPuts, isEmpty);

    gate.complete();
    await tester.pumpAndSettle();
    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('加载失败禁止保存并可重试恢复', (tester) async {
    final api = _PromptsApi()..failGlobal = true;
    await _pumpPrompts(tester, api);
    await tester.pumpAndSettle();

    expect(_saveButton(tester).onPressed, isNull);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('保存规则'), warnIfMissed: false);
    await tester.pump();
    expect(api.globalPuts, isEmpty);

    api.failGlobal = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(api.globalGets, 2);
    expect(_saveButton(tester).onPressed, isNotNull);
    final appendField = find.byType(TextField).at(0);
    expect(tester.widget<TextField>(appendField).controller?.text, '已有追加规则');
  });

  testWidgets('加载完成后保存只提交用户修改的字段', (tester) async {
    final api = _PromptsApi();
    await _pumpPrompts(tester, api);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '新的追加规则');
    await tester.tap(find.text('保存规则'));
    await tester.pumpAndSettle();

    expect(api.globalPuts, [
      {'appendSystem': '新的追加规则'},
    ]);
  });

  testWidgets('加载完成后未修改字段时保存不产生写请求', (tester) async {
    final api = _PromptsApi();
    await _pumpPrompts(tester, api);
    await tester.pumpAndSettle();

    await tester.tap(find.text('保存规则'));
    await tester.pumpAndSettle();

    expect(api.globalPuts, isEmpty);
  });

  testWidgets('用户主动清空字段时提交空字符串以删除对应文件', (tester) async {
    final api = _PromptsApi();
    await _pumpPrompts(tester, api);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), '');
    await tester.tap(find.text('保存规则'));
    await tester.pumpAndSettle();

    expect(api.globalPuts, [
      {'personalRules': ''},
    ]);
  });

  testWidgets('延迟返回的加载结果不覆盖用户已经输入的内容', (tester) async {
    final gate = Completer<void>();
    final api = _PromptsApi()..globalGate = gate;
    await _pumpPrompts(tester, api);

    final appendField = find.byType(TextField).at(0);
    await tester.enterText(appendField, '加载期间先输入的规则');
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();

    final personalField = find.byType(TextField).at(1);
    expect(
      tester.widget<TextField>(appendField).controller?.text,
      '加载期间先输入的规则',
    );
    expect(tester.widget<TextField>(personalField).controller?.text, '已有个人规则');
  });
}
