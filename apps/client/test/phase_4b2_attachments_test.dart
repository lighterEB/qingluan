import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/chat/attachment_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_composer_drafts.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/settings_provider.dart';

import 'phase_4b2_test_support.dart';

class _AttachmentFileSelector extends FileSelectorPlatform {
  _AttachmentFileSelector(this.files);

  List<XFile> files;
  int openFilesCount = 0;

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    openFilesCount += 1;
    return files;
  }
}

void main() {
  _registerAttachmentTests();
  _registerTimelineTests();
}

void _registerAttachmentTests() {
  testWidgets('文件选择添加与移除图片和文本附件；提交失败保留草稿并携带引用', (tester) async {
    final fake = Phase4b2RuntimeFake()..failNextSubmit = true;
    final container = await pumpPhase4b2Workbench(tester, fake);
    final dir = Directory.systemTemp.createTempSync('qingluan-4b2-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final image = File.fromUri(dir.uri.resolve('preview.png'));
    final text = File.fromUri(dir.uri.resolve('notes.md'));
    image.writeAsBytesSync(phase4b2PngBytes);
    text.writeAsStringSync('notes from file');
    final imageFile = XFile(image.path);
    final textFile = XFile(text.path);
    final originalSelector = FileSelectorPlatform.instance;
    final selector = _AttachmentFileSelector([imageFile, textFile]);
    FileSelectorPlatform.instance = selector;
    addTearDown(() => FileSelectorPlatform.instance = originalSelector);

    await showPhase4b2Suggestions(tester, '@');
    await tester.tap(find.text('demo-repo').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('README.md'));
    await tester.pumpAndSettle();

    await pickPhase4b2Files(tester);
    expect(selector.openFilesCount, 1);
    expect(find.text('preview.png'), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);

    await tester.tap(find.byTooltip('移除 notes.md'));
    await tester.pumpAndSettle();
    expect(find.text('notes.md'), findsNothing);
    selector.files = [textFile];
    await pickPhase4b2Files(tester);

    await tester.enterText(find.byType(TextField).last, '请总结');
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).draft.attachments, hasLength(2));
    expect(container.read(sessionsProvider).draft.fileRefs, ['README.md']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.lastSubmitBody?['text'], '请总结');
    expect(fake.lastSubmitBody?['fileRefs'], ['README.md']);
    final attachments = fake.lastSubmitBody?['attachments'] as List<dynamic>;
    expect(attachments[0]['name'], 'preview.png');
    expect(attachments[1]['name'], 'notes.md');
    expect(attachments[0]['kind'], 'image');
    expect(attachments[0]['data'], base64Encode(phase4b2PngBytes));
    expect(attachments[1]['textContent'], 'notes from file');
    fake.supportsImages = false;
    await container.read(settingsBundleProvider.notifier).refreshAll();
    await tester.pumpAndSettle();
    selector.files = [imageFile];
    await pickPhase4b2Files(tester);
    expect(find.text('当前模型不支持图片输入'), findsOneWidget);
    final sendButton = tester.widget<IconButton>(find.byType(IconButton).last);
    expect(sendButton.onPressed, isNull);
    expect(
      container.read(sessionComposerDraftsProvider)['new-1']?.attachments,
      hasLength(1),
    );
  });
}

void _registerTimelineTests() {
  testWidgets('会话消息提交保留附件引用，时间线展示图片缩略图和文件名', (tester) async {
    final fake = Phase4b2RuntimeFake(
      sessions: [phase4b2SessionJson('sess-1', 'ws-1')],
    );
    fake.messages['sess-1'] = [
      {
        'id': 'm1',
        'role': 'user',
        'text': '已发送',
        'timestamp': '2026-01-01T00:00:00Z',
        'attachments': [
          {
            'name': 'preview.png',
            'kind': 'image',
            'mimeType': 'image/png',
            'data': base64Encode(phase4b2PngBytes),
            'size': phase4b2PngBytes.length,
          },
        ],
        'fileRefs': ['README.md'],
      },
    ];
    final container = await pumpPhase4b2Workbench(tester, fake);
    await selectPhase4b2Session(tester, container, 'sess-1');
    expect(find.text('preview.png'), findsOneWidget);
    expect(find.text('README.md'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is MemoryImage,
      ),
      findsOneWidget,
    );

    final attachment = ComposerAttachment.fromBytes(
      id: 'a1',
      name: 'notes.md',
      bytes: utf8.encode('session attachment'),
    );
    await container
        .read(chatProvider.notifier)
        .sendMessage(
          'sess-1',
          'follow-up',
          attachments: [attachment],
          fileRefs: ['README.md'],
        );
    expect(fake.lastMessageBody?['text'], 'follow-up');
    expect(fake.lastMessageBody?['fileRefs'], ['README.md']);
    expect(fake.lastMessageBody?['attachments'], [
      {
        'name': 'notes.md',
        'kind': 'text',
        'mimeType': 'text/markdown',
        'textContent': 'session attachment',
        'size': 18,
      },
    ]);
  });
}
