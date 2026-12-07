import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/chat/workbench_screen.dart';
import '../features/settings/settings_screen.dart';
import 'startup_screen.dart';
import 'tokens.dart';

const _fromStartup = 'from-startup';

GoRouter createQingluanRouter() {
  return GoRouter(
    initialLocation: '/startup',
    overridePlatformDefaultLocation: true,
    routes: [
      GoRoute(
        path: '/startup',
        builder: (context, state) =>
            StartupScreen(onReady: () => context.go('/', extra: _fromStartup)),
      ),
      GoRoute(path: '/', pageBuilder: _workbenchPage),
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

Page<void> _workbenchPage(BuildContext context, GoRouterState state) {
  const workbench = WorkbenchScreen();
  if (state.extra != _fromStartup || MediaQuery.disableAnimationsOf(context)) {
    return MaterialPage(key: state.pageKey, child: workbench);
  }
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: QingluanMotion.standard,
    child: workbench,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final reveal = animation.drive(CurveTween(curve: QingluanMotion.easing));
      return FadeTransition(
        opacity: reveal,
        child: ScaleTransition(
          scale: reveal.drive(Tween(begin: 0.985, end: 1.0)),
          child: child,
        ),
      );
    },
  );
}
