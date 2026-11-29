import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_models.dart';

/// Keeps unsent input for existing sessions when the composer is rebuilt.
final sessionComposerDraftsProvider = Provider<Map<String, DraftState>>(
  (ref) => {},
);

class ComposerQuoteRequest {
  const ComposerQuoteRequest({required this.sessionId, required this.text});

  final String sessionId;
  final String text;
}

final composerQuoteRequestProvider =
    NotifierProvider<ComposerQuoteRequestNotifier, ComposerQuoteRequest?>(
      ComposerQuoteRequestNotifier.new,
    );

class ComposerQuoteRequestNotifier extends Notifier<ComposerQuoteRequest?> {
  @override
  ComposerQuoteRequest? build() => null;

  void request(String sessionId, String text) {
    state = ComposerQuoteRequest(sessionId: sessionId, text: text);
  }

  void clear(ComposerQuoteRequest request) {
    if (identical(state, request)) state = null;
  }
}

String appendQuotedText(String draft, String quotedText) {
  final quote = quotedText.split('\n').map((line) => '> $line').join('\n');
  return draft.isEmpty ? quote : '$draft\n\n$quote';
}
