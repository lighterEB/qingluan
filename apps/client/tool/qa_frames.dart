import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/app/tokens.dart';

/// Visual inspection requires real shadows, unlike deterministic golden tests.
class QaScreenshotBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

Future<void> loadQaFonts() async {
  await _loadOptionalFont(QingluanFonts.sans, 'QINGLUAN_QA_SANS_FONT');
  await _loadOptionalFont(QingluanFonts.mono, 'QINGLUAN_QA_MONO_FONT');
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest) {
    final family = entry['family'] as String;
    if (!family.contains('Lucide') && family != 'MaterialIcons') continue;
    final loader = FontLoader(family);
    for (final font in entry['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _loadOptionalFont(String family, String variable) async {
  final path = Platform.environment[variable];
  if (path == null || path.isEmpty) return;
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> saveQaFrame(
  WidgetTester tester,
  Finder frame,
  Directory output,
  String name,
) async {
  expect(tester.takeException(), isNull);
  final boundary = tester.renderObject<RenderRepaintBoundary>(frame);
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode $name as PNG');
      await output.create(recursive: true);
      await File.fromUri(output.absolute.uri.resolve('$name.png')).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  });
  expect(tester.takeException(), isNull);
}
