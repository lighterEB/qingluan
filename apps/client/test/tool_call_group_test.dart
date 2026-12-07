import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/tool_call_group.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('只折叠连续成功的工具调用，失败与运行中的调用保持可见', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildQingluanTheme(Brightness.light),
        home: Scaffold(
          body: ToolCalls(
            calls: [
              _call('read', 'completed'),
              _call('find', 'completed'),
              _call('write', 'failed'),
              _call('bash', 'running'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final group = find.text('已完成 2 次工具调用');
    expect(group, findsOneWidget);
    expect(find.text('read'), findsNothing);
    expect(find.text('执行失败'), findsOneWidget);
    expect(find.text('运行中'), findsOneWidget);

    await tester.tap(group);
    await tester.pumpAndSettle();
    expect(find.text('read'), findsOneWidget);
    expect(find.text('find'), findsOneWidget);
  });
}

ToolCallItem _call(String name, String status) => ToolCallItem.fromJson({
  'id': name,
  'name': name,
  'status': status,
  'isError': status == 'failed',
});
