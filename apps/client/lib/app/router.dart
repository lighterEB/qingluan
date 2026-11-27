import 'package:go_router/go_router.dart';

import '../features/chat/workbench_screen.dart';
import '../features/settings/settings_screen.dart';

GoRouter createQingluanRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const WorkbenchScreen()),
      GoRoute(
        path: '/settings',
        builder: (context, state) {
          final section = state.uri.queryParameters['section'] ?? 'appearance';
          return SettingsScreen(initialSection: section);
        },
      ),
    ],
  );
}
