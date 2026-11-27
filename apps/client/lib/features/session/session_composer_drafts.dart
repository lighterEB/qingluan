import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_models.dart';

/// Keeps unsent input for existing sessions when the composer is rebuilt.
final sessionComposerDraftsProvider = Provider<Map<String, DraftState>>(
  (ref) => {},
);
