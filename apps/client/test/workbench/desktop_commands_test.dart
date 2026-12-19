import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/core/storage/shortcut_settings.dart';
import 'package:qingluan/features/chat/command_palette.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/shortcuts_pane.dart';

import 'workbench_test_support.dart';

final _palette = find.byType(CommandPalette);
final _search = find.byKey(const Key('command_palette_search'));

Future<void> _chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool mac = false,
}) async {
  final mod = mac
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(mod);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(mod);
  await tester.pumpAndSettle();
}

Future<void> _query(WidgetTester tester, String text) async {
  await tester.enterText(_search, text);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _session(
  String id,
  String title, {
  bool archived = false,
}) => {
  'id': id,
  'title': title,
  'workspaceId': 'ws-1',
  'cwd': '/tmp/demo-repo',
  'archived': archived,
  'status': 'completed',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

void main() {
  testWidgets('命令面板搜索工作区并键盘切换会话，保留草稿和归档边界', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        _session('one', '审查代码'),
        _session('two', '检查构建'),
        _session('archived', '归档旧对话', archived: true),
      ]);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final composer = find.byType(TextField).last;
    await tester.enterText(composer, '尚未发送');
    await tester.pump();
    await _chord(tester, LogicalKeyboardKey.keyK);
    expect(_palette, findsOneWidget);
    await _query(tester, 'demo-repo');
    expect(
      find.descendant(of: _palette, matching: find.text('审查代码')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _palette, matching: find.text('检查构建')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _palette, matching: find.text('归档旧对话')),
      findsNothing,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await _enter(tester);
    expect(_palette, findsNothing);
    expect(container.read(sessionsProvider).selectedSessionId, 'two');
    expect(container.read(sessionsProvider).draft.text, '尚未发送');
    expect(fake.submitCount, 0);
    await _chord(tester, LogicalKeyboardKey.keyN);
    expect(container.read(sessionsProvider).selectedSessionId, isNull);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      '尚未发送',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('面板关闭恢复焦点，命令入口与快捷键共享实际操作', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = await pumpWorkbench(tester, FakeRuntimeState());
    await tester.enterText(find.byType(TextField).last, '保留草稿');
    await tester.pump();
    final focus = FocusManager.instance.primaryFocus;
    await _chord(tester, LogicalKeyboardKey.keyK, mac: true);
    expect(_palette, findsOneWidget);
    await _query(tester, '没有匹配的结果');
    expect(find.text('无匹配结果'), findsOneWidget);
    await _enter(tester);
    expect(_palette, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_palette, findsNothing);
    expect(FocusManager.instance.primaryFocus, focus);
    await _chord(tester, LogicalKeyboardKey.keyB, mac: true);
    expect(container.read(sessionsProvider).sidebarCollapsed, isTrue);
    await _chord(tester, LogicalKeyboardKey.keyK, mac: true);
    await _query(tester, '检视器');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '检视器',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    await tester.pump();
    await _enter(tester);
    expect(_palette, findsOneWidget);
    expect(container.read(sessionsProvider).inspectorOpen, isFalse);
    await _query(tester, '检视器');
    await _enter(tester);
    expect(container.read(sessionsProvider).inspectorOpen, isTrue);
    await _chord(tester, LogicalKeyboardKey.keyK, mac: true);
    await _query(tester, '管理助手');
    await _enter(tester);
    expect(find.text('设置 / 助手'), findsOneWidget);
    await tester.tap(find.byTooltip('搜索对话与命令'));
    await tester.pumpAndSettle();
    expect(_palette, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回对话'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.text, '保留草稿');
    expect(tester.takeException(), isNull);
  });

  testWidgets('快捷键录制检测冲突、取消和立即生效，并保留本地配置', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = await pumpWorkbench(
      tester,
      FakeRuntimeState(),
      size: const Size(900, 600),
    );
    await _chord(tester, LogicalKeyboardKey.comma);
    await tester.tap(find.text('快捷键'));
    await tester.pumpAndSettle();
    expect(find.byType(ShortcutsPane), findsOneWidget);
    final record = find.byKey(const ValueKey('record-shortcut-search'));
    await tester.tap(record);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pumpAndSettle();
    expect(find.text('该按键已被使用或保留，请选择其他按键。'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider).shortcuts.search, 'k');
    await tester.tap(record);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider).shortcuts.search, 'u');
    expect(
      (await container.read(appearanceStorageProvider).load()).shortcuts.search,
      'u',
    );
    await _chord(tester, LogicalKeyboardKey.keyK);
    expect(_palette, findsNothing);
    await _chord(tester, LogicalKeyboardKey.keyU);
    expect(_palette, findsOneWidget);
    await _chord(tester, LogicalKeyboardKey.keyU);
    expect(_palette, findsNothing);
    await tester.tap(find.text('恢复默认'));
    await tester.pumpAndSettle();
    expect(container.read(appearanceProvider).shortcuts.search, 'k');
    expect(
      (await container.read(appearanceStorageProvider).load()).shortcuts.search,
      'k',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('从设置通过命令面板导航时仍确认未保存的服务商修改', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = await pumpWorkbench(tester, FakeRuntimeState());
    await _chord(tester, LogicalKeyboardKey.comma);
    await tester.tap(find.text('模型服务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('连接配置'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'API Key');
    await tester.enterText(field, 'test-unsaved-input');
    await tester.pump();
    await _chord(tester, LogicalKeyboardKey.keyK);
    await _query(tester, '管理扩展');
    await _enter(tester);
    expect(find.text('放弃未保存的修改？'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(field).controller!.text,
      'test-unsaved-input',
    );
    await _chord(tester, LogicalKeyboardKey.keyN);
    expect(find.text('放弃未保存的修改？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '放弃'));
    await tester.pumpAndSettle();
    expect(find.text('选择工作区或直接开始自由对话'), findsOneWidget);
    expect(container.read(sessionsProvider).selectedSessionId, isNull);
    expect(tester.takeException(), isNull);
  });

  test('本地偏好存储向后兼容并持久化快捷键', () async {
    final directory = await Directory.systemTemp.createTemp(
      'qingluan-shortcuts-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/appearance.json';
    final file = File(path);
    await file.writeAsString('{"themeMode":"dark","chatFontSize":15}');
    final storage = FileAppearanceStorage(filePath: path);
    final previous = await storage.load();
    expect(previous.shortcuts.search, 'k');
    expect(previous.themeMode, ThemeMode.dark);
    final next = previous.copyWith(
      shortcuts: previous.shortcuts.withKey(DesktopShortcut.search, 'u'),
    );
    await storage.save(next);
    final loaded = await FileAppearanceStorage(filePath: path).load();
    expect(loaded.shortcuts.search, 'u');
    expect(loaded.chatFontSize, 15);
    expect(loaded.themeMode, ThemeMode.dark);
    expect(
      ShortcutSettings.fromJson({'newChat': 'k', 'search': 'k'}).newChat,
      'n',
    );
    expect(ShortcutSettings.fromJson({'search': 'f'}).search, 'k');
    expect(ShortcutSettings.fromJson({'search': 'm'}).search, 'k');
  });
}
