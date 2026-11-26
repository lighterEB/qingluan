import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _serverSource = r'''
const http = require('node:http');
const readline = require('node:readline');
const server = http.createServer((request, response) => {
  response.end('ready');
});
const input = readline.createInterface({input: process.stdin});
input.on('line', line => {
  if (line === 'quit') {
    input.close();
    process.stdin.pause();
    server.close();
  }
});
server.listen(0, '127.0.0.1', () => {
  console.log(JSON.stringify({port: server.address().port}));
});
''';

void main() {
  final node = Platform.environment['QINGLUAN_SPIKE_NODE'];

  test(
    'SP-10: Dart starts a Node child, reads readiness, connects and stops',
    () async {
      final process = await Process.start(node!, ['-e', _serverSource]);
      final stderr = process.stderr.transform(utf8.decoder).join();
      final stdout = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      final lines = StreamIterator(stdout);
      final client = HttpClient();
      try {
        expect(
          await lines.moveNext().timeout(const Duration(seconds: 10)),
          isTrue,
        );
        final ready = jsonDecode(lines.current) as Map<String, dynamic>;
        final port = ready['port'] as int;
        expect(port, greaterThan(0));
        final request = await client
            .getUrl(Uri.parse('http://127.0.0.1:$port/'))
            .timeout(const Duration(seconds: 5));
        final response = await request.close().timeout(
          const Duration(seconds: 5),
        );
        expect(response.statusCode, 200);
        expect(await response.transform(utf8.decoder).join(), 'ready');
        client.close(force: true);
        process.stdin.writeln('quit');
        await process.stdin.close();
        expect(await process.exitCode.timeout(const Duration(seconds: 10)), 0);
        expect(await stderr, isEmpty);
      } finally {
        client.close(force: true);
        await lines.cancel();
        process.kill();
        await process.exitCode;
      }
    },
    skip: node == null
        ? 'Set QINGLUAN_SPIKE_NODE to the verified Node binary'
        : false,
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'SP-10: child startup failure is distinguishable from readiness',
    () async {
      final result = await Process.run(node!, ['-e', 'process.exit(23)']);
      expect(result.exitCode, 23);
      expect(result.stdout, isEmpty);
    },
    skip: node == null
        ? 'Set QINGLUAN_SPIKE_NODE to the verified Node binary'
        : false,
  );
}
