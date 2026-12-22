import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/chat/workbench_screen.dart';
import '../features/settings/settings_screen.dart';
import 'startup_screen.dart';

const _fromStartup = 'from-startup';

GoRouter createQingluanRouter() {
  return GoRouter(
    initialLocation: '/startup',
    overridePlatformDefaultLocation: true,
    routes: [
      GoRoute(
        path: '/startup',
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: StartupScreen(
            onReady: () => context.go('/', extra: _fromStartup),
          ),
        ),
      ),
      GoRoute(path: '/', pageBuilder: _workbenchPage),
      GoRoute(
        path: '/settings',
        builder: (context, state) {
          final section = state.uri.queryParameters['section'] ?? 'preferences';
          return SettingsScreen(
            initialSection: section,
            initialModel: state.uri.queryParameters['model'],
          );
        },
      ),
    ],
  );
}

Page<void> _workbenchPage(BuildContext _, GoRouterState state) {
  const workbench = WorkbenchScreen();
  // Avoid animating the entire window during the workbench's first paint.
  if (state.extra == _fromStartup) {
    return NoTransitionPage(key: state.pageKey, child: workbench);
  }
  return MaterialPage(key: state.pageKey, child: workbench);
}
