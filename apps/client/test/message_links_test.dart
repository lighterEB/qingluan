import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/message_markdown.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');
const _unsupported = '不支持此链接，仅可打开网页或定位本机文件。';
const _unavailable = '找不到此文件或文件夹，或没有访问权限。';

void _mockLauncher(
  WidgetTester tester,
  Future<bool> Function(MethodCall) handle,
) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_launcher, handle);
  addTearDown(() => messenger.setMockMethodCallHandler(_launcher, null));
}

Directory _tempDirectory() {
  final directory = Directory.systemTemp.createTempSync('message-links-');
  addTearDown(() => directory.deleteSync(recursive: true));
  return directory;
}

Future<void> _tapMarkdownLink(
  WidgetTester tester,
  String href, {
  Finder? feedback,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildQingluanTheme(Brightness.light),
        home: Scaffold(body: MessageMarkdown(text: '[查看产物]($href)')),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final start = tester.getTopLeft(find.byType(EditableText));
  await tester.runAsync(() async {
    await tester.tapAt(
      start + const Offset(12, 9),
      kind: PointerDeviceKind.mouse,
    );
    if (feedback != null) await _waitFor(tester, feedback);
  });
  await tester.pumpAndSettle();
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(finder, findsWidgets);
}

void main() {
  testWidgets('本地 HTML 链接显示实际路径及脚本提示，取消不启动外部应用', (tester) async {
    _mockLauncher(tester, (_) async => throw StateError('不应打开'));
    final file = File.fromUri(_tempDirectory().uri.resolve('界面 预览.html'))
      ..writeAsStringSync('<p>本地预览</p>');
    await _tapMarkdownLink(
      tester,
      file.uri.toString(),
      feedback: find.byType(AlertDialog),
    );

    expect(find.text('定位本地文件？'), findsOneWidget);
    expect(find.text(file.resolveSymbolicLinksSync()), findsOneWidget);
    expect(find.textContaining('可能执行脚本'), findsOneWidget);
    expect(find.text('打开文件'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('确认后交给系统打开本机文件，系统报错时显示失败', (tester) async {
    final calls = <MethodCall>[];
    _mockLauncher(tester, (call) async {
      calls.add(call);
      throw PlatformException(code: 'open_error');
    });
    final file = File.fromUri(_tempDirectory().uri.resolve('模型服务-宽窗.png'))
      ..createSync();
    await _tapMarkdownLink(
      tester,
      file.uri.replace(host: 'localhost').toString(),
      feedback: find.byType(AlertDialog),
    );
    expect(calls, isEmpty);
    expect(find.textContaining('可能执行脚本'), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.text('打开文件'));
      await _waitFor(tester, find.text('无法打开链接'));
    });
    await tester.pumpAndSettle();
    expect(find.text('无法打开链接'), findsOneWidget);
    expect(calls.single.method, 'launch');
    final resolved = file.resolveSymbolicLinksSync();
    final uri = Uri.file(resolved);
    expect(
      calls.single.arguments['url'],
      Platform.isWindows ? uri.toFilePath() : uri.toString(),
    );
  });

  testWidgets('应用包和脚本只允许定位，不提供打开按钮', (tester) async {
    _mockLauncher(tester, (_) async => throw StateError('不应打开'));
    final directory = _tempDirectory();
    final bundle = Directory.fromUri(directory.uri.resolve('示例.app'))
      ..createSync();
    final script = File.fromUri(directory.uri.resolve('sample.sh'))
      ..writeAsStringSync('#!/bin/sh\nexit 0\n');
    final revealOnly = [bundle.uri, script.uri];
    if (!Platform.isWindows) {
      final executable = File.fromUri(directory.uri.resolve('executable.html'))
        ..writeAsStringSync('#!/bin/sh\nexit 0\n');
      final chmod = Process.runSync('chmod', ['700', executable.path]);
      expect(chmod.exitCode, 0);
      final alias = Link.fromUri(directory.uri.resolve('alias.html'))
        ..createSync(script.path);
      revealOnly.addAll([executable.uri, alias.uri]);
    }
    for (final uri in revealOnly) {
      await _tapMarkdownLink(
        tester,
        uri.toString(),
        feedback: find.byType(AlertDialog),
      );
      expect(find.text('在文件夹中显示'), findsOneWidget);
      expect(find.text('打开文件'), findsNothing);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('本地目标在确认前被替换成目录，不启动外部应用', (tester) async {
    _mockLauncher(tester, (_) async => throw StateError('不应打开'));
    final file = File.fromUri(_tempDirectory().uri.resolve('preview.html'))
      ..createSync();
    await _tapMarkdownLink(
      tester,
      file.uri.toString(),
      feedback: find.byType(AlertDialog),
    );
    file.deleteSync();
    Directory(file.path).createSync();
    await tester.runAsync(() async {
      await tester.tap(find.text('打开文件'));
      await _waitFor(tester, find.text(_unavailable));
    });
    await tester.pumpAndSettle();
    expect(find.text(_unavailable), findsOneWidget);
  });

  testWidgets('找不到本地目标时提示，不显示打开选项', (tester) async {
    _mockLauncher(tester, (_) async => throw StateError('不应打开'));
    await _tapMarkdownLink(
      tester,
      _tempDirectory().uri.resolve('missing.html').toString(),
      feedback: find.text(_unavailable),
    );
    expect(find.text(_unavailable), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('远程文件地址、网络共享写法和其他协议不交给系统打开', (tester) async {
    _mockLauncher(tester, (_) async => throw StateError('不应打开'));
    for (final href in [
      'file://example.org/share/demo.png',
      'file:////example.org/share/demo.png',
      'file:///demo.png?remote=1',
      'file:///demo%00.png',
      'javascript:alert%281%29',
      'https://user@example.org',
      'relative/preview.html',
    ]) {
      await _tapMarkdownLink(tester, href, feedback: find.text(_unsupported));
      expect(find.text(_unsupported), findsOneWidget, reason: href);
      expect(find.byType(AlertDialog), findsNothing, reason: href);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('普通网页仍交给默认浏览器，不弹出本地文件确认', (tester) async {
    final calls = <MethodCall>[];
    _mockLauncher(tester, (call) async {
      calls.add(call);
      return true;
    });
    const url = 'https://example.org/design';
    await _tapMarkdownLink(tester, url);
    expect(calls.single.method, 'launch');
    expect(calls.single.arguments['url'], url);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
