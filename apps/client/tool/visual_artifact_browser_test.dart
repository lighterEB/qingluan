import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/features/inspector/artifact_browser_preview.dart';
import 'package:qingluan/features/inspector/html_artifact.dart';

void main() {
  final chrome = Platform.environment['QINGLUAN_QA_CHROME'];
  test(
    'real browser renders static HTML with no external resource requests',
    () async {
      final probe = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var requests = 0;
      probe.listen((request) async {
        requests++;
        await request.response.close();
      });
      addTearDown(() => probe.close(force: true));
      final resource = 'http://127.0.0.1:${probe.port}/resource';
      final doc = StaticHtmlDocument.parse('''
<!doctype html>
<html><head><style>
@import url("$resource");
.card { padding: 24px; border: 2px solid #087f8c; background: #eef5f5; color: #203b40; }
.card::before { content: url("$resource"); }
</style></head><body>
<div class="card"><h1>Qingluan static artifact</h1><p>Rendered using browser CSS.</p>
<img src="$resource" alt="External image omitted">
<script>fetch("$resource")</script>
</div></body></html>
''');
      final preview = await ArtifactBrowserPreview.start(doc);
      addTearDown(preview.close);
      final profile = await Directory.systemTemp.createTemp(
        'qingluan-artifact-browser-',
      );
      addTearDown(() => profile.delete(recursive: true));
      final directory = Directory(
        Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
      );
      await directory.create(recursive: true);
      final screenshot = File.fromUri(
        directory.absolute.uri.resolve('artifact-browser.png'),
      );
      if (await screenshot.exists()) await screenshot.delete();
      final result = await Process.run(chrome!, [
        '--headless',
        '--disable-gpu',
        '--disable-background-networking',
        '--disable-component-update',
        '--no-first-run',
        '--no-default-browser-check',
        '--user-data-dir=${profile.path}',
        '--window-size=800,600',
        '--screenshot=${screenshot.path}',
        '--dump-dom',
        preview.uri.toString(),
      ]).timeout(const Duration(seconds: 40));
      expect(result.exitCode, 0, reason: result.stderr.toString());
      expect(result.stdout.toString(), contains('Qingluan static artifact'));
      expect(result.stdout.toString(), isNot(contains('<script>')));
      expect(requests, 0);
      expect(await screenshot.exists(), isTrue);
      expect(await screenshot.length(), greaterThan(0));
    },
    skip: chrome == null
        ? 'Set QINGLUAN_QA_CHROME for browser acceptance'
        : false,
  );
}
