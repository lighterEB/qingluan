import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/features/inspector/artifact_browser_preview.dart';
import 'package:qingluan/features/inspector/html_artifact.dart';

void main() {
  test(
    'static preview preserves display markup and rejects active content',
    () {
      final doc = StaticHtmlDocument.parse('''
      <!doctype html><html><head>
      <style>.card { color: green; }</style>
      <base href="https://example.invalid/">
      <meta http-equiv="refresh" content="0;url=https://example.invalid/">
      </head><body>
      <div class="card" onclick="alert(1)" style="color: #087f8c; background-image: url(https://example.invalid/pixel); font-size: 16px">
      <h1>预览标题</h1><p><b>正文</b> &amp; 内容</p>
      <script>BAD_SCRIPT</script><iframe src="https://example.invalid/">BAD_FRAME</iframe>
      <svg onload="alert(1)"><script>BAD_SVG</script></svg>
      <form action="https://example.invalid/"><input value="BAD_FORM"></form>
      <a href="javascript:alert(1)">可读链接文本</a>
      <img src="file:///etc/passwd" alt="图片说明">
      <table><tr><td colspan="2">表格内容</td></tr></table>
      </div></body></html>
    ''');
      expect(doc.body, contains('<h1>预览标题</h1>'));
      expect(doc.body, contains('<b>正文</b> &amp; 内容'));
      expect(doc.body, contains('color: #087f8c'));
      expect(doc.body, contains('font-size: 16px'));
      expect(doc.body, contains('可读链接文本'));
      expect(doc.body, contains('图片说明'));
      expect(doc.body, contains('表格内容'));
      for (final blocked in [
        'onclick',
        'BAD_',
        'href=',
        'src=',
        'background-image',
        'file:',
        'javascript:',
        'iframe',
        '<form',
        '<svg',
      ]) {
        expect(doc.body, isNot(contains(blocked)), reason: blocked);
      }
      expect(doc.browserHtml, contains('.card { color: green; }'));
      expect(doc.body, isNot(contains('.card { color: green; }')));
    },
  );

  test(
    'oversized, truncated, and excessively nested HTML cannot be previewed',
    () {
      final oversized = '中' * 90000;
      expect(
        HtmlArtifact(title: 'large', source: oversized).canPreview,
        isFalse,
      );
      expect(() => StaticHtmlDocument.parse(oversized), throwsFormatException);
      expect(
        const HtmlArtifact(
          title: 'partial',
          source: '<p>',
          truncated: true,
        ).canPreview,
        isFalse,
      );
      expect(
        () => StaticHtmlDocument.parse('${'<div>' * 60}text${'</div>' * 60}'),
        throwsFormatException,
      );
      expect(
        () => StaticHtmlDocument.parse('<p>text</p>' * 3000),
        throwsFormatException,
      );
      final doc = StaticHtmlDocument.parse(
        '<p style="width: 999999px; color: red">text</p>',
      );
      expect(doc.body, isNot(contains('999999')));
      expect(doc.body, contains('color: red'));
    },
  );

  test('real loopback response is sandboxed, isolated, and only serves exact snapshot', () async {
    final doc = StaticHtmlDocument.parse(
      '<style>p{color:red}</style><p>静态快照</p><script>BAD_SCRIPT</script>',
    );
    final preview = await ArtifactBrowserPreview.start(doc);
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await preview.close();
    });
    expect(preview.uri.host, '127.0.0.1');
    final response = await (await client.getUrl(preview.uri)).close();
    expect(response.statusCode, 200);
    expect(
      response.headers.value('content-security-policy'),
      ArtifactBrowserPreview.contentSecurityPolicy,
    );
    expect(
      response.headers.value('content-security-policy'),
      contains("default-src 'none'"),
    );
    expect(
      response.headers.value('content-security-policy'),
      contains('sandbox'),
    );
    expect(response.headers.value('cache-control'), 'no-store');
    expect(response.headers.value('access-control-allow-origin'), isNull);
    final content = await utf8.decoder.bind(response).join();
    expect(content, contains('静态快照'));
    expect(content, isNot(contains('BAD_SCRIPT')));
    final wrong = await (await client.getUrl(
      preview.uri.replace(path: '/api/sessions'),
    )).close();
    expect(wrong.statusCode, 404);
    await wrong.drain<void>();
    final post = await (await client.postUrl(preview.uri)).close();
    expect(post.statusCode, 404);
    await post.drain<void>();
    final host = await client.getUrl(preview.uri);
    host.headers.set(HttpHeaders.hostHeader, 'example.invalid');
    final rejected = await host.close();
    expect(rejected.statusCode, 404);
    await rejected.drain<void>();
  });
}
