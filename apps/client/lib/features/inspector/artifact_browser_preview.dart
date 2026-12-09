import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:url_launcher/url_launcher.dart';

import 'html_artifact.dart';

/// Separate short-lived origin. It has no Runtime routes, credentials, file
/// access, or script bridge. Only this static snapshot is served.
class ArtifactBrowserPreview {
  ArtifactBrowserPreview._(this._server, this.uri);

  final HttpServer _server;
  final Uri uri;
  Timer? _expiry;

  static const contentSecurityPolicy =
      "sandbox; default-src 'none'; style-src 'unsafe-inline'; "
      "base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

  static Future<ArtifactBrowserPreview> start(
    StaticHtmlDocument document,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final random = Random.secure();
    final token = List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final uri = Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: server.port,
      path: '/$token',
    );
    final preview = ArtifactBrowserPreview._(server, uri);
    final content = document.browserHtml;
    server.listen((request) async {
      final response = request.response;
      if (request.method != 'GET' ||
          request.uri.path != uri.path ||
          request.headers.value(HttpHeaders.hostHeader) != uri.authority) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      response.headers
        ..contentType = ContentType.html
        ..set('Content-Security-Policy', contentSecurityPolicy)
        ..set('X-Content-Type-Options', 'nosniff')
        ..set('Referrer-Policy', 'no-referrer')
        ..set('Cache-Control', 'no-store');
      response.write(content);
      await response.close();
    });
    preview._expiry = Timer(
      const Duration(minutes: 2),
      () => unawaited(preview.close()),
    );
    return preview;
  }

  Future<void> close() async {
    _expiry?.cancel();
    await _server.close(force: true);
  }
}

Future<bool> openArtifactInBrowser(StaticHtmlDocument document) async {
  final preview = await ArtifactBrowserPreview.start(document);
  try {
    final opened = await launchUrl(
      preview.uri,
      mode: LaunchMode.externalApplication,
    );
    if (!opened) await preview.close();
    return opened;
  } catch (_) {
    await preview.close();
    rethrow;
  }
}
